-- =====================================================================
-- 7단계: 행정 선생님 역할 + 원비·매출 + 학생 상세 정보
-- 기존 표와 데이터는 지우거나 바꾸지 않고, 칸과 표를 "추가"만 합니다.
-- (teachers.role은 단어테스트 앱과 같이 owner/teacher 그대로 두고,
--  행정 선생님은 새 칸 is_office로 구분합니다)
-- 여러 번 실행해도 같은 결과가 나오도록 만들었습니다.
-- =====================================================================

begin;

-- 1. 행정 선생님 표시 칸
alter table public.teachers
  add column if not exists is_office boolean not null default false;

-- 2. 돈(원비·수강료·매출)을 볼 수 있는 사람: 원장 또는 행정 선생님
create or replace function public.can_see_money()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.teachers t
    where t.id = auth.uid() and t.status = 'approved'
      and (t.role = 'owner' or t.is_office)
  );
$$;
revoke all on function public.can_see_money() from public, anon;
grant execute on function public.can_see_money() to authenticated;

-- 3. 학생 정보 칸 추가 (모든 선생님이 봄): 학생 연락처, 셔틀 이용 내역
alter table public.students
  add column if not exists student_phone text,
  add column if not exists shuttle_note  text;

-- 4. 학생별 월 원비와 특이사항 (원장·행정만 보고 수정)
create table if not exists public.student_fees (
  student_id  uuid primary key references public.students(id) on delete cascade,
  academy_id  uuid not null references public.academies(id) on delete cascade,
  tuition     integer not null default 0,   -- 수강비
  shuttle     integer not null default 0,   -- 셔틀비
  other       integer not null default 0,   -- 교재비·기타
  note        text,                         -- 특이사항 (할인 등)
  updated_at  timestamptz not null default now()
);
create index if not exists student_fees_academy_idx on public.student_fees (academy_id);

alter table public.student_fees enable row level security;
drop policy if exists student_fees_money on public.student_fees;
create policy student_fees_money on public.student_fees
  for all to authenticated
  using (academy_id = my_academy_id() and can_see_money())
  with check (academy_id = my_academy_id() and can_see_money());

grant select, insert, update, delete on public.student_fees to authenticated;

-- 5. 수강료 기록에 그 달 금액 칸 추가 (비어 있으면 학생의 월 원비를 씀)
alter table public.tuition_payments
  add column if not exists tuition integer,
  add column if not exists shuttle integer,
  add column if not exists other   integer;

-- 수강료 기록은 원장·행정만 보고 수정
drop policy if exists tuition_payments_all on public.tuition_payments;
create policy tuition_payments_all on public.tuition_payments
  for all to authenticated
  using (academy_id = my_academy_id() and can_see_money())
  with check (academy_id = my_academy_id() and can_see_money());

-- 6. 역할 바꾸기: 원장 / 행정 / 교사
create or replace function public.set_teacher_role(p_teacher_id uuid, p_role text)
returns void
language plpgsql security definer
set search_path = public
as $$
declare
  v_academy uuid;
begin
  if p_role not in ('owner', 'office', 'teacher') then
    raise exception 'invalid role';
  end if;
  if not is_owner() then
    raise exception '원장만 역할을 바꿀 수 있어요';
  end if;

  select t.academy_id into v_academy from public.teachers t where t.id = p_teacher_id;
  if v_academy is null or v_academy <> my_academy_id() then
    raise exception '같은 학원 선생님만 바꿀 수 있어요';
  end if;

  if p_role <> 'owner' and not exists (
    select 1 from public.teachers t
    where t.academy_id = v_academy and t.role = 'owner' and t.status = 'approved' and t.id <> p_teacher_id
  ) then
    raise exception '원장이 최소 한 명은 있어야 해요';
  end if;

  update public.teachers
     set role = case when p_role = 'owner' then 'owner' else 'teacher' end,
         is_office = (p_role = 'office'),
         status = 'approved'
   where id = p_teacher_id;
end $$;

revoke all on function public.set_teacher_role(uuid, text) from public, anon;
grant execute on function public.set_teacher_role(uuid, text) to authenticated;

commit;
