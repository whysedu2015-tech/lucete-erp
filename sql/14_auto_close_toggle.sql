-- =====================================================================
-- 14단계: 자동 결석 처리를 학원마다 켜고 끄기 (처음에는 꺼짐)
-- - academy_settings.auto_close 추가 (기본 false)
-- - 설정 행이 없는 학원(나중에 만든 학원)에 설정 행 만들기
-- - close_day는 자동 결석을 켠 학원만 처리
-- - 설정 저장은 원장만 (set_academy_settings)
-- - 예약 작업 다시 켜기 (학원별로 켠 곳만 처리되므로 안전)
-- =====================================================================
begin;

alter table public.academy_settings
  add column if not exists auto_close boolean not null default false;

insert into public.academy_settings (academy_id)
select id from public.academies
on conflict do nothing;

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
  where st.auto_close
    and (now() at time zone st.timezone)::time >= st.close_time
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

revoke all on function public.close_day() from public, anon, authenticated;

create or replace function public.set_academy_settings(p_close_time time, p_auto_close boolean)
returns void
language plpgsql security definer
set search_path = public
as $$
begin
  if not is_owner() then raise exception '원장만 바꿀 수 있어요'; end if;
  insert into public.academy_settings (academy_id, close_time, auto_close, updated_at)
  values (my_academy_id(), coalesce(p_close_time, '22:00'), coalesce(p_auto_close, false), now())
  on conflict (academy_id) do update
    set close_time = excluded.close_time, auto_close = excluded.auto_close, updated_at = now();
end $$;

revoke all on function public.set_academy_settings(time, boolean) from public, anon;
grant execute on function public.set_academy_settings(time, boolean) to authenticated;

commit;

-- 매시 5분마다 확인 (자동 결석을 켠 학원만 처리)
select cron.schedule('attendance-close-day', '5 * * * *', 'select public.close_day();');
