-- Read-only roster for the batch preview. No document sends or changes.
BEGIN;
CREATE SCHEMA IF NOT EXISTS ts_duty_private;
REVOKE ALL ON SCHEMA ts_duty_private FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA ts_duty_private TO authenticated;
CREATE OR REPLACE FUNCTION ts_duty_private.batch_roster(p_school_id uuid)
RETURNS TABLE(member_id uuid, full_name text, employee_number text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT public.ts_duty_can_manage(p_school_id) THEN
   RAISE EXCEPTION 'غير مصرح بإدارة التكليفات لهذه المدرسة' USING ERRCODE='42501';
 END IF;
 RETURN QUERY SELECT m.id,m.full_name::text,NULLIF(btrim(m.employee_number::text),'')
 FROM public.ts_school_members m
 WHERE m.school_id=p_school_id AND m.is_active AND m.user_id IS NOT NULL
 AND m.role IN ('teacher','admin','supervisor')
 ORDER BY m.full_name,m.id;
END $function$;
REVOKE ALL ON FUNCTION ts_duty_private.batch_roster(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION ts_duty_private.batch_roster(uuid) TO authenticated;
CREATE OR REPLACE FUNCTION public.ts_duty_batch_roster(p_school_id uuid)
RETURNS TABLE(member_id uuid,full_name text,employee_number text)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path TO ''
AS $function$
 SELECT member_id,full_name,employee_number FROM ts_duty_private.batch_roster(p_school_id)
$function$;
REVOKE ALL ON FUNCTION public.ts_duty_batch_roster(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ts_duty_batch_roster(uuid) TO authenticated;
COMMIT;
