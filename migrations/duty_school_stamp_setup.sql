-- Private versioned image setup for authorized school administrators.
-- Does not stamp, sign, or publish any document; no image is exposed to recipients.
BEGIN;
CREATE SCHEMA IF NOT EXISTS ts_duty_private;
REVOKE ALL ON SCHEMA ts_duty_private FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA ts_duty_private TO authenticated;

CREATE TABLE IF NOT EXISTS ts_duty_private.school_stamp_versions (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id uuid NOT NULL REFERENCES public.ts_schools(id),
 png_bytes bytea NOT NULL CHECK(octet_length(png_bytes) BETWEEN 45 AND 562500),
 sha256_hex text NOT NULL CHECK(sha256_hex ~ '^[0-9a-f]{64}$'),
 width integer NOT NULL CHECK(width BETWEEN 1 AND 1200),
 height integer NOT NULL CHECK(height BETWEEN 1 AND 1200),
 created_at timestamptz NOT NULL DEFAULT now(),
 created_by uuid NOT NULL,
 UNIQUE(school_id,id)
);
CREATE TABLE IF NOT EXISTS ts_duty_private.school_stamp_current (
 school_id uuid PRIMARY KEY REFERENCES public.ts_schools(id),
 stamp_id uuid,
 updated_at timestamptz NOT NULL DEFAULT now(),
 updated_by uuid NOT NULL,
 FOREIGN KEY(school_id,stamp_id) REFERENCES ts_duty_private.school_stamp_versions(school_id,id)
);
ALTER TABLE ts_duty_private.school_stamp_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE ts_duty_private.school_stamp_current ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE ts_duty_private.school_stamp_versions,ts_duty_private.school_stamp_current FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION ts_duty_private.save_stamp(p_school_id uuid,p_data text,p_authorized boolean)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE png bytea; n integer; w bigint; h bigint; v_id uuid; v_hash text; changed_at timestamptz;
BEGIN
 IF auth.uid() IS NULL OR NOT public.ts_duty_can_manage(p_school_id) OR p_authorized IS DISTINCT FROM true THEN RAISE EXCEPTION 'غير مصرح بإدارة الختم' USING ERRCODE='42501'; END IF;
 IF p_data IS NULL OR length(p_data)>750000 OR p_data !~ '^data:image/png;base64,[A-Za-z0-9+/]+={0,2}$' THEN RAISE EXCEPTION 'صورة الختم غير صالحة'; END IF;
 png:=decode(split_part(p_data,',',2),'base64');n:=octet_length(png);
 IF n<45 OR n>562500 OR substring(png from 1 for 8)<>decode('89504e470d0a1a0a','hex') OR substring(png from 9 for 8)<>decode('0000000d49484452','hex') OR substring(png from n-11 for 8)<>decode('0000000049454e44','hex') THEN RAISE EXCEPTION 'ملف PNG غير صالح'; END IF;
 w:=get_byte(png,16)::bigint*16777216+get_byte(png,17)::bigint*65536+get_byte(png,18)::bigint*256+get_byte(png,19);
 h:=get_byte(png,20)::bigint*16777216+get_byte(png,21)::bigint*65536+get_byte(png,22)::bigint*256+get_byte(png,23);
 IF w<1 OR w>1200 OR h<1 OR h>1200 THEN RAISE EXCEPTION 'أبعاد الختم غير صالحة'; END IF;
 v_hash:=encode(sha256(png),'hex');
 INSERT INTO ts_duty_private.school_stamp_versions(school_id,png_bytes,sha256_hex,width,height,created_by) VALUES(p_school_id,png,v_hash,w::integer,h::integer,auth.uid()) RETURNING id INTO v_id;
 INSERT INTO ts_duty_private.school_stamp_current(school_id,stamp_id,updated_by) VALUES(p_school_id,v_id,auth.uid())
 ON CONFLICT(school_id) DO UPDATE SET stamp_id=EXCLUDED.stamp_id,updated_at=now(),updated_by=EXCLUDED.updated_by RETURNING updated_at INTO changed_at;
 RETURN jsonb_build_object('active',true,'id',v_id,'updated_at',changed_at);
END $function$;

CREATE OR REPLACE FUNCTION ts_duty_private.stamp_status(p_school_id uuid)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE result jsonb;
BEGIN
 IF auth.uid() IS NULL OR NOT public.ts_duty_can_manage(p_school_id) THEN RAISE EXCEPTION 'غير مصرح بإدارة الختم' USING ERRCODE='42501'; END IF;
 SELECT jsonb_build_object('active',c.stamp_id IS NOT NULL,'id',c.stamp_id,'updated_at',c.updated_at) INTO result
 FROM ts_duty_private.school_stamp_current c WHERE c.school_id=p_school_id;
 RETURN COALESCE(result,jsonb_build_object('active',false));
END $function$;

CREATE OR REPLACE FUNCTION ts_duty_private.disable_stamp(p_school_id uuid)
 RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT public.ts_duty_can_manage(p_school_id) THEN RAISE EXCEPTION 'غير مصرح بإدارة الختم' USING ERRCODE='42501'; END IF;
 UPDATE ts_duty_private.school_stamp_current SET stamp_id=NULL,updated_at=now(),updated_by=auth.uid() WHERE school_id=p_school_id;
 RETURN true;
END $function$;
REVOKE ALL ON FUNCTION ts_duty_private.save_stamp(uuid,text,boolean),ts_duty_private.stamp_status(uuid),ts_duty_private.disable_stamp(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION ts_duty_private.save_stamp(uuid,text,boolean),ts_duty_private.stamp_status(uuid),ts_duty_private.disable_stamp(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.ts_duty_stamp_save(p_school_id uuid,p_data text,p_authorized boolean)
 RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path TO ''
AS $function$ SELECT ts_duty_private.save_stamp(p_school_id,p_data,p_authorized) $function$;
CREATE OR REPLACE FUNCTION public.ts_duty_stamp_status(p_school_id uuid)
 RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path TO ''
AS $function$ SELECT ts_duty_private.stamp_status(p_school_id) $function$;
CREATE OR REPLACE FUNCTION public.ts_duty_stamp_disable(p_school_id uuid)
 RETURNS boolean LANGUAGE sql SECURITY INVOKER SET search_path TO ''
AS $function$ SELECT ts_duty_private.disable_stamp(p_school_id) $function$;
REVOKE ALL ON FUNCTION public.ts_duty_stamp_save(uuid,text,boolean),public.ts_duty_stamp_status(uuid),public.ts_duty_stamp_disable(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ts_duty_stamp_save(uuid,text,boolean),public.ts_duty_stamp_status(uuid),public.ts_duty_stamp_disable(uuid) TO authenticated;
COMMIT;
