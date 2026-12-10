begin;

-- 1. 예약 작업 기능 켜기
create extension if not exists pg_cron with schema pg_catalog;

-- 2. 결석이 생기면 보강 대상에 자동으로 올리기
--    (선생님이 누른 결석 + 밤 마감 자동 결석 모두)
--    결석을 출석으로 바꾸면, 아직 끝나지 않은 보강은 지워짐
create or replace function public.attendance_makeup_sync()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  if new.status = 'absent' then
    if not exists (select 1 from public.makeup_lessons m where m.attendance_id = new.id) then
      insert into public.makeup_lessons (academy_id, student_id, class_id, attendance_id, missed_on)
      values (new.academy_id, new.student_id, new.class_id, new.id, new.att_date);
    end if;
  elsif tg_op = 'UPDATE' and old.status = 'absent' and new.status = 'present' then
    delete from public.makeup_lessons m
    where m.attendance_id = new.id and m.done = false;
  end if;
  return new;
end $$;

drop trigger if exists attendance_makeup_sync on public.attendance;
create trigger attendance_makeup_sync
  after insert or update of status on public.attendance
  for each row execute function public.attendance_makeup_sync();

-- 3. 하루 마감: 마감 시각(기본 밤 10시)이 지났는데 오늘 안 찍힌 학생을 결석으로 기록
--    학부모 알림은 보내지 않음. 여러 번 돌아도 중복으로 기록되지 않음.
create or replace function public.close_day()
returns integer
language plpgsql security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  insert into public.attendance
    (academy_id, student_id, class_id, att_date, status, method)
  select s.academy_id, s.id, c.id,
         (now() at time zone st.timezone)::date, 'absent', 'auto'
  from public.academy_settings st
  join public.students s
    on s.academy_id = st.academy_id and s.status = 'active' and s.active
  join public.student_classes sc on sc.student_id = s.id
  join public.classes c on c.id = sc.class_id
  where (now() at time zone st.timezone)::time >= st.close_time
    and extract(dow from (now() at time zone st.timezone))::int = any (c.weekdays)
    and (c.starts_on is null or c.starts_on <= (now() at time zone st.timezone)::date)
    and (c.ends_on   is null or c.ends_on   >= (now() at time zone st.timezone)::date)
    and not exists (
      select 1 from public.attendance a
      where a.student_id = s.id
        and a.att_date = (now() at time zone st.timezone)::date
        and a.check_in_at is not null
    )
  on conflict (student_id, class_id, att_date) do nothing;

  get diagnostics v_count = row_count;
  return v_count;
end $$;

revoke all on function public.close_day()               from public, anon, authenticated;
revoke all on function public.attendance_makeup_sync()  from public, anon, authenticated;

commit;

-- 4. 매시 5분마다 마감 확인 (마감 시각이 지난 학원만 처리됨)
--    밤 10시 마감이면 22:05에 처리되고, 23:05에 한 번 더 확인함
select cron.schedule('attendance-close-day', '5 * * * *', 'select public.close_day();');
