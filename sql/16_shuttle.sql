-- =====================================================================
-- 16단계: 셔틀 시간표 (판별로 기록 남김) + 학부모 앱에 우리 아이 셔틀
-- 새 표 2개만 만들고, 학부모 앱 함수에 'shuttle'을 더합니다.
-- 보기: 같은 학원 선생님 모두 / 고치기: 원장·행정만 (can_see_money)
-- 여러 번 실행해도 같은 결과가 나오도록 만들었습니다.
-- =====================================================================
begin;

-- 1. 시간표 판 (예: 26년 12월, 시작일 12/1) - 시작일이 지난 판 중 가장 최근 것이 '지금 시간표'
create table if not exists public.shuttle_plans (
  id          uuid primary key default gen_random_uuid(),
  academy_id  uuid not null references public.academies(id) on delete cascade,
  name        text not null,
  starts_on   date not null,
  created_at  timestamptz not null default now()
);
create index if not exists shuttle_plans_academy_idx on public.shuttle_plans (academy_id, starts_on);

-- 2. 학생별 셔틀 (요일 · 등원/하원 · 호차 · 시간 · 장소)
--    등원: slot = 수업 시간, ride_time = 태우는 시간 / 하원: slot = 출발 시간
create table if not exists public.shuttle_rides (
  id          uuid primary key default gen_random_uuid(),
  academy_id  uuid not null references public.academies(id) on delete cascade,
  plan_id     uuid not null references public.shuttle_plans(id) on delete cascade,
  student_id  uuid not null references public.students(id) on delete cascade,
  weekday     smallint not null check (weekday between 0 and 6),   -- 0 일 ~ 6 토
  dir         text not null check (dir in ('in', 'out')),          -- in 등원 / out 하원
  car         smallint not null default 1,                         -- 1호차, 2호차 …
  slot        time,
  ride_time   time,
  place       text,
  note        text,
  sort        integer not null default 0,
  created_at  timestamptz not null default now()
);
create index if not exists shuttle_rides_plan_idx on public.shuttle_rides (plan_id, weekday);
create index if not exists shuttle_rides_student_idx on public.shuttle_rides (student_id);

-- 3. 접근 규칙
alter table public.shuttle_plans enable row level security;
alter table public.shuttle_rides enable row level security;

drop policy if exists shuttle_plans_select on public.shuttle_plans;
create policy shuttle_plans_select on public.shuttle_plans
  for select to authenticated using (academy_id = my_academy_id());
drop policy if exists shuttle_plans_manage on public.shuttle_plans;
create policy shuttle_plans_manage on public.shuttle_plans
  for all to authenticated
  using (academy_id = my_academy_id() and can_see_money())
  with check (academy_id = my_academy_id() and can_see_money());

drop policy if exists shuttle_rides_select on public.shuttle_rides;
create policy shuttle_rides_select on public.shuttle_rides
  for select to authenticated using (academy_id = my_academy_id());
drop policy if exists shuttle_rides_manage on public.shuttle_rides;
create policy shuttle_rides_manage on public.shuttle_rides
  for all to authenticated
  using (academy_id = my_academy_id() and can_see_money())
  with check (academy_id = my_academy_id() and can_see_money());

grant select, insert, update, delete on public.shuttle_plans, public.shuttle_rides to authenticated;

-- 4. 학부모 앱: 지금 시간표의 우리 아이 셔틀 ('shuttle' 추가, 나머지는 13단계와 같음)
create or replace function public.parent_overview(p_token text, p_month date)
returns jsonb
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v      public.parent_sessions;
  v_from date := date_trunc('month', coalesce(p_month, (now() at time zone 'Asia/Seoul')::date))::date;
  v_to   date;
  v_ids  uuid[];
