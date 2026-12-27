-- Reusable school-scoped geometry templates (no uploaded PDFs or seal image stored).
-- Requires duty_optional_fields_safe_cancel.sql first.
BEGIN;
CREATE SCHEMA IF NOT EXISTS ts_duty_private;
REVOKE ALL ON SCHEMA ts_duty_private FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA ts_duty_private TO authenticated;

CREATE OR REPLACE FUNCTION ts_duty_private.valid_template_layout(p_layout jsonb)
RETURNS boolean LANGUAGE plpgsql IMMUTABLE SET search_path TO ''
AS $function$
DECLARE n numeric; rot numeric; k text; a jsonb; b jsonb; keys text[]:=ARRAY['signature','name','date','stamp']; i integer; j integer;
BEGIN
 IF NOT public.ts_duty_layout_ok(p_layout) OR p_layout ? 'separate_page' THEN RETURN false; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_object_keys(p_layout) x WHERE x NOT IN ('page','page_count','width','height','rotation','signature','name','date','stamp')) THEN RETURN false; END IF;
 IF jsonb_typeof(p_layout->'page_count') IS DISTINCT FROM 'number' OR jsonb_typeof(p_layout->'rotation') IS DISTINCT FROM 'number' THEN RETURN false; END IF;
 n:=(p_layout->>'page_count')::numeric; rot:=(p_layout->>'rotation')::numeric;
 IF n<>trunc(n) OR n<1 OR n>100 OR (p_layout->>'page')::numeric>n OR rot NOT IN (0,90,180,270) THEN RETURN false; END IF;
 IF p_layout ? 'stamp' THEN
   a:=p_layout->'stamp';
   IF jsonb_typeof(a) IS DISTINCT FROM 'array' OR jsonb_array_length(a)<>4 THEN RETURN false; END IF;
   IF EXISTS(SELECT 1 FROM jsonb_array_elements(a) v WHERE jsonb_typeof(v) IS DISTINCT FROM 'number') THEN RETURN false; END IF;
   IF (a->>0)::numeric<0 OR (a->>1)::numeric<0 OR (a->>2)::numeric<=0 OR (a->>3)::numeric<=0 OR
     (a->>0)::numeric+(a->>2)::numeric>(p_layout->>'width')::numeric OR (a->>1)::numeric+(a->>3)::numeric>(p_layout->>'height')::numeric THEN RETURN false; END IF;
 END IF;
 FOR i IN 1..3 LOOP
   a:=p_layout->keys[i]; IF a IS NULL THEN CONTINUE; END IF;
   FOR j IN (i+1)..4 LOOP
     b:=p_layout->keys[j]; IF b IS NULL THEN CONTINUE; END IF;
     IF (a->>0)::numeric<(b->>0)::numeric+(b->>2)::numeric AND (b->>0)::numeric<(a->>0)::numeric+(a->>2)::numeric
     AND (a->>1)::numeric<(b->>1)::numeric+(b->>3)::numeric AND (b->>1)::numeric<(a->>1)::numeric+(a->>3)::numeric THEN RETURN false; END IF;
   END LOOP;
 END LOOP;
 RETURN true;
EXCEPTION WHEN others THEN RETURN false;
END $function$;
REVOKE ALL ON FUNCTION ts_duty_private.valid_template_layout(jsonb) FROM PUBLIC, anon, authenticated;

CREATE TABLE IF NOT EXISTS ts_duty_private.batch_templates(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id uuid NOT NULL REFERENCES public.ts_schools(id),
 label text NOT NULL CHECK(length(btrim(label)) BETWEEN 1 AND 100),
 layout jsonb NOT NULL CHECK(ts_duty_private.valid_template_layout(layout)),
 created_at timestamptz NOT NULL DEFAULT now(),
 created_by uuid NOT NULL
);
ALTER TABLE ts_duty_private.batch_templates ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE ts_duty_private.batch_templates FROM PUBLIC, anon, authenticated;
CREATE INDEX IF NOT EXISTS duty_batch_templates_by_school ON ts_duty_private.batch_templates(school_id,label,created_at DESC);

