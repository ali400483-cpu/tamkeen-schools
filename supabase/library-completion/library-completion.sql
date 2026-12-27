-- Read-only report. Resource access/storage permissions are deliberately unchanged.
-- The edge gateway verifies the source account and school admin role before invoking this
-- service-role-only function. No resource paths, staff, or student data leave the database.
create or replace function tl.library_completion_v1(
 p_platform_id uuid, p_external_school_id uuid
) returns jsonb
language sql stable security definer set search_path = ''
as $$
with school_scope as (
 select s.id,s.name_ar,s.code
 from tl.school_platforms sp
 join tl.platforms p on p.id=sp.platform_id and p.is_active
 join tl.schools s on s.id=sp.school_id and s.is_active
 where sp.platform_id=p_platform_id
 and sp.external_school_id=p_external_school_id::text and sp.is_active
), latest as (
 select distinct on (t.id) v.id as version_id,t.id as term_id,t.academic_year,t.semester,
 t.school_id,v.version_no
 from tl.terms t join school_scope ss on ss.id=t.school_id
 join tl.timetable_versions v on v.term_id=t.id and v.status='published'
 order by t.id,v.version_no desc,v.id desc
), needs as (
 select t.term_id,t.academic_year,t.semester,t.version_no,d.code as department_code,
 d.name_ar as department_name,g.id as grade_id,g.stage,g.grade_number,g.name_ar as grade_name,
 u.id as subject_id,u.code as subject_code,u.name_ar as subject_name,
 bool_or(x.session_type='lesson') as is_lesson,
 (u.curriculum_id=d.curriculum_id) as curriculum_matches
 from latest t join tl.teaching_sessions x on x.version_id=t.version_id
 join tl.session_classrooms sc on sc.session_id=x.id and sc.version_id=t.version_id
 join tl.classrooms c on c.id=sc.classroom_id
 join tl.departments d on d.id=c.department_id and d.school_id=t.school_id
 join tl.grades g on g.id=c.grade_id
 join tl.subjects u on u.id=x.subject_id
 group by t.term_id,t.academic_year,t.semester,t.version_no,d.code,d.name_ar,
 g.id,g.stage,g.grade_number,g.name_ar,u.id,u.code,u.name_ar,u.curriculum_id,d.curriculum_id
), catalog as (
 select academic_year,semester,grade_id,subject_id,
 count(*) filter(where resource_type='book') as book_catalog,
 count(*) filter(where resource_type='book' and storage_verified) as book_verified,
 count(*) filter(where resource_type='curriculum') as curriculum_catalog,
 count(*) filter(where resource_type='curriculum' and storage_verified) as curriculum_verified,
 count(*) filter(where resource_type='specification') as specification_catalog,
 count(*) filter(where resource_type='specification' and storage_verified) as specification_verified
 from tl.library_catalog where grade_id is not null and subject_id is not null
 group by academic_year,semester,grade_id,subject_id
), report as (
 select n.academic_year,n.semester,n.version_no,n.department_code,n.department_name,
 n.stage,n.grade_number,n.grade_name,n.subject_code,n.subject_name,
 n.is_lesson,n.curriculum_matches,
 coalesce(c.book_catalog,0) as book_catalog,coalesce(c.book_verified,0) as book_verified,
 coalesce(c.curriculum_catalog,0) as curriculum_catalog,coalesce(c.curriculum_verified,0) as curriculum_verified,
 coalesce(c.specification_catalog,0) as specification_catalog,coalesce(c.specification_verified,0) as specification_verified
 from needs n left join catalog c on n.curriculum_matches and c.grade_id=n.grade_id and c.subject_id=n.subject_id
 and c.academic_year=n.academic_year and c.semester=n.semester
)
select case when (select count(*) from school_scope)<>1 then jsonb_build_object('error','SCHOOL_DENIED')
 else jsonb_build_object(
   'school_code',(select code from school_scope),'school_name',(select name_ar from school_scope),
   'generated_at',now(),'availability_verified',false,
   'rows',coalesce((select jsonb_agg(to_jsonb(r) order by academic_year desc,semester desc,department_name,stage,grade_number,subject_name) from report r),'[]'::jsonb)
 ) end;
$$;
revoke all on function tl.library_completion_v1(uuid,uuid) from public,anon,authenticated;
grant execute on function tl.library_completion_v1(uuid,uuid) to service_role;

create or replace function public.tl_library_completion_v1(p_platform_id uuid,p_external_school_id uuid)
returns jsonb
language sql stable security invoker set search_path=''
as $$ select tl.library_completion_v1(p_platform_id,p_external_school_id); $$;
revoke all on function public.tl_library_completion_v1(uuid,uuid) from public,anon,authenticated;
grant execute on function public.tl_library_completion_v1(uuid,uuid) to service_role;
