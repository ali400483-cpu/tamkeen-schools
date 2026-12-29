-- Disposable test fixture, never run against a populated database. No school records.
CREATE SCHEMA tl;
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE ROLE service_role NOLOGIN;
CREATE TABLE tl.absence_affected_sessions(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 absence_id uuid NOT NULL,
 session_id uuid NOT NULL,
 lesson_date date NOT NULL,
 status text DEFAULT 'pending'::text NOT NULL,
 created_at timestamp with time zone DEFAULT now() NOT NULL,
 occurrence_snapshot jsonb DEFAULT '{}'::jsonb NOT NULL,
 UNIQUE(absence_id,session_id,lesson_date)
);
CREATE TABLE tl.audit_log(
 id bigint GENERATED ALWAYS AS IDENTITY NOT NULL PRIMARY KEY,
 school_id uuid,
 actor_staff_id uuid,
 action text NOT NULL,
 entity_type text NOT NULL,
 entity_id text,
 details jsonb DEFAULT '{}'::jsonb,
 created_at timestamp with time zone DEFAULT now()
);
CREATE TABLE tl.classrooms(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 department_id uuid NOT NULL,
 grade_id uuid NOT NULL,
 code text NOT NULL,
 name_ar text NOT NULL,
 name_en text,
 section text,
 gender text,
 is_active boolean DEFAULT true NOT NULL,
 created_at timestamp with time zone DEFAULT now()
);
CREATE TABLE tl.daily_supervision_assignments(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 term_id uuid NOT NULL,
 staff_id uuid NOT NULL,
 duty_date date NOT NULL,
 duty_title text NOT NULL,
 location text NOT NULL,
 start_time time without time zone,
 end_time time without time zone,
 duty_scope text,
 status text DEFAULT 'assigned'::text NOT NULL,
 created_by_external_user_id uuid NOT NULL,
 created_at timestamp with time zone DEFAULT now() NOT NULL,
 acknowledged_at timestamp with time zone,
 completed_at timestamp with time zone,
 completed_by_external_user_id uuid,
 completion_role text,
 replaces_id uuid,
 status_reason text
);
CREATE TABLE tl.school_periods(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 school_id uuid NOT NULL,
 period_no smallint NOT NULL,
 name_ar text NOT NULL,
 start_time time without time zone,
 end_time time without time zone,
 is_active boolean DEFAULT true NOT NULL
);
CREATE TABLE tl.school_platforms(
 school_id uuid NOT NULL,
 platform_id uuid NOT NULL,
 external_school_id text,
 is_active boolean DEFAULT true NOT NULL
);
CREATE TABLE tl.schools(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 code text NOT NULL,
 name_ar text NOT NULL,
 name_en text,
 gender text,
 is_active boolean DEFAULT true,
 created_at timestamp with time zone DEFAULT now()
);
CREATE TABLE tl.session_classrooms(
 session_id uuid NOT NULL,
 version_id uuid NOT NULL,
 classroom_id uuid NOT NULL,
 day_no smallint NOT NULL,
 period_no smallint NOT NULL
);
CREATE TABLE tl.staff(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 auth_user_id uuid,
 full_name text NOT NULL,
 email text,
 employee_number text,
 is_active boolean DEFAULT true NOT NULL,
 created_at timestamp with time zone DEFAULT now(),
 updated_at timestamp with time zone DEFAULT now()
);
CREATE TABLE tl.staff_absence_requests(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 term_id uuid NOT NULL,
 staff_id uuid NOT NULL,
 request_type text NOT NULL,
 absence_date date NOT NULL,
 start_time time without time zone,
 end_time time without time zone,
 reason text,
 status text DEFAULT 'pending'::text NOT NULL,
 reviewed_by uuid,
 reviewed_at timestamp with time zone,
 review_notes text,
 created_at timestamp with time zone DEFAULT now() NOT NULL
);
CREATE TABLE tl.staff_departments(
 staff_id uuid NOT NULL,
 department_id uuid NOT NULL,
 is_active boolean DEFAULT true NOT NULL
);
CREATE TABLE tl.staff_identities(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 staff_id uuid NOT NULL,
 platform_id uuid NOT NULL,
 external_user_id uuid NOT NULL,
 verified_at timestamp with time zone,
 created_at timestamp with time zone DEFAULT now()
);
CREATE TABLE tl.staff_memberships(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 staff_id uuid NOT NULL,
 school_id uuid NOT NULL,
 role text NOT NULL,
 is_active boolean DEFAULT true NOT NULL,
 created_at timestamp with time zone DEFAULT now()
);
CREATE TABLE tl.staff_subjects(
 staff_id uuid NOT NULL,
 department_id uuid NOT NULL,
 grade_id uuid NOT NULL,
 subject_id uuid NOT NULL,
 is_primary boolean DEFAULT false NOT NULL
);
CREATE TABLE tl.staff_workload(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 term_id uuid NOT NULL,
 staff_id uuid NOT NULL,
 target_periods integer,
 max_daily_periods integer,
 max_weekly_periods integer,
 substitution_enabled boolean DEFAULT true NOT NULL,
 notes text
);
CREATE TABLE tl.subjects(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 code text NOT NULL,
 curriculum_id uuid NOT NULL,
 name_ar text NOT NULL,
 name_en text,
 language_code text DEFAULT 'ar'::text,
 is_active boolean DEFAULT true
);
CREATE TABLE tl.substitution_assignments(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 affected_session_id uuid NOT NULL,
 substitute_staff_id uuid NOT NULL,
 lesson_date date NOT NULL,
 day_no smallint NOT NULL,
 period_no smallint NOT NULL,
 coverage_type text DEFAULT 'supervision'::text NOT NULL,
 status text DEFAULT 'proposed'::text NOT NULL,
 assigned_by uuid,
 approved_at timestamp with time zone,
 acknowledged_at timestamp with time zone,
 notes text,
 created_at timestamp with time zone DEFAULT now() NOT NULL
);
CREATE TABLE tl.substitution_notifications(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 assignment_id uuid NOT NULL,
 staff_id uuid NOT NULL,
 notification_type text NOT NULL,
 title text NOT NULL,
 message text NOT NULL,
 scheduled_at timestamp with time zone DEFAULT now() NOT NULL,
 delivered_at timestamp with time zone,
 read_at timestamp with time zone,
 acknowledged_at timestamp with time zone,
 status text DEFAULT 'pending'::text NOT NULL,
 created_at timestamp with time zone DEFAULT now() NOT NULL
);
CREATE TABLE tl.teaching_sessions(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 version_id uuid NOT NULL,
 staff_id uuid NOT NULL,
 subject_id uuid,
 day_no smallint NOT NULL,
 period_no smallint NOT NULL,
 session_type text DEFAULT 'lesson'::text NOT NULL,
 is_shared boolean DEFAULT false NOT NULL,
 review_status text DEFAULT 'pending'::text NOT NULL,
 notes text,
 created_at timestamp with time zone DEFAULT now()
);
CREATE TABLE tl.terms(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 school_id uuid NOT NULL,
 academic_year text NOT NULL,
 semester integer NOT NULL,
 status text DEFAULT 'draft'::text NOT NULL,
 start_date date,
 end_date date
);
CREATE TABLE tl.timetable_versions(
 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
 term_id uuid NOT NULL,
 version_no integer NOT NULL,
 title text NOT NULL,
 status text DEFAULT 'draft'::text NOT NULL,
 created_at timestamp with time zone DEFAULT now(),
 published_at timestamp with time zone
);
CREATE UNIQUE INDEX fixture_active_assignment ON tl.substitution_assignments(affected_session_id) WHERE status IN ('approved','completed');
CREATE UNIQUE INDEX fixture_period_cover ON tl.substitution_assignments(substitute_staff_id,lesson_date,period_no) WHERE status IN ('approved','completed');
CREATE TABLE tl.notification_settings(school_id uuid PRIMARY KEY,substitution_alert_enabled boolean NOT NULL DEFAULT true,reminder_enabled boolean NOT NULL DEFAULT true,reminder_minutes integer NOT NULL DEFAULT 10,sound_enabled boolean NOT NULL DEFAULT false,sound_minutes integer NOT NULL DEFAULT 5);
-- Calendar and timing are synthetic fixtures; the actual selection, identity, assignment and notification routines below use their normal logic.
CREATE FUNCTION tl.is_instruction_day(p_term uuid,p_date date) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT EXISTS(SELECT 1 FROM tl.terms WHERE id=p_term AND p_date BETWEEN start_date AND end_date) $$;
CREATE FUNCTION tl.bell_periods_for_date(p_school uuid,p_date date) RETURNS TABLE(period_no smallint,start_time time,end_time time) LANGUAGE sql STABLE AS $$ SELECT sp.period_no,sp.start_time,sp.end_time FROM tl.school_periods sp WHERE sp.school_id=p_school AND sp.is_active AND sp.start_time IS NOT NULL AND sp.end_time IS NOT NULL $$;
CREATE OR REPLACE FUNCTION public.tl_resolve_school(p_platform_id uuid, p_external_school_id text)
 RETURNS uuid
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
    SELECT
        CASE WHEN COUNT(*) = 1
        THEN (array_agg(sp.school_id))[1]
        ELSE NULL
        END
    FROM tl.school_platforms sp
    WHERE sp.platform_id = p_platform_id
      AND sp.external_school_id = p_external_school_id
      AND sp.is_active = true;
