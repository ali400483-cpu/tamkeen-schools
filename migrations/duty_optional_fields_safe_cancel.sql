-- TAMKEEN: optional inline signature labels and reversible cancellation.
-- Deploy before enabling the corresponding frontend. Existing signatures/files stay untouched.
BEGIN;
ALTER TABLE public.ts_duty_documents
  ADD COLUMN IF NOT EXISTS cancelled_at timestamptz,
  ADD COLUMN IF NOT EXISTS cancelled_by uuid;

CREATE OR REPLACE FUNCTION public.ts_duty_layout_ok(p_layout jsonb)
 RETURNS boolean LANGUAGE plpgsql IMMUTABLE SET search_path TO ''
AS $function$
DECLARE k text; a jsonb; w numeric; h numeric; x numeric; y numeric; rw numeric; rh numeric; pg numeric; separate boolean;
BEGIN
 IF p_layout IS NULL OR jsonb_typeof(p_layout)<>'object' OR octet_length(p_layout::text)>4096 THEN RETURN false; END IF;
 IF jsonb_typeof(p_layout->'page') IS DISTINCT FROM 'number' OR jsonb_typeof(p_layout->'width') IS DISTINCT FROM 'number' OR jsonb_typeof(p_layout->'height') IS DISTINCT FROM 'number' THEN RETURN false; END IF;
 pg:=(p_layout->>'page')::numeric; w:=(p_layout->>'width')::numeric; h:=(p_layout->>'height')::numeric;
 IF pg<1 OR pg>300 OR pg<>trunc(pg) OR w<=0 OR h<=0 OR w>3000 OR h>3000 THEN RETURN false; END IF;
 IF p_layout ? 'separate_page' AND jsonb_typeof(p_layout->'separate_page') IS DISTINCT FROM 'boolean' THEN RETURN false; END IF;
 separate:=COALESCE((p_layout->>'separate_page')::boolean,false);
 FOREACH k IN ARRAY ARRAY['signature','name','date'] LOOP
  IF k<>'signature' AND NOT separate AND NOT (p_layout ? k) THEN CONTINUE; END IF;
  a:=p_layout->k;
  IF jsonb_typeof(a) IS DISTINCT FROM 'array' THEN RETURN false; END IF;
  IF jsonb_array_length(a)<>4 THEN RETURN false; END IF;
  IF EXISTS (SELECT 1 FROM jsonb_array_elements(a) v WHERE jsonb_typeof(v) IS DISTINCT FROM 'number') THEN RETURN false; END IF;
  x:=(a->>0)::numeric; y:=(a->>1)::numeric; rw:=(a->>2)::numeric; rh:=(a->>3)::numeric;
  IF x<0 OR y<0 OR rw<=0 OR rh<=0 OR x+rw>w OR y+rh>h THEN RETURN false; END IF;
 END LOOP;
 RETURN true;
EXCEPTION WHEN others THEN RETURN false;
END $function$;

-- Private, privileged implementation; no direct row writes exposed.
CREATE SCHEMA IF NOT EXISTS ts_duty_private;
REVOKE ALL ON SCHEMA ts_duty_private FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA ts_duty_private TO authenticated;

CREATE OR REPLACE FUNCTION ts_duty_private.cancel_published(p_school_id uuid,p_document_id uuid)
 RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE st text;
BEGIN
 IF auth.uid() IS NULL OR NOT public.ts_duty_can_manage(p_school_id) THEN
   RAISE EXCEPTION 'غير مصرح' USING ERRCODE='42501';
 END IF;
 -- Same document lock used by signature submission: no race with signing.
 SELECT status INTO st FROM public.ts_duty_documents
   WHERE school_id=p_school_id AND id=p_document_id FOR UPDATE;
 IF NOT FOUND OR st<>'published' THEN
   RAISE EXCEPTION 'التكليف غير منشور أو غير موجود';
 END IF;
 IF EXISTS (SELECT 1 FROM public.ts_duty_recipients r
   JOIN public.ts_duty_signatures s ON s.recipient_id=r.id AND s.school_id=r.school_id
   WHERE r.school_id=p_school_id AND r.document_id=p_document_id) THEN
   RAISE EXCEPTION 'توجد توقيعات محفوظة؛ استخدم الأرشفة بدل الإلغاء';
 END IF;
 UPDATE public.ts_duty_documents SET status='cancelled',cancelled_at=now(),
   cancelled_by=auth.uid(),updated_at=now()
 WHERE school_id=p_school_id AND id=p_document_id AND status='published';
 RETURN true;
END $function$;
REVOKE ALL ON FUNCTION ts_duty_private.cancel_published(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION ts_duty_private.cancel_published(uuid,uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.ts_duty_cancel_published(p_school_id uuid,p_document_id uuid)
 RETURNS boolean LANGUAGE sql SECURITY INVOKER SET search_path TO ''
AS $function$
 SELECT ts_duty_private.cancel_published(p_school_id,p_document_id)
$function$;
REVOKE ALL ON FUNCTION public.ts_duty_cancel_published(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ts_duty_cancel_published(uuid,uuid) TO authenticated;

-- Maintain the previous API and privileges while adding cancellation audit fields.
CREATE OR REPLACE FUNCTION public.ts_duty_cancel_draft(p_school_id uuid, p_document_id uuid)
 RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT public.ts_duty_can_manage(p_school_id) THEN
   RAISE EXCEPTION 'غير مصرح' USING ERRCODE='42501';
 END IF;
 UPDATE public.ts_duty_documents SET status='cancelled',cancelled_at=now(),
   cancelled_by=auth.uid(),updated_at=now()
 WHERE school_id=p_school_id AND id=p_document_id AND status='draft';
 IF NOT FOUND THEN RAISE EXCEPTION 'لا يمكن إلغاء وثيقة غير مسودة'; END IF;
 RETURN true;
END $function$;

-- Self-tests use only invented coordinates, no school records.
DO $tests$
BEGIN
 IF NOT public.ts_duty_layout_ok('{"page":1,"width":595,"height":842,"signature":[210,650,165,45]}'::jsonb) THEN RAISE EXCEPTION 'signature only layout failed'; END IF;
 IF NOT public.ts_duty_layout_ok('{"page":1,"width":595,"height":842,"signature":[210,650,165,45],"name":[380,650,170,45],"date":[40,650,150,45]}'::jsonb) THEN RAISE EXCEPTION 'legacy layout failed'; END IF;
 IF public.ts_duty_layout_ok('{"page":1,"width":595,"height":842,"name":[380,650,170,45]}'::jsonb) THEN RAISE EXCEPTION 'missing signature accepted'; END IF;
 IF public.ts_duty_layout_ok('{"page":1,"width":595,"height":842,"signature":[590,650,165,45]}'::jsonb) THEN RAISE EXCEPTION 'out of bounds accepted'; END IF;
 IF public.ts_duty_layout_ok('{"page":1,"width":595,"height":842,"signature":[210,650,165,45],"separate_page":true}'::jsonb) THEN RAISE EXCEPTION 'incomplete separate page accepted'; END IF;
END $tests$;
COMMIT;
