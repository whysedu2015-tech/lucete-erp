begin;

-- 1. 선생님 접근 규칙 (단어테스트 앱과 같은 방식: 같은 학원만)
drop policy if exists student_classes_all on public.student_classes;
create policy student_classes_all on public.student_classes
  for all to authenticated
  using (exists (select 1 from public.students s
                 where s.id = student_id and s.academy_id = my_academy_id()))
  with check (exists (select 1 from public.students s
                      where s.id = student_id and s.academy_id = my_academy_id()));

drop policy if exists attendance_all on public.attendance;
create policy attendance_all on public.attendance
  for all to authenticated
  using (academy_id = my_academy_id()) with check (academy_id = my_academy_id());

drop policy if exists makeup_lessons_all on public.makeup_lessons;
create policy makeup_lessons_all on public.makeup_lessons
  for all to authenticated
  using (academy_id = my_academy_id()) with check (academy_id = my_academy_id());

drop policy if exists counseling_notes_all on public.counseling_notes;
create policy counseling_notes_all on public.counseling_notes
  for all to authenticated
  using (academy_id = my_academy_id()) with check (academy_id = my_academy_id());

drop policy if exists tuition_payments_all on public.tuition_payments;
create policy tuition_payments_all on public.tuition_payments
  for all to authenticated
  using (academy_id = my_academy_id()) with check (academy_id = my_academy_id());

-- 학원 설정: 선생님은 보기만, 원장만 수정
drop policy if exists academy_settings_select on public.academy_settings;
create policy academy_settings_select on public.academy_settings
  for select to authenticated using (academy_id = my_academy_id());

drop policy if exists academy_settings_update on public.academy_settings;
create policy academy_settings_update on public.academy_settings
  for update to authenticated
  using (academy_id = my_academy_id() and is_owner())
  with check (academy_id = my_academy_id());

-- 출석 태블릿 목록: 원장만 보고 관리
drop policy if exists kiosk_devices_owner on public.kiosk_devices;
create policy kiosk_devices_owner on public.kiosk_devices
  for all to authenticated
  using (academy_id = my_academy_id() and is_owner())
  with check (academy_id = my_academy_id() and is_owner());

-- 2. 원장이 태블릿 등록 (화면에 한 번만 보여 줄 기기 열쇠를 만들어 돌려줌)
create or replace function public.kiosk_register(p_name text)
returns text
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v_token text;
begin
  if not is_owner() then
    raise exception 'only owner can register a kiosk';
  end if;
  v_token := encode(gen_random_bytes(24), 'hex');
  insert into public.kiosk_devices (academy_id, name, token_hash)
  values (my_academy_id(), p_name, encode(digest(v_token, 'sha256'), 'hex'));
  return v_token;
end $$;

-- 3. 태블릿: 뒷번호 4자리로 학생 이름 찾기 (등록된 태블릿만, 재원생만)
create or replace function public.kiosk_lookup(p_token text, p_last4 text)
returns table (r_id uuid, r_name text)
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v_academy uuid;
begin
  select k.academy_id into v_academy
  from public.kiosk_devices k
  where k.token_hash = encode(digest(p_token, 'sha256'), 'hex') and k.active;
  if v_academy is null then
    raise exception 'invalid kiosk';
  end if;

  return query
  select s.id, s.name
  from public.students s
  where s.academy_id = v_academy
    and s.status = 'active' and s.active
    and s.parent_phone_last4 = p_last4
  order by s.name;
end $$;

-- 4. 태블릿: 등원/하원 처리
--    오늘 처음 찍으면 등원(오늘 수업 요일인 반 모두 출석), 다시 찍으면 하원
create or replace function public.kiosk_check(p_token text, p_student_id uuid)
returns table (r_kind text, r_at timestamptz)
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v_academy uuid;
  v_now     timestamptz := now();
  v_today   date := (now() at time zone 'Asia/Seoul')::date;
  v_dow     int  := extract(dow from (now() at time zone 'Asia/Seoul'))::int;
  v_in      int;
  v_open    int;
begin
  select k.academy_id into v_academy
  from public.kiosk_devices k
  where k.token_hash = encode(digest(p_token, 'sha256'), 'hex') and k.active;
  if v_academy is null then
    raise exception 'invalid kiosk';
  end if;

  update public.kiosk_devices
  set last_seen_at = v_now
  where token_hash = encode(digest(p_token, 'sha256'), 'hex');

  if not exists (select 1 from public.students s
                 where s.id = p_student_id and s.academy_id = v_academy
                   and s.status = 'active' and s.active) then
    raise exception 'student not found';
  end if;

  select count(*) filter (where a.check_in_at is not null),
         count(*) filter (where a.check_in_at is not null and a.check_out_at is null)
  into v_in, v_open
  from public.attendance a
  where a.student_id = p_student_id and a.att_date = v_today;

  if v_in = 0 then
    insert into public.attendance
      (academy_id, student_id, class_id, att_date, status, check_in_at, method)
    select v_academy, p_student_id, c.id, v_today, 'present', v_now, 'tablet'
    from public.student_classes sc
    join public.classes c on c.id = sc.class_id
    where sc.student_id = p_student_id
      and v_dow = any (c.weekdays)
      and (c.starts_on is null or c.starts_on <= v_today)
      and (c.ends_on   is null or c.ends_on   >= v_today)
    on conflict (student_id, class_id, att_date) do update
      set status = 'present', check_in_at = v_now, method = 'tablet', updated_at = v_now;

    if not found then
      -- 오늘 수업 요일이 아닌 날 온 경우(보강 등): 반 없이 기록
      insert into public.attendance
        (academy_id, student_id, class_id, att_date, status, check_in_at, method)
      values (v_academy, p_student_id, null, v_today, 'present', v_now, 'tablet');
    end if;

    return query select 'in'::text, v_now;

  elsif v_open > 0 then
    update public.attendance a
    set check_out_at = v_now, updated_at = v_now
    where a.student_id = p_student_id and a.att_date = v_today
      and a.check_in_at is not null and a.check_out_at is null;

    return query select 'out'::text, v_now;

  else
    return query select 'done'::text, v_now;
  end if;
end $$;

-- 5. 실행 권한: 태블릿(로그인 없음)은 조회·출석 두 가지만, 등록은 로그인한 원장만
revoke all on function public.kiosk_register(text)     from public, anon;
revoke all on function public.kiosk_lookup(text, text) from public;
revoke all on function public.kiosk_check(text, uuid)  from public;
grant execute on function public.kiosk_register(text)     to authenticated;
grant execute on function public.kiosk_lookup(text, text) to anon, authenticated;
grant execute on function public.kiosk_check(text, uuid)  to anon, authenticated;

commit;
