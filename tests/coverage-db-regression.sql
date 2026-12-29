-- All UUIDs and records are fabricated. Execute only after the disposable fixture and proposed SQL.
CREATE FUNCTION public.fixture_id(n integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid $$;
CREATE FUNCTION public.fixture_assert(ok boolean,msg text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF ok IS DISTINCT FROM true THEN RAISE EXCEPTION 'Assertion: %',msg;END IF;END $$;
DO $$
DECLARE d date:=(now() at time zone 'Asia/Riyadh')::date+1; dy smallint:=extract(dow from d)::int+1;
 p uuid:=fixture_id(1); school1 uuid:=fixture_id(10); school2 uuid:=fixture_id(11); ext1 uuid:=fixture_id(20);ext2 uuid:=fixture_id(21);actor uuid:=fixture_id(30);
 term1 uuid:=fixture_id(40);term2 uuid:=fixture_id(41);ver1 uuid:=fixture_id(50);ver2 uuid:=fixture_id(51);subject uuid:=fixture_id(60);dept uuid:=fixture_id(61);grade uuid:=fixture_id(62);
 target uuid:=fixture_id(100);b1 uuid:=fixture_id(101);b2 uuid:=fixture_id(102);other uuid:=fixture_id(103);
 s1 uuid:=fixture_id(200);s2 uuid:=fixture_id(201);s3 uuid:=fixture_id(202); c jsonb; bad jsonb; result jsonb; aid uuid; afid uuid; first_time timestamptz; day_result jsonb;
BEGIN
 INSERT INTO tl.schools(id,code,name_ar) VALUES(school1,'test-a','Test A'),(school2,'test-b','Test B');
 INSERT INTO tl.school_platforms(school_id,platform_id,external_school_id) VALUES(school1,p,ext1::text),(school2,p,ext2::text);
 INSERT INTO tl.terms(id,school_id,academic_year,semester,status,start_date,end_date) VALUES(term1,school1,'test',1,'published',d-2,d+2),(term2,school2,'test',1,'published',d-2,d+2);
 INSERT INTO tl.timetable_versions(id,term_id,version_no,title,status) VALUES(ver1,term1,1,'Test A','published'),(ver2,term2,1,'Test B','published');
 INSERT INTO tl.subjects(id,code,curriculum_id,name_ar) VALUES(subject,'math',fixture_id(63),'Math');
 INSERT INTO tl.classrooms(id,department_id,grade_id,code,name_ar) VALUES(fixture_id(70),dept,grade,'c1','Class 1'),(fixture_id(71),dept,grade,'c2','Class 2'),(fixture_id(72),dept,grade,'c3','Class 3');
 INSERT INTO tl.school_periods(school_id,period_no,name_ar,start_time,end_time) SELECT school,period,'Test',time '07:00'+(period-1)*interval '1 hour',time '07:45'+(period-1)*interval '1 hour' FROM unnest(array[school1,school2]) school CROSS JOIN generate_series(1,3) period;
 INSERT INTO tl.staff(id,full_name) VALUES(target,'Target'),(b1,'Backup 1'),(b2,'Backup 2'),(other,'Other School');
 INSERT INTO tl.staff_memberships(staff_id,school_id,role) VALUES(target,school1,'teacher'),(b1,school1,'teacher'),(b2,school1,'teacher'),(other,school2,'teacher');
 INSERT INTO tl.staff_identities(staff_id,platform_id,external_user_id,verified_at) VALUES(target,p,fixture_id(110),now()),(b1,p,fixture_id(111),now()),(b2,p,fixture_id(112),now()),(other,p,fixture_id(113),now());
 INSERT INTO tl.staff_workload(term_id,staff_id,max_daily_periods,max_weekly_periods) VALUES(term1,b1,5,20),(term1,b2,5,20),(term2,other,5,20);
 INSERT INTO tl.staff_subjects(staff_id,department_id,grade_id,subject_id) VALUES(b1,dept,grade,subject),(b2,dept,grade,subject);
 INSERT INTO tl.staff_departments(staff_id,department_id) VALUES(b1,dept),(b2,dept);
 INSERT INTO tl.teaching_sessions(id,version_id,staff_id,subject_id,day_no,period_no) VALUES(s1,ver1,target,subject,dy,1),(s2,ver1,target,subject,dy,1),(s3,ver1,target,subject,dy,2),(fixture_id(203),ver1,b1,subject,dy,3),(fixture_id(204),ver1,b2,subject,dy,3),(fixture_id(205),ver2,other,subject,dy,3);
 INSERT INTO tl.session_classrooms(session_id,version_id,classroom_id,day_no,period_no) VALUES(s1,ver1,fixture_id(70),dy,1),(s2,ver1,fixture_id(71),dy,1),(s3,ver1,fixture_id(72),dy,2);
 INSERT INTO tl.notification_settings(school_id) VALUES(school1),(school2);
 INSERT INTO tl.daily_supervision_assignments(term_id,staff_id,duty_date,duty_title,location,duty_scope,created_by_external_user_id) VALUES(term1,target,d,'Test duty','Test location','day',actor);
 c:=jsonb_build_array(jsonb_build_object('session_id',s1,'staff_id',b2),jsonb_build_object('session_id',s2,'staff_id',b1),jsonb_build_object('session_id',s3,'staff_id',null));
 result:=public.tl_ops_cover_plan_selected_v2(p,ext1,actor,'admin',target,d,'absence',null,null);
 PERFORM fixture_assert(result->>'selection_ready'='true' and jsonb_array_length(result->'lessons')=3,'plan capability and exact sessions');
 PERFORM fixture_assert(not exists(select 1 from jsonb_array_elements(result->'lessons') l cross join lateral jsonb_array_elements(l->'candidates') x where x->>'staff_id'=other::text),'school isolation in candidates');
 BEGIN
  PERFORM public.tl_ops_admin_direct_cover_selected_v2(p,ext1,actor,'teacher',target,d,'absence',null,null,null,c);
  RAISE EXCEPTION 'unexpected role allowed';
 EXCEPTION WHEN others THEN IF SQLERRM<>'OPS_DENIED' THEN RAISE;END IF;END;
 BEGIN
  PERFORM public.tl_ops_admin_direct_cover_selected_v2(p,ext1,actor,'admin',target,d,'absence',null,null,null,c-2);
  RAISE EXCEPTION 'unexpected incomplete selection allowed';
 EXCEPTION WHEN others THEN IF SQLERRM<>'OPS_STALE_REQUEST' THEN RAISE;END IF;END;
 bad:=jsonb_set(c,'{1,staff_id}',to_jsonb(b2));
 BEGIN
  PERFORM public.tl_ops_admin_direct_cover_selected_v2(p,ext1,actor,'admin',target,d,'absence',null,null,null,bad);
  RAISE EXCEPTION 'unexpected duplicate coverage allowed';
 EXCEPTION WHEN others THEN IF SQLERRM<>'OPS_SUBSTITUTE_UNAVAILABLE' THEN RAISE;END IF;END;
 bad:=jsonb_set(c,'{1,staff_id}',to_jsonb(other));
 BEGIN
  PERFORM public.tl_ops_admin_direct_cover_selected_v2(p,ext1,actor,'admin',target,d,'absence',null,null,null,bad);
  RAISE EXCEPTION 'unexpected cross-school coverage allowed';
 EXCEPTION WHEN others THEN IF SQLERRM<>'OPS_SUBSTITUTE_UNAVAILABLE' THEN RAISE;END IF;END;
 PERFORM fixture_assert((select count(*) from tl.staff_absence_requests)=0 and (select count(*) from tl.substitution_assignments)=0 and (select count(*) from tl.audit_log)=0 and (select count(*) from tl.substitution_notifications)=0 and (select status from tl.daily_supervision_assignments)='assigned','rollback covers request/assignment/audit/notifications/supervision');
 result:=public.tl_ops_admin_direct_cover_selected_v2(p,ext1,actor,'admin',target,d,'absence',null,null,null,c);
 PERFORM fixture_assert(result->>'covered'='2' and result->>'uncovered'='1','explicit selected and null coverage');
 PERFORM fixture_assert((select count(*) from tl.substitution_notifications where notification_type='assignment')=2,'notifications generated for selected teachers');
 PERFORM fixture_assert((select status from tl.daily_supervision_assignments)='uncovered','approval preserves supervision transition');
 SELECT sa.id,af.id INTO aid,afid FROM tl.substitution_assignments sa JOIN tl.absence_affected_sessions af ON af.id=sa.affected_session_id WHERE af.session_id=s1 and sa.substitute_staff_id=b2;
 PERFORM fixture_assert(aid is not null,'exact selected teacher saved');
 -- Old acknowledgement must never imply a signature.
 PERFORM public.tl_ops_ack_cover(p,ext1,fixture_id(112),'teacher',aid);
 PERFORM fixture_assert(not exists(select 1 from tl.cover_receipt_signatures_v2),'historical ack does not imply signature');
 BEGIN
  PERFORM public.tl_ops_sign_cover_v2(p,ext1,fixture_id(111),'teacher',aid);
  RAISE EXCEPTION 'wrong teacher signed';
 EXCEPTION WHEN others THEN IF SQLERRM<>'OPS_REQUEST_DENIED' THEN RAISE;END IF;END;
 BEGIN
  PERFORM public.tl_ops_sign_cover_v2(p,ext1,actor,'admin',aid);
  RAISE EXCEPTION 'admin signed for teacher';
 EXCEPTION WHEN others THEN IF SQLERRM<>'OPS_DENIED' THEN RAISE;END IF;END;
 result:=public.tl_ops_sign_cover_v2(p,ext1,fixture_id(112),'teacher',aid);
 first_time:=(result->>'signed_at')::timestamptz;
 result:=public.tl_ops_sign_cover_v2(p,ext1,fixture_id(112),'teacher',aid);
 PERFORM fixture_assert(first_time=(result->>'signed_at')::timestamptz and (select count(*) from tl.cover_receipt_signatures_v2)=1,'idempotence and non-overwriting of receipt signature');
 day_result:=public.tl_ops_day_selected_v2(p,ext1,actor,'admin',d);
 PERFORM fixture_assert(day_result->'coverage_signatures'->>aid::text IS NOT NULL,'admin school signature read');
 day_result:=public.tl_ops_day_selected_v2(p,ext2,actor,'admin',d);
 PERFORM fixture_assert(day_result->'coverage_signatures'='{}'::jsonb,'other school never sees signature');
 day_result:=public.tl_ops_day_selected_v2(p,ext1,fixture_id(111),'teacher',d);
 PERFORM fixture_assert(day_result->'coverage_signatures'='{}'::jsonb,'other teacher never sees signature');
 PERFORM fixture_assert((select signer_staff_id from tl.cover_receipt_signatures_v2 where assignment_id=aid)=b2,'signature belongs to recipient');
 PERFORM fixture_assert(not has_function_privilege('authenticated','public.tl_ops_sign_cover_v2(uuid,uuid,uuid,text,uuid)','EXECUTE') and not has_function_privilege('anon','public.tl_ops_admin_direct_cover_selected_v2(uuid,uuid,uuid,text,uuid,date,text,time,time,text,jsonb)','EXECUTE'),'RPC permissions');
 PERFORM fixture_assert(not has_table_privilege('authenticated','tl.cover_receipt_signatures_v2','SELECT'),'signature table permissions');
 RAISE NOTICE 'Selected coverage, school isolation, notification, rollback, receipt signature regression passed';
END; $$;
