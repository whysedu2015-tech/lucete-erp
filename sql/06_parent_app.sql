-- =====================================================================
-- 학부모 앱 준비: 학생 아이디, 공지, 학부모 로그인, 푸시 구독
-- 기존 표는 칸 추가만 하고, 지우거나 바꾸지 않습니다.
-- =====================================================================
begin;

-- 1. 학생 아이디 (예: kis26055) — 학부모 로그인에 사용
alter table public.students add column if not exists login_id text;
create unique index if not exists students_academy_login_uidx
  on public.students (academy_id, lower(login_id))
  where login_id is not null and login_id <> '';
create index if not exists students_login_idx on public.students (lower(login_id));

-- 2. 공지사항 (관리 페이지에서 작성 → 학부모 앱에 표시)
create table if not exists public.notices (
  id         uuid primary key default gen_random_uuid(),
  academy_id uuid not null references public.academies(id) on delete cascade,
  title      text not null,
  body       text not null default '',
  created_by uuid references public.teachers(id) on delete set null,
  created_at timestamptz not null default now()
);
alter table public.notices enable row level security;
drop policy if exists notices_all on public.notices;
create policy notices_all on public.notices
  for all to authenticated
  using (academy_id = my_academy_id()) with check (academy_id = my_academy_id());
grant select, insert, update, delete on public.notices to authenticated;

-- 3. 학부모 로그인 기록, 실패 횟수, 푸시 구독 (직접 접근 금지, 아래 기능으로만 사용)
create table if not exists public.parent_sessions (
  id           uuid primary key default gen_random_uuid(),
  token_hash   text not null unique,
  academy_id   uuid not null references public.academies(id) on delete cascade,
  phone_digits text not null,
  created_at   timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);
create table if not exists public.parent_login_fails (
  login_key    text primary key,
  fails        integer not null default 0,
  locked_until timestamptz
);
create table if not exists public.push_subscriptions (
  id           uuid primary key default gen_random_uuid(),
  session_id   uuid references public.parent_sessions(id) on delete cascade,
  academy_id   uuid not null references public.academies(id) on delete cascade,
  phone_digits text not null,
  endpoint     text not null unique,
  p256dh       text not null,
  auth         text not null,
  created_at   timestamptz not null default now()
);
create index if not exists push_subs_target_idx on public.push_subscriptions (academy_id, phone_digits);
alter table public.parent_sessions    enable row level security;
alter table public.parent_login_fails enable row level security;
alter table public.push_subscriptions enable row level security;

-- 푸시 발송 기능(Edge Function)이 읽고 정리할 수 있도록 서버 전용 권한
grant select, insert, update, delete on public.push_subscriptions to service_role;
grant select on public.students, public.academies, public.classes, public.attendance, public.notices to service_role;
grant select, insert on public.teachers to service_role;

-- 4. 학부모 로그인: 아이디 + 학부모 전화번호 뒷 4자리, 5번 틀리면 15분 잠금
create or replace function public.parent_login(p_login_id text, p_last4 text)
returns table (r_ok boolean, r_token text, r_academy_name text, r_error text)
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v_key     text := lower(trim(coalesce(p_login_id, '')));
  v_locked  timestamptz;
  v_academy uuid;
  v_digits  text;
  v_token   text;
begin
  if v_key = '' then
    return query select false, null::text, null::text, 'empty'; return;
  end if;

  select f.locked_until into v_locked from public.parent_login_fails f where f.login_key = v_key;
  if v_locked is not null and v_locked > now() then
    return query select false, null::text, null::text, 'locked'; return;
  end if;

  select s.academy_id, regexp_replace(coalesce(s.parent_phone, ''), '\D', '', 'g')
  into v_academy, v_digits
  from public.students s
  where lower(s.login_id) = v_key
    and s.status = 'active'
    and s.parent_phone_last4 = trim(coalesce(p_last4, ''))
    and length(regexp_replace(coalesce(s.parent_phone, ''), '\D', '', 'g')) >= 4
  limit 1;

  if v_academy is null then
    insert into public.parent_login_fails (login_key, fails, locked_until)
    values (v_key, 1, null)
    on conflict (login_key) do update set
      fails = case when parent_login_fails.locked_until is not null and parent_login_fails.locked_until <= now()
                   then 1 else parent_login_fails.fails + 1 end,
      locked_until = case when (case when parent_login_fails.locked_until is not null and parent_login_fails.locked_until <= now()
                                     then 1 else parent_login_fails.fails + 1 end) >= 5
                          then now() + interval '15 minutes' else null end;
    return query select false, null::text, null::text, 'invalid'; return;
  end if;

  delete from public.parent_login_fails where login_key = v_key;
  v_token := encode(gen_random_bytes(24), 'hex');
  insert into public.parent_sessions (token_hash, academy_id, phone_digits)
  values (encode(digest(v_token, 'sha256'), 'hex'), v_academy, v_digits);

  return query select true, v_token, (select a.name from public.academies a where a.id = v_academy), null::text;
end $$;

-- 내부용: 토큰으로 학부모 확인 (180일 지나면 다시 로그인)
create or replace function public._parent_session(p_token text)
returns public.parent_sessions
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v public.parent_sessions;
begin
  select * into v from public.parent_sessions
  where token_hash = encode(digest(coalesce(p_token, ''), 'sha256'), 'hex');
  if v.id is null or v.created_at < now() - interval '180 days' then
    raise exception 'invalid session';
  end if;
  update public.parent_sessions set last_seen_at = now() where id = v.id;
  return v;
end $$;

-- 5. 학부모 앱 화면 데이터: 자녀(형제자매 포함), 출결, 보강, 단어시험(외부교재), 공지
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
    'notices', coalesce((
      select jsonb_agg(jsonb_build_object('id', n.id, 'title', n.title, 'body', n.body, 'at', n.created_at)
             order by n.created_at desc)
      from (select * from public.notices where academy_id = v.academy_id order by created_at desc limit 30) n), '[]'::jsonb)
  );
end $$;

-- 6. 푸시 알림 구독 저장·해제, 로그아웃
create or replace function public.parent_save_push(p_token text, p_endpoint text, p_p256dh text, p_auth text)
returns void
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v public.parent_sessions;
begin
  v := public._parent_session(p_token);
  insert into public.push_subscriptions (session_id, academy_id, phone_digits, endpoint, p256dh, auth)
  values (v.id, v.academy_id, v.phone_digits, p_endpoint, p_p256dh, p_auth)
  on conflict (endpoint) do update set
    session_id = excluded.session_id, academy_id = excluded.academy_id, phone_digits = excluded.phone_digits,
    p256dh = excluded.p256dh, auth = excluded.auth;
end $$;

create or replace function public.parent_logout(p_token text)
returns void
language plpgsql security definer
set search_path = public, extensions
as $$
begin
  delete from public.parent_sessions
  where token_hash = encode(digest(coalesce(p_token, ''), 'sha256'), 'hex');
end $$;

revoke all on function public.parent_login(text, text)                    from public;
revoke all on function public._parent_session(text)                       from public, anon, authenticated;
revoke all on function public.parent_overview(text, date)                 from public;
revoke all on function public.parent_save_push(text, text, text, text)    from public;
revoke all on function public.parent_logout(text)                         from public;
grant execute on function public.parent_login(text, text)                 to anon, authenticated;
grant execute on function public.parent_overview(text, date)              to anon, authenticated;
grant execute on function public.parent_save_push(text, text, text, text) to anon, authenticated;
grant execute on function public.parent_logout(text)                      to anon, authenticated;

commit;