CREATE OR REPLACE FUNCTION ts_duty_private.save_template(p_school_id uuid,p_label text,p_layout jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE v_id uuid;
BEGIN
 IF auth.uid() IS NULL OR NOT public.ts_duty_can_manage(p_school_id) THEN RAISE EXCEPTION 'غير مصرح' USING ERRCODE='42501'; END IF;
 IF p_label IS NULL OR length(btrim(p_label)) NOT BETWEEN 1 AND 100 OR NOT ts_duty_private.valid_template_layout(p_layout) THEN RAISE EXCEPTION 'القالب أو مواضع التوقيع غير صالحة'; END IF;
 INSERT INTO ts_duty_private.batch_templates(school_id,label,layout,created_by)
 VALUES(p_school_id,btrim(p_label),p_layout,auth.uid()) RETURNING id INTO v_id;
 RETURN jsonb_build_object('id',v_id);
END $function$;
CREATE OR REPLACE FUNCTION ts_duty_private.list_templates(p_school_id uuid)
 RETURNS TABLE(id uuid,label text,layout jsonb,created_at timestamptz)
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT public.ts_duty_can_manage(p_school_id) THEN RAISE EXCEPTION 'غير مصرح' USING ERRCODE='42501'; END IF;
 RETURN QUERY SELECT t.id,t.label,t.layout,t.created_at FROM (
    SELECT DISTINCT ON (v.label) v.id,v.label,v.layout,v.created_at
    FROM ts_duty_private.batch_templates v WHERE v.school_id=p_school_id
    ORDER BY v.label,v.created_at DESC,v.id DESC
 ) t ORDER BY t.created_at DESC LIMIT 200;
END $function$;
REVOKE ALL ON FUNCTION ts_duty_private.save_template(uuid,text,jsonb),ts_duty_private.list_templates(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION ts_duty_private.save_template(uuid,text,jsonb),ts_duty_private.list_templates(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.ts_duty_template_save(p_school_id uuid,p_label text,p_layout jsonb)
 RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path TO ''
AS $function$ SELECT ts_duty_private.save_template(p_school_id,p_label,p_layout) $function$;
CREATE OR REPLACE FUNCTION public.ts_duty_template_list(p_school_id uuid)
 RETURNS TABLE(id uuid,label text,layout jsonb,created_at timestamptz)
 LANGUAGE sql STABLE SECURITY INVOKER SET search_path TO ''
AS $function$ SELECT id,label,layout,created_at FROM ts_duty_private.list_templates(p_school_id) $function$;
REVOKE ALL ON FUNCTION public.ts_duty_template_save(uuid,text,jsonb),public.ts_duty_template_list(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ts_duty_template_save(uuid,text,jsonb),public.ts_duty_template_list(uuid) TO authenticated;

DO $tests$
BEGIN
 IF NOT ts_duty_private.valid_template_layout('{"page":1,"page_count":1,"width":595,"height":842,"rotation":0,"signature":[380,650,100,30],"stamp":[50,650,90,40]}'::jsonb) THEN RAISE EXCEPTION 'valid template rejected'; END IF;
 IF ts_duty_private.valid_template_layout('{"page":1,"page_count":1,"width":595,"height":842,"rotation":0,"signature":[380,650,100,30],"stamp":[390,655,90,40]}'::jsonb) THEN RAISE EXCEPTION 'overlapping positions accepted'; END IF;
 IF ts_duty_private.valid_template_layout('{"page":1,"page_count":1,"width":595,"height":842,"rotation":1,"signature":[380,650,100,30]}'::jsonb) THEN RAISE EXCEPTION 'invalid rotation accepted'; END IF;
END $tests$;
COMMIT;
