-- REVIEW ONLY: additive server API; test against a non-production copy before applying.
-- Existing v1 entry points remain unchanged. Edge Functions verify the source JWT and school/role.
-- The private review routine is reachable only through the service-role-only direct wrapper.
begin;
CREATE OR REPLACE FUNCTION tl.ops_review_request_selected_v2(p_platform_id uuid, p_source_school_id uuid, p_external_user_id uuid, p_role text, p_request_id uuid, p_decision text, p_notes text, p_choices jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY INVOKER
 SET search_path TO ''
AS $function$
declare v_school uuid; v_self uuid; v_ar tl.staff_absence_requests%rowtype; v_version uuid; v_affected uuid; v_old record; v_replan uuid[]:=array[]::uuid[]; v_total int; v_covered int; v_expected int; v_timed int; v_pick record; v_requested uuid; v_valid_count int;
begin
 select school_id,staff_id into strict v_school,v_self from tl.ops_scope(p_platform_id,p_source_school_id,p_external_user_id,p_role);
 if p_role is distinct from 'admin' then raise exception 'OPS_DENIED'; end if;
 if p_decision is distinct from 'approve' or char_length(coalesce(p_notes,''))>500 then raise exception 'OPS_INVALID_DECISION'; end if;
 if jsonb_typeof(p_choices) is distinct from 'array' then raise exception 'OPS_INVALID_SELECTION'; end if;
 if jsonb_array_length(p_choices)>64 then raise exception 'OPS_INVALID_SELECTION';end if;
 if exists(select 1 from jsonb_array_elements(p_choices) j where jsonb_typeof(j) is distinct from 'object' or jsonb_typeof(j->'session_id') is distinct from 'string' or not (j ? 'staff_id') or jsonb_typeof(j->'staff_id') not in ('string','null')) then raise exception 'OPS_INVALID_SELECTION';end if;
 if (select count(distinct x.session_id) from jsonb_to_recordset(p_choices) as x(session_id uuid,staff_id uuid))<>jsonb_array_length(p_choices) then raise exception 'OPS_INVALID_SELECTION';end if;
 perform tl.ops_lock_school(v_school);
 select ar.* into v_ar from tl.staff_absence_requests ar join tl.terms t on t.id=ar.term_id where ar.id=p_request_id and t.school_id=v_school for update of ar;
 if not found then raise exception 'OPS_REQUEST_DENIED'; end if;
 if v_ar.status<>'pending' then raise exception 'OPS_STALE_REQUEST'; end if;
 if v_ar.absence_date<(now() at time zone 'Asia/Riyadh')::date or not tl.is_instruction_day(v_ar.term_id,v_ar.absence_date) then raise exception 'OPS_NOT_INSTRUCTION_DAY'; end if;
 select v.id into v_version from tl.timetable_versions v join tl.terms t on t.id=v.term_id and t.status='published' where v.term_id=v_ar.term_id and v.status='published' order by v.version_no desc limit 1 for update of v;
 if v_version is null then raise exception 'OPS_NO_PUBLISHED_TIMETABLE'; end if;
 select count(*) into v_expected from tl.school_periods sp where sp.school_id=v_school and sp.is_active;
 select count(*) into v_timed from tl.school_periods sp join tl.bell_periods_for_date(v_school,v_ar.absence_date) bt on bt.period_no=sp.period_no where sp.school_id=v_school and sp.is_active;
 if v_expected=0 or v_timed<>v_expected then raise exception 'OPS_TIMING_REQUIRED'; end if;
 update tl.staff_absence_requests set status='approved',reviewed_at=now(),review_notes=nullif(btrim(p_notes),'') where id=v_ar.id;
 insert into tl.absence_affected_sessions(absence_id,session_id,lesson_date,occurrence_snapshot)
 SELECT DISTINCT v_ar.id,ts.id,v_ar.absence_date,jsonb_build_object('version_id',ts.version_id,'day_no',ts.day_no,'period_no',ts.period_no,'lesson_start',bt.start_time,'lesson_end',bt.end_time,'subject_id',ts.subject_id,'subject',coalesce(sb.name_ar,sb.name_en),'staff_id',ts.staff_id,'teacher',st.full_name,'classrooms',coalesce((SELECT jsonb_agg(c.name_ar ORDER BY c.name_ar) FROM tl.session_classrooms sc JOIN tl.classrooms c ON c.id=sc.classroom_id WHERE sc.session_id=ts.id),'[]'::jsonb))
 FROM tl.teaching_sessions ts JOIN tl.subjects sb ON sb.id=ts.subject_id JOIN tl.staff st ON st.id=ts.staff_id
 JOIN tl.school_periods sp ON sp.school_id=v_school AND sp.period_no=ts.period_no AND sp.is_active
 JOIN LATERAL tl.bell_periods_for_date(v_school,v_ar.absence_date) bt ON bt.period_no=ts.period_no
 WHERE ts.version_id=v_version AND ts.staff_id=v_ar.staff_id AND ts.day_no=extract(dow from v_ar.absence_date)::int+1
 AND (v_ar.start_time IS NULL AND v_ar.end_time IS NULL OR v_ar.start_time<bt.end_time AND v_ar.end_time>bt.start_time)
 AND EXISTS(SELECT 1 FROM tl.staff_memberships sm WHERE sm.school_id=v_school AND sm.staff_id=v_ar.staff_id AND sm.role='teacher' AND sm.is_active)
 on conflict(absence_id,session_id,lesson_date) do nothing;
 -- If this teacher was already assigned cover, revoke only future/current overlapping cover in this school.
 for v_old in select sa.id,sa.affected_session_id from tl.substitution_assignments sa join tl.absence_affected_sessions aa on aa.id=sa.affected_session_id join tl.staff_absence_requests ar on ar.id=aa.absence_id join tl.terms t on t.id=ar.term_id
 join tl.bell_periods_for_date(v_school,v_ar.absence_date) bt on bt.period_no=sa.period_no
 where t.school_id=v_school and sa.substitute_staff_id=v_ar.staff_id and sa.lesson_date=v_ar.absence_date and sa.status='approved'
 and (sa.lesson_date+bt.end_time) at time zone 'Asia/Riyadh'>now()
 and (v_ar.start_time is null or (v_ar.start_time<bt.end_time and v_ar.end_time>bt.start_time))
 order by sa.period_no,sa.id
 loop
  update tl.substitution_assignments set status='cancelled' where id=v_old.id;
  update tl.absence_affected_sessions set status='pending' where id=v_old.affected_session_id;
  v_replan:=array_append(v_replan,v_old.affected_session_id);
 end loop;
 -- Every still-active affected session must be represented once, including rows with a null choice.
 select count(*) into v_valid_count
 from tl.absence_affected_sessions a
 join jsonb_to_recordset(p_choices) as x(session_id uuid,staff_id uuid) on x.session_id=a.session_id
 where a.absence_id=v_ar.id and (a.lesson_date+(a.occurrence_snapshot->>'lesson_end')::time) at time zone 'Asia/Riyadh'>now();
 select count(*) into v_expected from tl.absence_affected_sessions a where a.absence_id=v_ar.id
 and (a.lesson_date+(a.occurrence_snapshot->>'lesson_end')::time) at time zone 'Asia/Riyadh'>now();
 if v_valid_count<>jsonb_array_length(p_choices) or v_valid_count<>v_expected then raise exception 'OPS_STALE_REQUEST';end if;
 -- Recheck each chosen teacher against current workload, timetable, identity and supervision.
 -- Any unavailable choice aborts the whole transaction; no silent substitute or partial approval.
 for v_pick in select a.id,a.session_id,x.staff_id from tl.absence_affected_sessions a
 join jsonb_to_recordset(p_choices) as x(session_id uuid,staff_id uuid) on x.session_id=a.session_id
 where a.absence_id=v_ar.id order by (a.occurrence_snapshot->>'period_no')::int,a.id
 loop
  if v_pick.staff_id is not null then
   if not exists(select 1 from tl.ops_session_candidates_v1(v_pick.session_id,v_ar.absence_date,p_platform_id) c where c.substitute_staff_id=v_pick.staff_id) then raise exception 'OPS_SUBSTITUTE_UNAVAILABLE';end if;
   v_requested:=tl.ops_assign_best(v_pick.id,v_pick.staff_id);
   if v_requested is null then raise exception 'OPS_SUBSTITUTE_UNAVAILABLE';end if;
  end if;
 end loop;
 -- Replan other assignments lost due to the newly approved absence after honoring selected choices.
 foreach v_affected in array v_replan loop perform tl.ops_assign_best(v_affected,null); end loop;
 select count(*),count(*) filter(where status='covered') into v_total,v_covered from tl.absence_affected_sessions where absence_id=v_ar.id;
 insert into tl.audit_log(school_id,action,entity_type,entity_id,details) values(v_school,'absence_request_approve','absence_request',v_ar.id::text,jsonb_build_object('external_actor',p_external_user_id,'before','pending','after','approved','affected',v_total,'covered',v_covered,'replanned',cardinality(v_replan)));
 return jsonb_build_object('request_id',v_ar.id,'status','approved','affected',v_total,'covered',v_covered,'uncovered',v_total-v_covered,'replanned',cardinality(v_replan));
end;
$function$;

revoke all on function tl.ops_review_request_selected_v2(uuid,uuid,uuid,text,uuid,text,text,jsonb) from public,anon,authenticated,service_role;
CREATE OR REPLACE FUNCTION public.tl_ops_admin_direct_cover_selected_v2(p_platform_id uuid, p_source_school_id uuid, p_external_user_id uuid, p_role text, p_staff_id uuid, p_date date, p_request_type text, p_start_time time without time zone, p_end_time time without time zone, p_reason text, p_choices jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_school uuid; v_self uuid; v_id uuid; v_result jsonb; v_existing boolean;
BEGIN
 IF p_role IS DISTINCT FROM 'admin' THEN RAISE EXCEPTION 'OPS_DENIED'; END IF;
 SELECT school_id,staff_id INTO STRICT v_school,v_self FROM tl.ops_scope(p_platform_id,p_source_school_id,p_external_user_id,p_role);
 PERFORM tl.ops_lock_school(v_school);
 SELECT ar.id INTO v_id
 FROM tl.staff_absence_requests ar JOIN tl.terms t ON t.id=ar.term_id
 WHERE t.school_id=v_school AND t.status='published' AND p_date BETWEEN t.start_date AND t.end_date
 AND ar.staff_id=p_staff_id AND ar.absence_date=p_date AND ar.request_type=p_request_type AND ar.status='pending'
 AND ar.start_time IS NOT DISTINCT FROM p_start_time AND ar.end_time IS NOT DISTINCT FROM p_end_time
 ORDER BY ar.id LIMIT 1 FOR UPDATE OF ar;
 v_existing:=FOUND;
 IF NOT v_existing THEN
  v_result:=public.tl_ops_create_request(p_platform_id,p_source_school_id,p_external_user_id,p_role,p_staff_id,p_date,p_request_type,p_start_time,p_end_time,p_reason);
  v_id:=(v_result->>'request_id')::uuid;
 END IF;
 v_result:=tl.ops_review_request_selected_v2(p_platform_id,p_source_school_id,p_external_user_id,p_role,v_id,'approve',CASE WHEN v_existing THEN p_reason ELSE NULL END,p_choices);
 INSERT INTO tl.audit_log(school_id,actor_staff_id,action,entity_type,entity_id,details)
 VALUES(v_school,v_self,'admin_direct_cover_selected_v2','absence_request',v_id::text,jsonb_build_object('external_actor',p_external_user_id,'existing_request',v_existing,'affected',v_result->'affected','covered',v_result->'covered','uncovered',v_result->'uncovered'));
 RETURN v_result || jsonb_build_object('direct',true,'existing_request',v_existing);
END;
$function$;

revoke all on function public.tl_ops_admin_direct_cover_selected_v2(uuid,uuid,uuid,text,uuid,date,text,time,time,text,jsonb) from public,anon,authenticated;
grant execute on function public.tl_ops_admin_direct_cover_selected_v2(uuid,uuid,uuid,text,uuid,date,text,time,time,text,jsonb) to service_role;
create or replace function public.tl_ops_cover_plan_selected_v2(p_platform_id uuid,p_source_school_id uuid,p_external_user_id uuid,p_role text,p_staff_id uuid,p_date date,p_request_type text,p_start_time time,p_end_time time)
returns jsonb language sql stable security invoker set search_path to '' as $$
 select public.tl_ops_cover_plan_v1(p_platform_id,p_source_school_id,p_external_user_id,p_role,p_staff_id,p_date,p_request_type,p_start_time,p_end_time) || jsonb_build_object('selection_ready',true)
$$;
revoke all on function public.tl_ops_cover_plan_selected_v2(uuid,uuid,uuid,text,uuid,date,text,time,time) from public,anon,authenticated;
grant execute on function public.tl_ops_cover_plan_selected_v2(uuid,uuid,uuid,text,uuid,date,text,time,time) to service_role;

-- Explicit receipt signature is separate from historic acknowledgements.
CREATE TABLE IF NOT EXISTS tl.cover_receipt_signatures_v2 (
 assignment_id uuid PRIMARY KEY REFERENCES tl.substitution_assignments(id),
 signer_staff_id uuid NOT NULL REFERENCES tl.staff(id),
 signed_by_external_user_id uuid NOT NULL,
 platform_id uuid NOT NULL,
 signed_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE tl.cover_receipt_signatures_v2 ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON tl.cover_receipt_signatures_v2 FROM public,anon,authenticated,service_role;
CREATE OR REPLACE FUNCTION public.tl_ops_sign_cover_v2(p_platform_id uuid,p_source_school_id uuid,p_external_user_id uuid,p_role text,p_assignment_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_school uuid; v_self uuid; v_signed timestamptz;
BEGIN
 IF p_role IS DISTINCT FROM 'teacher' THEN RAISE EXCEPTION 'OPS_DENIED'; END IF;
 SELECT school_id,staff_id INTO STRICT v_school,v_self FROM tl.ops_scope(p_platform_id,p_source_school_id,p_external_user_id,p_role);
 PERFORM tl.ops_lock_school(v_school);
 PERFORM 1 FROM tl.substitution_assignments sa
 JOIN tl.absence_affected_sessions af ON af.id=sa.affected_session_id
 JOIN tl.staff_absence_requests ar ON ar.id=af.absence_id
 JOIN tl.terms t ON t.id=ar.term_id
 WHERE sa.id=p_assignment_id AND sa.substitute_staff_id=v_self AND t.school_id=v_school AND sa.status='approved' FOR UPDATE OF sa;
 IF NOT FOUND THEN RAISE EXCEPTION 'OPS_REQUEST_DENIED'; END IF;
 PERFORM public.tl_ops_ack_cover(p_platform_id,p_source_school_id,p_external_user_id,p_role,p_assignment_id);
 INSERT INTO tl.cover_receipt_signatures_v2(assignment_id,signer_staff_id,signed_by_external_user_id,platform_id)
 VALUES(p_assignment_id,v_self,p_external_user_id,p_platform_id) ON CONFLICT(assignment_id) DO NOTHING;
 SELECT signed_at INTO STRICT v_signed FROM tl.cover_receipt_signatures_v2 WHERE assignment_id=p_assignment_id AND signer_staff_id=v_self;
 RETURN jsonb_build_object('assignment_id',p_assignment_id,'signed_at',v_signed);
END;
$$;
REVOKE ALL ON FUNCTION public.tl_ops_sign_cover_v2(uuid,uuid,uuid,text,uuid) FROM public,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.tl_ops_sign_cover_v2(uuid,uuid,uuid,text,uuid) TO service_role;

-- Reuse the existing scoped day API; return signatures only for assignments it already authorizes.
CREATE OR REPLACE FUNCTION public.tl_ops_day_selected_v2(p_platform_id uuid,p_source_school_id uuid,p_external_user_id uuid,p_role text,p_date date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_day jsonb; v_signatures jsonb;
BEGIN
 v_day:=public.tl_ops_day(p_platform_id,p_source_school_id,p_external_user_id,p_role,p_date);
 SELECT coalesce(jsonb_object_agg(s.assignment_id::text,to_jsonb(s.signed_at)),'{}'::jsonb) INTO v_signatures
 FROM tl.cover_receipt_signatures_v2 s
 WHERE s.assignment_id IN (
  SELECT (a->>'id')::uuid FROM jsonb_array_elements(coalesce(v_day->'assignments','[]'::jsonb)) a WHERE a->>'id' IS NOT NULL
  UNION
  SELECT (af->'assignment'->>'id')::uuid FROM jsonb_array_elements(coalesce(v_day->'requests','[]'::jsonb)) r
  CROSS JOIN LATERAL jsonb_array_elements(coalesce(r->'affected','[]'::jsonb)) af WHERE af->'assignment'->>'id' IS NOT NULL
 );
 RETURN v_day || jsonb_build_object('coverage_signing_ready',true,'coverage_signatures',v_signatures);
END;
$$;
REVOKE ALL ON FUNCTION public.tl_ops_day_selected_v2(uuid,uuid,uuid,text,date) FROM public,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.tl_ops_day_selected_v2(uuid,uuid,uuid,text,date) TO service_role;

commit;
