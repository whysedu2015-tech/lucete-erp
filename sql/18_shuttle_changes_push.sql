-- =====================================================================
-- 18단계: 셔틀 하루만 바꾸기 + 학부모 알림(푸시) 보내기
--  · shuttle_changes : 그날 하루만 바뀌는 셔틀 (시간·장소·호차, 또는 '안 타요')
--  · parent_messages : 학부모에게 보낼 알림 한 건 (Database Webhook → send-push 가 푸시로 보냄)
--  · 학부모 앱 함수에 'shuttle_changes'(오늘부터 2주) 추가
-- 고치기는 원장·행정만 (can_see_money). 여러 번 실행해도 같은 결과가 나옵니다.
-- =====================================================================
begin;

-- 1. 하루만 바뀌는 셔틀
create table if not exists public.shuttle_changes (
  id          uuid primary key default gen_random_uuid(),
  academy_id  uuid not null references public.academies(id) on delete cascade,
  student_id  uuid not null references public.students(id) on delete cascade,
  on_date     date not null,
  dir         text not null check (dir in ('in', 'out')),
  car         smallint,
  slot        time,
  ride_time   time,
  place       text,
  cancel      boolean not null default false,   -- 이 날은 안 타요
  note        text,
  created_by  uuid default auth.uid(),
  created_at  timestamptz not null default now(),
  unique (student_id, on_date, dir)
);
create index if not exists shuttle_changes_date_idx on public.shuttle_changes (academy_id, on_date);

-- 2. 학부모 알림 한 건 (넣으면 Webhook이 send-push로 푸시를 보냄)
create table if not exists public.parent_messages (
  id          uuid primary key default gen_random_uuid(),
  academy_id  uuid not null references public.academies(id) on delete cascade,
  student_id  uuid not null references public.students(id) on delete cascade,
  kind        text not null default 'shuttle',
  body        text not null,
  created_by  uuid default auth.uid(),
  created_at  timestamptz not null default now()
);
create index if not exists parent_messages_student_idx on public.parent_messages (student_id, created_at desc);

-- 3. 접근 규칙
alter table public.shuttle_changes enable row level security;
alter table public.parent_messages enable row level security;

drop policy if exists shuttle_changes_select on public.shuttle_changes;
create policy shuttle_changes_select on public.shuttle_changes
  for select to authenticated using (academy_id = my_academy_id());
drop policy if exists shuttle_changes_manage on public.shuttle_changes;
create policy shuttle_changes_manage on public.shuttle_changes
  for all to authenticated
  using (academy_id = my_academy_id() and can_see_money())
  with check (academy_id = my_academy_id() and can_see_money());

drop policy if exists parent_messages_select on public.parent_messages;
create policy parent_messages_select on public.parent_messages
  for select to authenticated using (academy_id = my_academy_id());
drop policy if exists parent_messages_insert on public.parent_messages;
create policy parent_messages_insert on public.parent_messages
  for insert to authenticated
  with check (academy_id = my_academy_id() and can_see_money());

grant select, insert, update, delete on public.shuttle_changes to authenticated;
grant select, insert on public.parent_messages to authenticated;
grant select on public.parent_messages, public.shuttle_changes to service_role;

-- 4. 학부모 앱: 오늘부터 2주 안의 '하루만 바뀌는 셔틀' ('shuttle_changes' 추가, 나머지는 16단계와 같음)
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
    'shuttle_changes', coalesce((
      select jsonb_agg(jsonb_build_object('student_id', c.student_id, 'date', c.on_date, 'dir', c.dir, 'car', c.car,
               'slot', to_char(c.slot, 'HH24:MI'), 'time', to_char(c.ride_time, 'HH24:MI'), 'place', c.place, 'cancel', c.cancel, 'note', c.note)
             order by c.on_date, c.dir)
      from public.shuttle_changes c
      where c.student_id = any (v_ids)
        and c.on_date between (now() at time zone 'Asia/Seoul')::date and (now() at time zone 'Asia/Seoul')::date + 14), '[]'::jsonb),
    'notices', coalesce((
      select jsonb_agg(jsonb_build_object('id', n.id, 'title', n.title, 'body', n.body, 'at', n.created_at)
             order by n.created_at desc)
      from (select * from public.notices where academy_id = v.academy_id order by created_at desc limit 30) n), '[]'::jsonb)
  );
end $$;

revoke all on function public.parent_overview(text, date) from public;
grant execute on function public.parent_overview(text, date) to anon, authenticated;

commit;
