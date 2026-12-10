begin;

-- 원장이 같은 학원 선생님의 역할을 바꿈 (원장 <-> 선생님)
-- 학원에 원장이 한 명도 남지 않게는 바꿀 수 없음
create or replace function public.set_teacher_role(p_teacher_id uuid, p_role text)
returns void
language plpgsql security definer
set search_path = public
as $$
declare
  v_academy uuid;
begin
  if p_role not in ('owner', 'teacher') then
    raise exception 'invalid role';
  end if;
  if not is_owner() then
    raise exception '원장만 역할을 바꿀 수 있어요';
  end if;

  select t.academy_id into v_academy from public.teachers t where t.id = p_teacher_id;
  if v_academy is null or v_academy <> my_academy_id() then
    raise exception '같은 학원 선생님만 바꿀 수 있어요';
  end if;

  if p_role = 'teacher' and not exists (
    select 1 from public.teachers t
    where t.academy_id = v_academy and t.role = 'owner' and t.status = 'approved' and t.id <> p_teacher_id
  ) then
    raise exception '원장이 최소 한 명은 있어야 해요';
  end if;

  update public.teachers set role = p_role, status = 'approved' where id = p_teacher_id;
end $$;

revoke all on function public.set_teacher_role(uuid, text) from public, anon;
grant execute on function public.set_teacher_role(uuid, text) to authenticated;

commit;