$function$;
CREATE OR REPLACE FUNCTION public.tl_resolve_teacher(p_school_id uuid, p_platform_id uuid, p_external_user_id uuid)
 RETURNS uuid
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
    SELECT CASE
        WHEN COUNT(DISTINCT s.id) = 1
        THEN (array_agg(DISTINCT s.id))[1]
        ELSE NULL
    END
    FROM tl.staff s
    JOIN tl.staff_identities i
        ON i.staff_id = s.id
    JOIN tl.staff_memberships m
        ON m.staff_id = s.id
    WHERE i.platform_id = p_platform_id
      AND i.external_user_id::text =
          p_external_user_id::text
      AND i.verified_at IS NOT NULL
      AND m.school_id = p_school_id
      AND m.role = 'teacher'
      AND m.is_active = true
      AND s.is_active = true;
$function$;
CREATE OR REPLACE FUNCTION tl.ops_scope(p_platform uuid, p_source_school uuid, p_actor uuid, p_role text)
 RETURNS TABLE(school_id uuid, staff_id uuid)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if p_platform is null or p_source_school is null or p_actor is null or p_role is null or p_role not in ('admin','teacher') then raise exception 'OPS_DENIED'; end if;
 school_id:=public.tl_resolve_school(p_platform,p_source_school::text);
 if school_id is null or not exists(select 1 from tl.schools s where s.id=school_id and s.is_active) then raise exception 'OPS_SCHOOL_UNLINKED'; end if;
 if p_role='teacher' then
  staff_id:=public.tl_resolve_teacher(school_id,p_platform,p_actor);
  if staff_id is null then raise exception 'OPS_TEACHER_UNLINKED'; end if;
 end if;
 return next;
