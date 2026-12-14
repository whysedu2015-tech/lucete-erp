-- =====================================================================
-- 20단계: 보강 '수업2' 추가 + 학부모 앱에서 '누가 보강했는지' 빼기
--  · makeup_lessons.by_kind : 'video'(화상수업) / 'class2'(수업2) / 비어 있으면 선생님(done_by)
--    19단계의 online=true 기록은 by_kind='video' 로 옮깁니다 (online 칸은 그대로 둠)
--  · 학부모 앱 함수는 18단계 모양으로 되돌립니다 (보강에 'by' 없음)
-- 여러 번 실행해도 같은 결과가 나옵니다.
-- =====================================================================
begin;

alter table public.makeup_lessons
  add column if not exists by_kind text check (by_kind in ('video', 'class2'));

update public.makeup_lessons set by_kind = 'video'
 where online = true and by_kind is null;

-- 학부모 앱: 18단계와 같은 내용 (보강한 선생님은 보내지 않음)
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
