-- Two independent synthetic source platforms/schools, no production data.
GRANT USAGE ON SCHEMA tl TO service_role;
REVOKE EXECUTE ON FUNCTION public.tl_ops_cover_plan_v1(uuid,uuid,uuid,text,uuid,date,text,time,time) FROM public,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.tl_ops_cover_plan_v1(uuid,uuid,uuid,text,uuid,date,text,time,time) TO service_role;
CREATE FUNCTION public.fixture_edge_id(n integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid $$;
DO $$
DECLARE i int; k int; d date:=(now() at time zone 'Asia/Riyadh')::date+1; dy smallint:=extract(dow from d)::int+1;
 p uuid; school_id uuid; ext_id uuid; term_id uuid; ver uuid; subj uuid; dept uuid; grade uuid; target uuid; b1 uuid; b2 uuid;
BEGIN
 FOR i IN 1..2 LOOP
 k:=(i-1)*1000;
 p:=fixture_edge_id(i);school_id:=fixture_edge_id(k+10);ext_id:=fixture_edge_id(k+20);term_id:=fixture_edge_id(k+40);ver:=fixture_edge_id(k+50);subj:=fixture_edge_id(k+60);dept:=fixture_edge_id(k+61);grade:=fixture_edge_id(k+62);target:=fixture_edge_id(k+100);b1:=fixture_edge_id(k+101);b2:=fixture_edge_id(k+102);
 INSERT INTO tl.schools(id,code,name_ar) VALUES(school_id,'edge-'||i,'Synthetic School '||i);
 INSERT INTO tl.school_platforms(school_id,platform_id,external_school_id) VALUES(school_id,p,ext_id::text);
 INSERT INTO tl.terms(id,school_id,academic_year,semester,status,start_date,end_date) VALUES(term_id,school_id,'test',1,'published',d-3,d+3);
 INSERT INTO tl.timetable_versions(id,term_id,version_no,title,status) VALUES(ver,term_id,1,'Synthetic','published');
 INSERT INTO tl.subjects(id,code,curriculum_id,name_ar) VALUES(subj,'test-'||i,fixture_edge_id(k+63),'رياضيات');
 INSERT INTO tl.classrooms(id,department_id,grade_id,code,name_ar) VALUES(fixture_edge_id(k+70),dept,grade,'test-'||i,'فصل تجريبي');
 INSERT INTO tl.school_periods(school_id,period_no,name_ar,start_time,end_time) SELECT school_id,s,'Period',time '07:00'+(s-1)*interval '1 hour',time '07:45'+(s-1)*interval '1 hour' FROM generate_series(1,3) s;
 INSERT INTO tl.staff(id,full_name) VALUES(target,'غائب تجريبي'),(b1,'بديل أول'),(b2,'بديل ثان');
 INSERT INTO tl.staff_memberships(staff_id,school_id,role) VALUES(target,school_id,'teacher'),(b1,school_id,'teacher'),(b2,school_id,'teacher');
 INSERT INTO tl.staff_identities(staff_id,platform_id,external_user_id,verified_at) VALUES(target,p,fixture_edge_id(k+110),now()),(b1,p,fixture_edge_id(k+111),now()),(b2,p,fixture_edge_id(k+112),now());
 INSERT INTO tl.staff_workload(term_id,staff_id,max_daily_periods,max_weekly_periods) VALUES(term_id,b1,5,20),(term_id,b2,5,20);
 INSERT INTO tl.staff_subjects(staff_id,department_id,grade_id,subject_id) VALUES(b1,dept,grade,subj),(b2,dept,grade,subj);
 INSERT INTO tl.staff_departments(staff_id,department_id) VALUES(b1,dept),(b2,dept);
 INSERT INTO tl.teaching_sessions(id,version_id,staff_id,subject_id,day_no,period_no) VALUES(fixture_edge_id(k+200),ver,target,subj,dy,1),(fixture_edge_id(k+201),ver,target,subj,dy,2),(fixture_edge_id(k+203),ver,b1,subj,dy,3),(fixture_edge_id(k+204),ver,b2,subj,dy,3);
 INSERT INTO tl.session_classrooms(session_id,version_id,classroom_id,day_no,period_no) VALUES(fixture_edge_id(k+200),ver,fixture_edge_id(k+70),dy,1),(fixture_edge_id(k+201),ver,fixture_edge_id(k+70),dy,2);
 INSERT INTO tl.notification_settings(school_id) VALUES(school_id);
 END LOOP;
END;
$$;