end;
$function$;
CREATE OR REPLACE FUNCTION tl.ops_lock_school(p_school uuid)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select pg_advisory_xact_lock(hashtextextended('tl-ops-school:'||p_school::text,0));
$function$;
CREATE OR REPLACE FUNCTION tl.ops_session_candidates_v1(p_session uuid, p_date date, p_platform uuid)
 RETURNS TABLE(substitute_staff_id uuid, substitute_teacher text, exact_subject_match boolean, department_match boolean, weekly_lessons bigint, daily_lessons bigint, daily_cover bigint, substitution_count bigint, recommended_coverage text)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 WITH target AS MATERIALIZED (
  SELECT ts.id,ts.staff_id,ts.subject_id,ts.version_id,ts.day_no,ts.period_no,t.id AS term_id,t.school_id,t.start_date,t.end_date,bt.start_time,bt.end_time
  FROM tl.teaching_sessions ts JOIN tl.timetable_versions v ON v.id=ts.version_id AND v.status='published'
  JOIN tl.terms t ON t.id=v.term_id AND t.status='published'
  JOIN tl.schools sch ON sch.id=t.school_id AND sch.is_active
  JOIN tl.school_periods sp ON sp.school_id=t.school_id AND sp.period_no=ts.period_no AND sp.is_active
  JOIN LATERAL tl.bell_periods_for_date(t.school_id,p_date) bt ON bt.period_no=ts.period_no
  WHERE ts.id=p_session AND p_date BETWEEN t.start_date AND t.end_date AND ts.day_no=extract(dow from p_date)::int+1
  AND tl.is_instruction_day(t.id,p_date) AND (p_date+bt.end_time) AT TIME ZONE 'Asia/Riyadh'>now()
  AND NOT EXISTS(SELECT 1 FROM tl.timetable_versions newer WHERE newer.term_id=t.id AND newer.status='published' AND newer.version_no>v.version_no)
 ), loads AS MATERIALIZED (
  SELECT ts.staff_id,count(*) weekly_lessons,count(*) FILTER(WHERE ts.day_no=t.day_no) daily_lessons
  FROM target t JOIN tl.teaching_sessions ts ON ts.version_id=t.version_id GROUP BY ts.staff_id
 ), choices AS MATERIALIZED (
  SELECT m.staff_id AS substitute_staff_id,st.full_name AS substitute_teacher,
    NOT EXISTS(SELECT 1 FROM tl.session_classrooms sc JOIN tl.classrooms c ON c.id=sc.classroom_id WHERE sc.session_id=t.id AND NOT EXISTS(SELECT 1 FROM tl.staff_subjects ss WHERE ss.staff_id=m.staff_id AND ss.department_id=c.department_id AND ss.grade_id=c.grade_id AND ss.subject_id=t.subject_id)) AS exact_subject_match,
    NOT EXISTS(SELECT 1 FROM tl.session_classrooms sc JOIN tl.classrooms c ON c.id=sc.classroom_id WHERE sc.session_id=t.id AND NOT EXISTS(SELECT 1 FROM tl.staff_departments sd WHERE sd.staff_id=m.staff_id AND sd.department_id=c.department_id AND sd.is_active)) AS department_match,
    w.weekly_lessons,w.daily_lessons,co.daily_cover,co.substitution_count
  FROM target t JOIN tl.staff_memberships m ON m.school_id=t.school_id AND m.role='teacher' AND m.is_active AND m.staff_id<>t.staff_id
  JOIN tl.staff st ON st.id=m.staff_id AND st.is_active
  JOIN loads w ON w.staff_id=m.staff_id
  JOIN tl.staff_workload sw ON sw.term_id=t.term_id AND sw.staff_id=m.staff_id AND sw.substitution_enabled AND sw.max_daily_periods IS NOT NULL AND sw.max_weekly_periods IS NOT NULL
  CROSS JOIN LATERAL (
   SELECT count(*) FILTER(WHERE sa.lesson_date=p_date) daily_cover,
          count(*) FILTER(WHERE sa.lesson_date BETWEEN p_date-(t.day_no-1) AND p_date+(7-t.day_no)) weekly_cover,
          count(*) FILTER(WHERE sa.lesson_date BETWEEN t.start_date AND t.end_date) substitution_count
   FROM tl.substitution_assignments sa WHERE sa.substitute_staff_id=m.staff_id AND sa.status IN ('approved','completed')
   AND sa.lesson_date BETWEEN least(t.start_date,p_date-(t.day_no-1)) AND greatest(t.end_date,p_date+(7-t.day_no))
  ) co
  WHERE w.daily_lessons+co.daily_cover+1<=sw.max_daily_periods AND w.weekly_lessons+co.weekly_cover+1<=sw.max_weekly_periods
  AND EXISTS(SELECT 1 FROM tl.staff_identities si JOIN tl.school_platforms mp ON mp.platform_id=si.platform_id AND mp.school_id=t.school_id AND mp.is_active WHERE si.staff_id=m.staff_id AND si.verified_at IS NOT NULL AND (p_platform IS NULL OR si.platform_id=p_platform))
  AND NOT EXISTS(SELECT 1 FROM tl.teaching_sessions ts WHERE ts.version_id=t.version_id AND ts.staff_id=m.staff_id AND ts.day_no=t.day_no AND ts.period_no=t.period_no)
  AND NOT EXISTS(SELECT 1 FROM tl.daily_supervision_assignments d WHERE d.staff_id=m.staff_id AND d.duty_date=p_date AND d.status IN ('assigned','completed') AND d.duty_scope='period' AND d.start_time<t.end_time AND d.end_time>t.start_time)
  AND NOT EXISTS(SELECT 1 FROM tl.staff_absence_requests ar WHERE ar.staff_id=m.staff_id AND ar.absence_date=p_date AND ar.status='approved' AND (ar.start_time IS NULL OR ar.start_time<t.end_time AND ar.end_time>t.start_time))
  AND NOT EXISTS(SELECT 1 FROM tl.substitution_assignments sa WHERE sa.substitute_staff_id=m.staff_id AND sa.lesson_date=p_date AND sa.period_no=t.period_no AND sa.status IN ('approved','completed'))
 )
 SELECT c.*,CASE WHEN c.exact_subject_match THEN 'teaching' ELSE 'supervision' END
 FROM choices c ORDER BY c.exact_subject_match DESC,c.department_match DESC,c.substitution_count,c.weekly_lessons,c.substitute_staff_id