begin
  v := public._parent_session(p_token);
  v_to := (v_from + interval '1 month - 1 day')::date;

  select coalesce(array_agg(s.id), '{}') into v_ids
  from public.students s
  where s.academy_id = v.academy_id and s.status = 'active'
    and regexp_replace(coalesce(s.parent_phone, ''), '\D', '', 'g') = v.phone_digits;

  return jsonb_build_object(
    'academy', (select a.name from public.academies a where a.id = v.academy_id),
    'students', coalesce((
      select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'class', c.name) order by s.name)
      from public.students s left join public.classes c on c.id = s.class_id
      where s.id = any (v_ids)), '[]'::jsonb),
    'attendance', coalesce((
      select jsonb_agg(jsonb_build_object('student_id', a.student_id, 'date', a.att_date, 'status', a.status,
               'in', a.check_in_at, 'out', a.check_out_at, 'class', c.name, 'reason', a.absence_reason)
             order by a.att_date desc)
      from public.attendance a left join public.classes c on c.id = a.class_id
      where a.student_id = any (v_ids) and a.att_date between v_from and v_to), '[]'::jsonb),
    'makeups', coalesce((
      select jsonb_agg(jsonb_build_object('student_id', m.student_id, 'missed_on', m.missed_on,
               'scheduled_at', m.scheduled_at, 'done', m.done, 'class', c.name)
             order by m.done, m.missed_on desc)
      from public.makeup_lessons m left join public.classes c on c.id = m.class_id
      where m.student_id = any (v_ids) and (m.done = false or m.missed_on >= (now() - interval '60 days')::date)), '[]'::jsonb),
    'tests', coalesce((
      select jsonb_agg(x.j order by x.f desc) from (
        select jsonb_build_object('student_id', t.student_id, 'title', te.title, 'score', t.score,
                 'total', t.total, 'at', t.finished_at) as j, t.finished_at as f
        from public.attempts t join public.tests te on te.id = t.test_id
        where t.student_id = any (v_ids) and t.finished_at is not null
        order by t.finished_at desc limit 60) x), '[]'::jsonb),
    'perf', coalesce((
      select jsonb_agg(jsonb_build_object('student_id', sc.student_id, 'class', c.name, 'item', i.name, 'kind', i.kind,
               'pass', i.pass_score, 'of', i.pass_of, 'retest', i.retest, 'session', s.label, 'held_on', s.held_on,
               'value', r.value, 'retest_on', r.retest_on, 'reretest_on', r.reretest_on,
               'retest_result', r.retest_result, 'reretest_result', r.reretest_result)
             order by c.name, i.sort, i.created_at, s.sort)
      from public.student_classes sc
      join public.perf_items i on i.class_id = sc.class_id and i.month = v_from
      join public.classes c on c.id = i.class_id
      join public.perf_sessions s on s.item_id = i.id
      left join public.perf_records r on r.session_id = s.id and r.student_id = sc.student_id
      where sc.student_id = any (v_ids)), '[]'::jsonb),
    'shuttle', coalesce((
      select jsonb_agg(jsonb_build_object('student_id', r.student_id, 'weekday', r.weekday, 'dir', r.dir, 'car', r.car,
               'slot', to_char(r.slot, 'HH24:MI'), 'time', to_char(r.ride_time, 'HH24:MI'), 'place', r.place, 'note', r.note)
             order by r.weekday, r.dir, coalesce(r.ride_time, r.slot))
      from public.shuttle_rides r
      where r.student_id = any (v_ids)
        and r.plan_id = (select p.id from public.shuttle_plans p
                         where p.academy_id = v.academy_id and p.starts_on <= (now() at time zone 'Asia/Seoul')::date
                         order by p.starts_on desc, p.created_at desc limit 1)), '[]'::jsonb),
    'notices', coalesce((
      select jsonb_agg(jsonb_build_object('id', n.id, 'title', n.title, 'body', n.body, 'at', n.created_at)
             order by n.created_at desc)
      from (select * from public.notices where academy_id = v.academy_id order by created_at desc limit 30) n), '[]'::jsonb)
  );
end $$;

revoke all on function public.parent_overview(text, date) from public;
grant execute on function public.parent_overview(text, date) to anon, authenticated;

commit;
