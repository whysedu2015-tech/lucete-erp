-- =====================================================================
-- 21단계: 학부모 앱 '메시지' (보강 탭 대신)
--  · 학부모 앱은 보강 목록을 자동으로 받지 않고, 학원이 보낸 개별 알림(보강 일정·셔틀 변경)만 '메시지'로 봄
--  · parent_messages.ref_id : 어떤 보강(등)에 대한 알림인지 (학원 기록용)
--  · 개별 알림은 같은 학원 선생님 모두 보낼 수 있음 (보강 일정은 선생님도 잡으므로)
--  · 보낸 알림은 지우지 않고 학원에 모두 남김 (지우기 권한 없음)
-- 여러 번 실행해도 같은 결과가 나옵니다.
-- =====================================================================
begin;

alter table public.parent_messages
  add column if not exists ref_id uuid;
create index if not exists parent_messages_ref_idx on public.parent_messages (ref_id);

drop policy if exists parent_messages_insert on public.parent_messages;
create policy parent_messages_insert on public.parent_messages
  for insert to authenticated
  with check (academy_id = my_academy_id());

-- 학부모 앱: 'makeups' 대신 'messages' (최근 120일, 100건까지). 나머지는 20단계와 같음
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
    'messages', coalesce((
      select jsonb_agg(jsonb_build_object('student_id', x.student_id, 'kind', x.kind, 'body', x.body, 'at', x.created_at)
             order by x.created_at desc)
      from (select * from public.parent_messages pm
            where pm.student_id = any (v_ids) and pm.created_at >= now() - interval '120 days'
            order by pm.created_at desc limit 100) x), '[]'::jsonb),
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