$function$;
CREATE OR REPLACE FUNCTION tl.ops_assign_best(p_affected uuid, p_requested_staff uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v record; v_id uuid;
begin
 SELECT c.substitute_staff_id,c.recommended_coverage,a.lesson_date,ts.day_no,ts.period_no INTO v
 FROM tl.absence_affected_sessions a JOIN tl.staff_absence_requests ar ON ar.id=a.absence_id AND ar.status='approved' AND ar.absence_date=a.lesson_date
 JOIN tl.terms t ON t.id=ar.term_id
 JOIN tl.teaching_sessions ts ON ts.id=a.session_id AND ts.staff_id=ar.staff_id
 JOIN tl.timetable_versions tv ON tv.id=ts.version_id AND tv.term_id=t.id
 JOIN LATERAL tl.bell_periods_for_date(t.school_id,a.lesson_date) bt ON bt.period_no=ts.period_no
 CROSS JOIN LATERAL tl.ops_session_candidates_v1(a.session_id,a.lesson_date,NULL) c
 WHERE a.id=p_affected AND a.status='pending' AND (p_requested_staff IS NULL OR c.substitute_staff_id=p_requested_staff)
 AND (a.occurrence_snapshot->>'period_no')::int=ts.period_no AND (a.occurrence_snapshot->>'version_id')::uuid=ts.version_id
 AND (ar.start_time IS NULL OR ar.start_time<bt.end_time AND ar.end_time>bt.start_time)
 AND EXISTS(SELECT 1 FROM tl.staff_memberships sm WHERE sm.school_id=t.school_id AND sm.staff_id=ar.staff_id AND sm.role='teacher' AND sm.is_active)
 AND NOT EXISTS(SELECT 1 FROM tl.substitution_assignments x WHERE x.affected_session_id=a.id AND x.status IN ('approved','completed'))
 ORDER BY c.exact_subject_match DESC,c.department_match DESC,c.substitution_count,c.weekly_lessons,c.substitute_staff_id LIMIT 1;
 if not found then return null; end if;
 insert into tl.substitution_assignments(affected_session_id,substitute_staff_id,lesson_date,day_no,period_no,coverage_type,status,approved_at,notes)
 values(p_affected,v.substitute_staff_id,v.lesson_date,v.day_no,v.period_no,v.recommended_coverage,'approved',now(),case when p_requested_staff is null then 'اختيار آلي وفق التخصص والنصاب والانتظار' else 'اختيار الإدارة من البدلاء المتاحين' end) returning id into v_id;
 update tl.absence_affected_sessions set status='covered' where id=p_affected;
 return v_id;
end;
$function$;
CREATE OR REPLACE FUNCTION tl.ops_cover_plan_v1(p_platform_id uuid, p_source_school_id uuid, p_external_user_id uuid, p_role text, p_staff_id uuid, p_date date, p_request_type text, p_start_time time without time zone, p_end_time time without time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_school uuid;v_self uuid;v_term uuid;v_version uuid;v_timing boolean;v_day int;v_today date:=(now() at time zone 'Asia/Riyadh')::date;v_range_pending boolean;v_lessons jsonb;
BEGIN
 IF p_role IS DISTINCT FROM 'admin' THEN RAISE EXCEPTION 'OPS_DENIED';END IF;
 SELECT school_id,staff_id INTO STRICT v_school,v_self FROM tl.ops_scope(p_platform_id,p_source_school_id,p_external_user_id,p_role);
 IF p_staff_id IS NULL OR NOT EXISTS(SELECT 1 FROM tl.staff_memberships m JOIN tl.staff s ON s.id=m.staff_id AND s.is_active WHERE m.school_id=v_school AND m.staff_id=p_staff_id AND m.role='teacher' AND m.is_active) THEN RAISE EXCEPTION 'OPS_TEACHER_DENIED';END IF;
 IF p_date IS NULL OR p_date<v_today THEN RAISE EXCEPTION 'OPS_INVALID_DATE';END IF;
 IF p_request_type IS NULL OR p_request_type NOT IN ('absence','permission','official_duty') THEN RAISE EXCEPTION 'OPS_INVALID_TYPE';END IF;
 IF p_start_time IS NOT NULL AND p_end_time IS NOT NULL AND p_start_time>=p_end_time THEN RAISE EXCEPTION 'OPS_INVALID_TIME';END IF;
 SELECT t.id,v.id INTO v_term,v_version FROM tl.terms t JOIN tl.timetable_versions v ON v.term_id=t.id AND v.status='published'
 WHERE t.school_id=v_school AND t.status='published' AND p_date BETWEEN t.start_date AND t.end_date ORDER BY t.start_date DESC,v.version_no DESC LIMIT 1;
 IF v_term IS NULL OR NOT tl.is_instruction_day(v_term,p_date) THEN RAISE EXCEPTION 'OPS_NOT_INSTRUCTION_DAY';END IF;
 v_day:=extract(dow from p_date)::int+1;
 v_timing:=EXISTS(SELECT 1 FROM tl.school_periods sp WHERE sp.school_id=v_school AND sp.is_active)
 AND NOT EXISTS(SELECT 1 FROM tl.school_periods sp WHERE sp.school_id=v_school AND sp.is_active AND NOT EXISTS(SELECT 1 FROM tl.bell_periods_for_date(v_school,p_date) bt WHERE bt.period_no=sp.period_no));
 v_range_pending:=(p_request_type='permission' AND (p_start_time IS NULL OR p_end_time IS NULL)) OR ((p_start_time IS NULL)<>(p_end_time IS NULL));
 IF p_request_type='absence' THEN p_start_time:=NULL;p_end_time:=NULL;v_range_pending:=false;END IF;
 WITH lessons AS (
  SELECT ts.id session_id,ts.period_no,bt.start_time,bt.end_time,coalesce(sb.name_ar,sb.name_en) subject,
    coalesce((SELECT jsonb_agg(c.name_ar ORDER BY c.name_ar) FROM tl.session_classrooms sc JOIN tl.classrooms c ON c.id=sc.classroom_id WHERE sc.session_id=ts.id),'[]'::jsonb) classrooms,
    CASE WHEN v_range_pending THEN NULL WHEN p_start_time IS NULL THEN true WHEN NOT v_timing THEN NULL ELSE p_start_time<bt.end_time AND p_end_time>bt.start_time END affected,
    CASE WHEN bt.end_time IS NULL THEN NULL ELSE (p_date+bt.end_time) AT TIME ZONE 'Asia/Riyadh'<=now() END elapsed
  FROM tl.teaching_sessions ts JOIN tl.subjects sb ON sb.id=ts.subject_id
  JOIN tl.school_periods sp ON sp.school_id=v_school AND sp.period_no=ts.period_no AND sp.is_active
  LEFT JOIN LATERAL tl.bell_periods_for_date(v_school,p_date) bt ON bt.period_no=ts.period_no
  WHERE ts.version_id=v_version AND ts.staff_id=p_staff_id AND ts.day_no=v_day
 )
 SELECT coalesce(jsonb_agg(jsonb_build_object('session_id',l.session_id,'period_no',l.period_no,'subject',l.subject,'classrooms',l.classrooms,'lesson_start',l.start_time,'lesson_end',l.end_time,'affected',l.affected,'elapsed',l.elapsed,
 'candidates',CASE WHEN v_timing AND NOT v_range_pending AND l.affected IS TRUE AND l.elapsed IS FALSE THEN coalesce((SELECT jsonb_agg(jsonb_build_object('staff_id',c.substitute_staff_id,'teacher',c.substitute_teacher,'exact_subject_match',c.exact_subject_match,'department_match',c.department_match,'weekly_lessons',c.weekly_lessons,'daily_lessons',c.daily_lessons,'daily_cover',c.daily_cover,'substitution_count',c.substitution_count,'coverage_type',c.recommended_coverage) ORDER BY c.exact_subject_match DESC,c.department_match DESC,c.substitution_count,c.weekly_lessons,c.substitute_staff_id) FROM tl.ops_session_candidates_v1(l.session_id,p_date,p_platform_id) c),'[]'::jsonb) ELSE '[]'::jsonb END) ORDER BY l.period_no,l.session_id),'[]'::jsonb) INTO v_lessons FROM lessons l;
 RETURN jsonb_build_object('date',p_date,'staff_id',p_staff_id,'timing_ready',v_timing,'range_pending',v_range_pending,'workload_ready',EXISTS(SELECT 1 FROM tl.staff_workload sw WHERE sw.term_id=v_term AND sw.substitution_enabled AND sw.max_daily_periods IS NOT NULL AND sw.max_weekly_periods IS NOT NULL),'lessons',v_lessons);
END;
$function$;
CREATE OR REPLACE FUNCTION public.tl_ops_cover_plan_v1(p_platform_id uuid, p_source_school_id uuid, p_external_user_id uuid, p_role text, p_staff_id uuid, p_date date, p_request_type text, p_start_time time without time zone, p_end_time time without time zone)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 SELECT tl.ops_cover_plan_v1(p_platform_id,p_source_school_id,p_external_user_id,p_role,p_staff_id,p_date,p_request_type,p_start_time,p_end_time)
$function$;
CREATE OR REPLACE FUNCTION public.tl_ops_create_request(p_platform_id uuid, p_source_school_id uuid, p_external_user_id uuid, p_role text, p_staff_id uuid, p_date date, p_request_type text, p_start_time time without time zone, p_end_time time without time zone, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_school uuid; v_self uuid; v_teacher uuid; v_term uuid; v_id uuid;
begin
 select school_id,staff_id into strict v_school,v_self from tl.ops_scope(p_platform_id,p_source_school_id,p_external_user_id,p_role);
 v_teacher:=case when p_role='teacher' then v_self else p_staff_id end;
 if v_teacher is null or not exists(select 1 from tl.staff_memberships m join tl.staff s on s.id=m.staff_id and s.is_active where m.school_id=v_school and m.staff_id=v_teacher and m.role='teacher' and m.is_active) then raise exception 'OPS_TEACHER_DENIED'; end if;
 if p_date is null or p_date<(now() at time zone 'Asia/Riyadh')::date then raise exception 'OPS_INVALID_DATE'; end if;
 if p_request_type is null or p_request_type not in ('absence','permission','official_duty') then raise exception 'OPS_INVALID_TYPE'; end if;
 if (p_start_time is null)<>(p_end_time is null) or (p_start_time is not null and p_start_time>=p_end_time) or (p_request_type='permission' and p_start_time is null) or (p_request_type='absence' and p_start_time is not null) then raise exception 'OPS_INVALID_TIME'; end if;
 if char_length(coalesce(p_reason,''))>500 then raise exception 'OPS_REASON_TOO_LONG'; end if;
 perform tl.ops_lock_school(v_school);
 select t.id into v_term from tl.terms t where t.school_id=v_school and t.status='published' and p_date between t.start_date and t.end_date and exists(select 1 from tl.timetable_versions v where v.term_id=t.id and v.status='published') order by t.start_date desc,t.id limit 1;
 if v_term is null or not tl.is_instruction_day(v_term,p_date) then raise exception 'OPS_NOT_INSTRUCTION_DAY'; end if;
 if exists(select 1 from tl.staff_absence_requests ar where ar.term_id=v_term and ar.staff_id=v_teacher and ar.absence_date=p_date and ar.status in ('pending','approved') and (p_start_time is null or ar.start_time is null or (p_start_time<ar.end_time and p_end_time>ar.start_time))) then raise exception 'OPS_DUPLICATE_REQUEST'; end if;
 insert into tl.staff_absence_requests(term_id,staff_id,request_type,absence_date,start_time,end_time,reason)
 values(v_term,v_teacher,p_request_type,p_date,p_start_time,p_end_time,nullif(btrim(p_reason),'')) returning id into v_id;
 insert into tl.audit_log(school_id,actor_staff_id,action,entity_type,entity_id,details)
 values(v_school,v_self,'absence_request_create','absence_request',v_id::text,jsonb_build_object('external_actor',p_external_user_id,'role',p_role,'staff_id',v_teacher,'date',p_date,'type',p_request_type));
 return jsonb_build_object('request_id',v_id,'status','pending');
end;
$function$;
CREATE OR REPLACE FUNCTION public.tl_ops_ack_cover(p_platform_id uuid, p_source_school_id uuid, p_external_user_id uuid, p_role text, p_assignment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_school uuid; v_self uuid; v_id uuid;
begin
 select school_id,staff_id into strict v_school,v_self from tl.ops_scope(p_platform_id,p_source_school_id,p_external_user_id,p_role);
 if p_role<>'teacher' then raise exception 'OPS_DENIED'; end if;
 update tl.substitution_assignments sa set acknowledged_at=coalesce(sa.acknowledged_at,now())
 from tl.absence_affected_sessions aa join tl.staff_absence_requests ar on ar.id=aa.absence_id join tl.terms t on t.id=ar.term_id
 where sa.affected_session_id=aa.id and sa.id=p_assignment_id and sa.substitute_staff_id=v_self and t.school_id=v_school and sa.status='approved' returning sa.id into v_id;
 if not found then raise exception 'OPS_REQUEST_DENIED'; end if;
 update tl.substitution_notifications set acknowledged_at=coalesce(acknowledged_at,now()),read_at=coalesce(read_at,now()),status='read' where assignment_id=v_id and staff_id=v_self and notification_type='assignment' and status in ('pending','delivered','read');
 return jsonb_build_object('assignment_id',v_id,'acknowledged',true);
end;
$function$;
-- Staff-role scope is not covered by this fixture; test only admin/teacher through real ops_scope.
CREATE FUNCTION tl.waiting_scope_v438(p_platform uuid,p_school uuid,p_actor uuid,p_role text) RETURNS TABLE(school_id uuid,staff_id uuid) LANGUAGE sql STABLE AS $$ SELECT * FROM tl.ops_scope(p_platform,p_school,p_actor,p_role) $$;
CREATE OR REPLACE FUNCTION public.tl_ops_day(p_platform_id uuid, p_source_school_id uuid, p_external_user_id uuid, p_role text, p_date date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_school uuid; v_self uuid; v_today date:=(now() at time zone 'Asia/Riyadh')::date; v_date date; v_term tl.terms%rowtype; v_requests jsonb; v_assignments jsonb; v_teachers jsonb; v_pending_dates jsonb; v_assignment_dates jsonb:='[]'::jsonb; v_due_notifications jsonb:='[]'::jsonb; v_timing boolean;
begin
 select school_id,staff_id into strict v_school,v_self from tl.waiting_scope_v438(p_platform_id,p_source_school_id,p_external_user_id,p_role);
 select t.* into v_term from tl.terms t where t.school_id=v_school and t.status='published' and exists(select 1 from tl.timetable_versions v where v.term_id=t.id and v.status='published')
 and (p_date is null or p_date between t.start_date and t.end_date)
 order by case when v_today between t.start_date and t.end_date then 0 when t.start_date>v_today then 1 else 2 end,abs(t.start_date-v_today),t.id limit 1;
 if v_term.id is null then return jsonb_build_object('role',p_role,'today',v_today,'date',coalesce(p_date,v_today),'term',null,'requests','[]'::jsonb,'assignments','[]'::jsonb,'teachers','[]'::jsonb,'pending_dates','[]'::jsonb,'timing_ready',false,'instruction_day',false); end if;
 v_date:=coalesce(p_date,greatest(v_today,v_term.start_date));
 v_timing:=exists(select 1 from tl.school_periods sp where sp.school_id=v_school and sp.is_active)
 and not exists(select 1 from tl.school_periods sp where sp.school_id=v_school and sp.is_active and not exists(select 1 from tl.bell_periods_for_date(v_school,v_date) bt where bt.period_no=sp.period_no));
 select coalesce(jsonb_agg(jsonb_build_object('id',case when p_role='staff' then null else a.id end,'teacher',s.full_name,'staff_id',case when p_role='staff' then null else a.staff_id end,'type',case when p_role='staff' then 'coverage' else a.request_type end,'date',a.absence_date,'start_time',case when p_role='staff' then null else a.start_time end,'end_time',case when p_role='staff' then null else a.end_time end,'reason',case when p_role='staff' then null else a.reason end,'status',a.status,'review_notes',case when p_role='staff' then null else a.review_notes end,
 'affected',coalesce((select jsonb_agg(jsonb_build_object('id',af.id,'status',af.status,'snapshot',case when p_role='staff' then jsonb_build_object('period_no',af.occurrence_snapshot->'period_no','subject',af.occurrence_snapshot->'subject','classrooms',af.occurrence_snapshot->'classrooms','lesson_start',af.occurrence_snapshot->'lesson_start','lesson_end',af.occurrence_snapshot->'lesson_end') else af.occurrence_snapshot end,
 'needs_review',not exists(select 1 from tl.teaching_sessions ts where ts.id=af.session_id and ts.period_no=(af.occurrence_snapshot->>'period_no')::int and ts.day_no=(af.occurrence_snapshot->>'day_no')::int and ts.staff_id=(af.occurrence_snapshot->>'staff_id')::uuid and ts.subject_id=(af.occurrence_snapshot->>'subject_id')::uuid and exists(select 1 from tl.timetable_versions current_version where current_version.id=ts.version_id and current_version.status='published' and not exists(select 1 from tl.timetable_versions newer where newer.term_id=current_version.term_id and newer.status='published' and newer.version_no>current_version.version_no))),
 'assignment',case when p_role in ('admin','staff') then (select jsonb_build_object('id',sa.id,'teacher',ss.full_name,'staff_id',sa.substitute_staff_id,'acknowledged_at',sa.acknowledged_at,'status',sa.status,'coverage_type',sa.coverage_type) from tl.substitution_assignments sa join tl.staff ss on ss.id=sa.substitute_staff_id where sa.affected_session_id=af.id and sa.status in ('approved','completed') order by sa.created_at desc limit 1) else null end,
 'candidates',case when p_role in ('admin','staff') then coalesce((select jsonb_agg(jsonb_build_object('staff_id',c.substitute_staff_id,'teacher',c.substitute_teacher,'exact_subject_match',c.exact_subject_match,'department_match',c.department_match,'weekly_lessons',c.weekly_lessons,'substitution_count',c.substitution_count,'coverage_type',c.recommended_coverage) order by c.exact_subject_match DESC,c.department_match DESC,c.substitution_count,c.weekly_lessons,c.substitute_staff_id) FROM tl.teaching_sessions ts CROSS JOIN LATERAL tl.ops_session_candidates_v1(af.session_id,af.lesson_date,p_platform_id) c WHERE ts.id=af.session_id AND ts.version_id=(af.occurrence_snapshot->>'version_id')::uuid AND ts.period_no=(af.occurrence_snapshot->>'period_no')::int AND ts.staff_id=a.staff_id AND a.status='approved' AND a.absence_date=af.lesson_date AND af.status<>'cancelled'),'[]'::jsonb) else '[]'::jsonb end)
 order by (af.occurrence_snapshot->>'period_no')::int,af.id) from tl.absence_affected_sessions af where af.absence_id=a.id),'[]'::jsonb))
 order by case a.status when 'pending' then 0 else 1 end,a.created_at desc),'[]'::jsonb) into v_requests
 from tl.staff_absence_requests a join tl.staff s on s.id=a.staff_id
 where a.term_id=v_term.id and a.absence_date=v_date and (p_role='admin' or (p_role='staff' and a.status='approved') or (p_role='teacher' and a.staff_id=v_self));
 if p_role='admin' then
  select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'name',s.full_name) order by s.full_name,s.id),'[]'::jsonb) into v_teachers from tl.staff_memberships m join tl.staff s on s.id=m.staff_id and s.is_active where m.school_id=v_school and m.role='teacher' and m.is_active;
  v_assignments:='[]'::jsonb;
 elsif p_role='staff' then
  v_teachers:='[]'::jsonb; v_assignments:='[]'::jsonb;
 else
  v_teachers:='[]'::jsonb;
  select coalesce(jsonb_agg(jsonb_build_object('id',sa.id,'status',sa.status,'lesson_date',sa.lesson_date,'period_no',sa.period_no,'snapshot',af.occurrence_snapshot,'coverage_type',sa.coverage_type,'acknowledged_at',sa.acknowledged_at,'notifications',coalesce((select jsonb_agg(jsonb_build_object('id',n.id,'title',n.title,'type',n.notification_type,'scheduled_at',n.scheduled_at,'status',n.status) order by n.scheduled_at) from tl.substitution_notifications n where n.assignment_id=sa.id and n.staff_id=v_self and n.status in ('pending','delivered','read') and n.scheduled_at<=now()),'[]'::jsonb)) order by sa.period_no,sa.id),'[]'::jsonb) into v_assignments
  from tl.substitution_assignments sa join tl.absence_affected_sessions af on af.id=sa.affected_session_id join tl.staff_absence_requests ar on ar.id=af.absence_id
  where ar.term_id=v_term.id and sa.lesson_date=v_date and sa.substitute_staff_id=v_self and sa.status in ('approved','completed','cancelled');
 end if;
 select coalesce(jsonb_agg(jsonb_build_object('date',d.absence_date,'count',d.n) order by d.absence_date),'[]'::jsonb) into v_pending_dates from (select a.absence_date,count(*) n from tl.staff_absence_requests a where a.term_id=v_term.id and (p_role='admin' or a.staff_id=v_self) and a.status='pending' group by a.absence_date) d;
 if p_role='teacher' then
  select coalesce(jsonb_agg(jsonb_build_object('date',d.lesson_date,'count',d.n) order by d.lesson_date),'[]'::jsonb) into v_assignment_dates from (
   select sa.lesson_date,count(*) n from tl.substitution_assignments sa join tl.absence_affected_sessions af on af.id=sa.affected_session_id join tl.staff_absence_requests ar on ar.id=af.absence_id
   where ar.term_id=v_term.id and sa.substitute_staff_id=v_self and sa.status in ('approved','cancelled') and sa.lesson_date>=v_today group by sa.lesson_date
  ) d;
  select coalesce(jsonb_agg(jsonb_build_object('id',n.id,'date',sa.lesson_date,'period_no',sa.period_no,'title',n.title,'message',n.message,'type',n.notification_type,'assignment_id',sa.id) order by n.scheduled_at desc),'[]'::jsonb) into v_due_notifications
  from tl.substitution_notifications n join tl.substitution_assignments sa on sa.id=n.assignment_id join tl.absence_affected_sessions af on af.id=sa.affected_session_id join tl.staff_absence_requests ar on ar.id=af.absence_id
  where ar.term_id=v_term.id and n.staff_id=v_self and sa.substitute_staff_id=v_self and n.scheduled_at<=now() and n.status in ('pending','delivered') and (sa.status='approved' or (sa.status='cancelled' and n.notification_type='cancelled'));
 end if;
 return jsonb_build_object('role',p_role,'today',v_today,'date',v_date,'term',jsonb_build_object('start_date',v_term.start_date,'end_date',v_term.end_date,'academic_year',v_term.academic_year,'semester',v_term.semester),'timing_ready',v_timing,'instruction_day',tl.is_instruction_day(v_term.id,v_date),'requests',v_requests,'assignments',v_assignments,'teachers',v_teachers,'pending_dates',v_pending_dates,'assignment_dates',v_assignment_dates,'due_notifications',v_due_notifications);
end;
$function$;
CREATE OR REPLACE FUNCTION public.tl_ops_assign_cover(p_platform_id uuid, p_source_school_id uuid, p_external_user_id uuid, p_role text, p_affected_id uuid, p_substitute_staff_id uuid, p_expected_assignment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_school uuid; v_self uuid; v_a tl.absence_affected_sessions%rowtype; v_old uuid; v_new uuid; v_version uuid;
begin
 select school_id,staff_id into strict v_school,v_self from tl.waiting_scope_v438(p_platform_id,p_source_school_id,p_external_user_id,p_role);
 if p_role not in ('admin','staff') or p_substitute_staff_id is null then raise exception 'OPS_DENIED'; end if;
 perform tl.ops_lock_school(v_school);
 select aa.* into v_a from tl.absence_affected_sessions aa join tl.staff_absence_requests ar on ar.id=aa.absence_id and ar.status='approved' join tl.terms t on t.id=ar.term_id where aa.id=p_affected_id and t.school_id=v_school for update of aa;
 if not found or v_a.status='cancelled' then raise exception 'OPS_REQUEST_DENIED'; end if;
 select ts.version_id into v_version from tl.teaching_sessions ts where ts.id=v_a.session_id;
 perform 1 from tl.timetable_versions v where v.id=v_version for update;
 if p_role='staff' then
  if not exists(select 1 from tl.staff_memberships m join tl.staff st on st.id=m.staff_id and st.is_active join tl.staff_identities si on si.staff_id=m.staff_id and si.platform_id=p_platform_id and si.verified_at is not null where m.school_id=v_school and m.staff_id=p_substitute_staff_id and m.role='teacher' and m.is_active) then raise exception 'OPS_SUBSTITUTE_UNAVAILABLE'; end if;
  if not exists(select 1 from tl.timetable_versions v where v.id=v_version and v.status='published' and not exists(select 1 from tl.timetable_versions newer where newer.term_id=v.term_id and newer.status='published' and newer.version_no>v.version_no)) then raise exception 'OPS_STALE_REQUEST'; end if;
 end if;
 if exists(select 1 from tl.substitution_assignments sa where sa.affected_session_id=v_a.id and sa.status='completed') then raise exception 'OPS_COVER_COMPLETED'; end if;
 select sa.id into v_old from tl.substitution_assignments sa where sa.affected_session_id=v_a.id and sa.status='approved';
 if v_old is distinct from p_expected_assignment_id then raise exception 'OPS_STALE_REQUEST'; end if;
 if v_old is not null then update tl.substitution_assignments set status='cancelled' where id=v_old;end if;
 update tl.absence_affected_sessions set status='pending' where id=v_a.id;
 v_new:=tl.ops_assign_best(v_a.id,p_substitute_staff_id);
 if v_new is null then raise exception 'OPS_SUBSTITUTE_UNAVAILABLE'; end if;
 insert into tl.audit_log(school_id,action,entity_type,entity_id,details) values(v_school,'substitution_reassign','affected_session',v_a.id::text,jsonb_build_object('external_actor',p_external_user_id,'actor_role',p_role,'before_assignment',v_old,'after_assignment',v_new,'substitute',p_substitute_staff_id));
 return jsonb_build_object('assignment_id',v_new,'status','approved');
end;
$function$;
CREATE OR REPLACE FUNCTION tl.supervision_on_approved_absence()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_school uuid;v_d record;
begin
 if new.status<>'approved' or old.status='approved' then return new;end if;
 select school_id into strict v_school from tl.terms where id=new.term_id;
 perform tl.ops_lock_school(v_school);
 for v_d in update tl.daily_supervision_assignments d set status='uncovered',status_reason='يتداخل مع غياب أو استئذان معتمد'
 where d.term_id=new.term_id and d.staff_id=new.staff_id and d.duty_date=new.absence_date and d.status='assigned' and (d.duty_scope='day' or new.start_time is null or (new.start_time<d.end_time and new.end_time>d.start_time)) returning d.id
 loop
  insert into tl.audit_log(school_id,action,entity_type,entity_id,details) values(v_school,'daily_supervision_uncovered','daily_supervision',v_d.id::text,jsonb_build_object('absence_id',new.id,'before','assigned','after','uncovered'));
 end loop;
 return new;
end;
$function$;
CREATE TRIGGER trg_supervision_on_approved_absence AFTER UPDATE OF status ON tl.staff_absence_requests FOR EACH ROW WHEN (((new.status = 'approved'::text) AND (old.status IS DISTINCT FROM new.status))) EXECUTE FUNCTION tl.supervision_on_approved_absence();
CREATE OR REPLACE FUNCTION tl.generate_substitution_notifications()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'tl'
AS $function$
DECLARE
    v_school_id uuid;
    v_start_time time;
    v_lesson_start timestamptz;
    v_settings tl.notification_settings%ROWTYPE;
    v_message text;
BEGIN

    -- إلغاء التنبيهات المعلقة عند إلغاء التكليف

    IF NEW.status = 'cancelled' THEN

        UPDATE tl.substitution_notifications
        SET status = 'cancelled'
        WHERE assignment_id = NEW.id
        AND status = 'pending';

        IF TG_OP = 'UPDATE' AND OLD.status = 'approved' AND EXISTS (
            SELECT 1 FROM tl.absence_affected_sessions af
            JOIN tl.staff_absence_requests ar ON ar.id=af.absence_id
            JOIN tl.terms t ON t.id=ar.term_id
            JOIN tl.notification_settings ns ON ns.school_id=t.school_id AND ns.substitution_alert_enabled
            WHERE af.id=NEW.affected_session_id
        ) THEN
            INSERT INTO tl.substitution_notifications(assignment_id,staff_id,notification_type,title,message,scheduled_at)
            VALUES(NEW.id,OLD.substitute_staff_id,'cancelled','إلغاء تكليف انتظار',format('أُلغي تكليف الانتظار بتاريخ %s، الحصة رقم %s',OLD.lesson_date,OLD.period_no),now());
        END IF;

        RETURN NEW;
    END IF;

    IF NEW.status <> 'approved' THEN
        RETURN NEW;
    END IF;

    -- منع تكرار الإشعارات دون تغيير التكليف

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status = 'approved'
        AND OLD.substitute_staff_id =
            NEW.substitute_staff_id
        AND OLD.lesson_date = NEW.lesson_date
        AND OLD.period_no = NEW.period_no
        THEN
            RETURN NEW;
        END IF;
    END IF;

    -- تحديد المدرسة وتوقيت الحصة

    SELECT tr.school_id, sp.start_time
    INTO v_school_id, v_start_time
    FROM tl.absence_affected_sessions af

    JOIN tl.staff_absence_requests ar
        ON ar.id = af.absence_id

    JOIN tl.terms tr
        ON tr.id = ar.term_id

    JOIN tl.teaching_sessions ts ON ts.id = af.session_id
        AND ts.period_no = NEW.period_no
        AND ts.day_no = NEW.day_no
    JOIN LATERAL tl.bell_periods_for_date(tr.school_id, NEW.lesson_date) sp
        ON sp.period_no = NEW.period_no

    WHERE af.id = NEW.affected_session_id
      AND af.lesson_date = NEW.lesson_date
      AND ar.absence_date = NEW.lesson_date
      AND ar.status = 'approved'
      AND tl.is_instruction_day(tr.id, NEW.lesson_date);

    IF v_school_id IS NULL
    OR v_start_time IS NULL THEN
        RAISE EXCEPTION
            'School or lesson time not configured';
    END IF;

    SELECT *
    INTO v_settings
    FROM tl.notification_settings
    WHERE school_id = v_school_id;

    -- إلغاء التنبيهات القديمة عند تعديل التكليف

    UPDATE tl.substitution_notifications
    SET status = 'cancelled'
    WHERE assignment_id = NEW.id
    AND status = 'pending';

    IF NOT FOUND THEN
        NULL;
    END IF;

    IF v_settings.school_id IS NULL
    OR NOT v_settings.substitution_alert_enabled
    THEN
        RETURN NEW;
    END IF;

    -- التوقيت المحلي للمدرسة

    v_lesson_start :=
        (NEW.lesson_date + v_start_time)
        AT TIME ZONE 'Asia/Riyadh';

    v_message := format(
        'لديك حصة انتظار بتاريخ %s، الحصة رقم %s',
        NEW.lesson_date,
        NEW.period_no
    );

    -- الإشعار الفوري

    INSERT INTO tl.substitution_notifications (
        assignment_id,
        staff_id,
        notification_type,
        title,
        message,
        scheduled_at
    )
    VALUES (
        NEW.id,
        NEW.substitute_staff_id,
        'assignment',
        'تكليف انتظار جديد',
        v_message,
        now()
    )
    ON CONFLICT DO NOTHING;

    -- التذكير المسبق

    IF v_settings.reminder_enabled
    AND v_lesson_start -
        make_interval(
            mins => v_settings.reminder_minutes
        ) > now()
    THEN

        INSERT INTO tl.substitution_notifications (
            assignment_id,
            staff_id,
            notification_type,
            title,
            message,
            scheduled_at
        )
        VALUES (
            NEW.id,
            NEW.substitute_staff_id,
            'reminder',
            'تذكير بحصة الانتظار',
            v_message,
            v_lesson_start -
                make_interval(
                    mins => v_settings.reminder_minutes
                )
        )
        ON CONFLICT DO NOTHING;

    END IF;

    -- جدولة المنبه الصوتي

    IF v_settings.sound_enabled
    AND v_lesson_start -
        make_interval(
            mins => v_settings.sound_minutes
        ) > now()
    THEN

        INSERT INTO tl.substitution_notifications (
            assignment_id,
            staff_id,
            notification_type,
            title,
            message,
            scheduled_at
        )
        VALUES (
            NEW.id,
            NEW.substitute_staff_id,
            'sound_alert',
            'حان موعد الاستعداد للانتظار',
            v_message,
            v_lesson_start -
                make_interval(
                    mins => v_settings.sound_minutes
                )
        )
        ON CONFLICT DO NOTHING;

    END IF;

    RETURN NEW;
END;
$function$;
CREATE TRIGGER trg_substitution_notifications AFTER INSERT OR UPDATE ON tl.substitution_assignments FOR EACH ROW EXECUTE FUNCTION tl.generate_substitution_notifications();
