begin;
-- =====================================================================
-- 28단계: 셔틀 차량 (학원마다 쓰는 차, 기사님·동승 선생님 이름과 전화번호)
--  1. shuttle_cars 표 (보기: 같은 학원 모두 / 고치기: 원장·행정)
--  2. 학부모 앱용 parent_shuttle_cars(p_token): 우리 학원 차 목록
--  3. 도봉(학원 코드 TUH653) 2호차·3호차 첫 입력 (엑셀 '12월세션차량 정리'에 적힌 그대로)
-- 기존 표는 바꾸지 않고 새 표·함수만 추가합니다. 여러 번 실행해도 괜찮아요.
-- =====================================================================

-- 1. 차량 표
create table if not exists public.shuttle_cars (
  id            uuid primary key default gen_random_uuid(),
  academy_id    uuid not null references public.academies(id) on delete cascade,
  car           smallint not null,               -- 2 → '2호차'
  driver        text,                            -- 기사님 이름
  driver_phone  text,
  teacher       text,                            -- 동승 선생님 이름
  teacher_phone text,
  created_at    timestamptz not null default now(),
  unique (academy_id, car)
);

alter table public.shuttle_cars enable row level security;
drop policy if exists shuttle_cars_select on public.shuttle_cars;
create policy shuttle_cars_select on public.shuttle_cars
  for select to authenticated using (academy_id = my_academy_id());
drop policy if exists shuttle_cars_manage on public.shuttle_cars;
create policy shuttle_cars_manage on public.shuttle_cars
  for all to authenticated
  using (academy_id = my_academy_id() and can_see_money())
  with check (academy_id = my_academy_id() and can_see_money());
grant select, insert, update, delete on public.shuttle_cars to authenticated;

-- 2. 학부모 앱: 우리 학원 차 목록 (화면에서는 우리 아이가 타는 차만 보여 줌)
create or replace function public.parent_shuttle_cars(p_token text)
returns jsonb
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v public.parent_sessions;
begin
  v := public._parent_session(p_token);
  return coalesce((
    select jsonb_agg(jsonb_build_object('car', c.car, 'driver', c.driver, 'driver_phone', c.driver_phone,
             'teacher', c.teacher, 'teacher_phone', c.teacher_phone) order by c.car)
    from public.shuttle_cars c where c.academy_id = v.academy_id), '[]'::jsonb);
end $$;
grant execute on function public.parent_shuttle_cars(text) to anon, authenticated;

-- 3. 도봉 2호차·3호차 (이미 있으면 그대로 둠)
insert into public.shuttle_cars (academy_id, car, driver, driver_phone, teacher, teacher_phone)
select a.id, x.car, x.driver, x.dp, x.teacher, x.tp
from public.academies a
cross join (values
  (2, '이현준', '010-5932-5008', '유은정', '010-5445-6606'),
  (3, '서옥순', '010-5412-3614', '박송하', '010-4929-4342')
) as x(car, driver, dp, teacher, tp)
where a.code = 'TUH653'
on conflict (academy_id, car) do nothing;

commit;
