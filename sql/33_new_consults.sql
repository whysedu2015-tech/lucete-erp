begin;
-- =====================================================================
-- 33단계: 신규원생 상담 (관리 화면 '신규 상담' 메뉴, 원장·행정만)
--  1. new_consults 표: 상담 기록 + 레벨테스트·추천 반 + 알게 된 경로 + 진행 상태
--     상태: consult 상담 / test 레벨테스트 / planned 등록 예정 / enrolled 등록 / hold 보류 / lost 미등록
--  2. enroll_due_students(): '등록 예정'이고 수강 시작일이 된 학생을 학생 목록(students)에 넣음
--     (반 연결, 단어시험 PIN, 학생 아이디 포함). 넣으면 상태가 '등록'으로 바뀌어요.
--  3. 예약 작업 'enroll-new-students': 매일 한국 시간 0시 5분에 위 함수를 실행
--     (앱을 열 때도 한 번씩 실행해서, 예약 작업이 늦어도 그날 바로 들어가요)
-- 기존 표는 바꾸지 않고 새 표·함수만 추가합니다. 여러 번 실행해도 괜찮아요.
-- =====================================================================

create table if not exists public.new_consults (
  id            uuid primary key default gen_random_uuid(),
  academy_id    uuid not null references public.academies(id) on delete cascade,
  name          text not null,                 -- 학생 이름
  eng_name      text,                          -- 영어 이름
  school        text,
  grade         text,
  parent_phone  text,
  student_phone text,
  consult_on    date not null default ((now() at time zone 'Asia/Seoul')::date),
  source        text,                          -- 알게 된 경로
  test_result   text,                          -- 레벨테스트 결과
  rec_class     text,                          -- 추천 반
  notes         text,                          -- 상담 내용
  status        text not null default 'consult'
                check (status in ('consult', 'test', 'planned', 'enrolled', 'hold', 'lost')),
  class_id      uuid references public.classes(id) on delete set null,   -- 등록할 반
  start_on      date,                          -- 수강 시작일
  login_id      text,                          -- 학생 아이디 (선택)
  pin           text,                          -- 단어시험 PIN 4자리
  student_id    uuid references public.students(id) on delete set null,  -- 학생 목록에 넣은 뒤 연결
  enroll_error  text,                          -- 자동으로 넣다가 안 된 이유 (예: 같은 아이디)
  created_by    uuid default auth.uid(),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index if not exists new_consults_academy_idx on public.new_consults (academy_id, consult_on desc);

alter table public.new_consults enable row level security;
drop policy if exists new_consults_all on public.new_consults;
create policy new_consults_all on public.new_consults
  for all to authenticated
  using (academy_id = my_academy_id() and can_see_money())
  with check (academy_id = my_academy_id() and can_see_money());
grant select, insert, update, delete on public.new_consults to authenticated;

-- 시작일이 된 '등록 예정' 학생을 학생 목록에 넣기
-- 예약 작업(로그인 없음)으로 부르면 모든 학원, 앱에서 부르면 내 학원만 처리해요.
create or replace function public.enroll_due_students()
returns integer
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  c record; v_sid uuid; v_n int := 0;
  v_today date := (now() at time zone 'Asia/Seoul')::date;
begin
  if auth.uid() is not null and not can_see_money() then return 0; end if;
  for c in
    select * from public.new_consults
     where status = 'planned' and start_on is not null and start_on <= v_today and student_id is null
       and (auth.uid() is null or academy_id = my_academy_id())
     order by start_on, created_at
     for update skip locked
  loop
    begin
      insert into public.students (academy_id, name, login_id, class_id, pin_hash, parent_phone, school, grade,
                                   enrolled_on, status, active, student_phone)
      values (c.academy_id,
              c.name || case when coalesce(trim(c.eng_name), '') <> '' then ' (' || trim(c.eng_name) || ')' else '' end,
              nullif(trim(coalesce(c.login_id, '')), ''), c.class_id, c.pin, c.parent_phone, c.school, c.grade,
              c.start_on, 'active', true, c.student_phone)
      returning id into v_sid;
      if c.class_id is not null then
        insert into public.student_classes (student_id, class_id) values (v_sid, c.class_id) on conflict do nothing;
      end if;
      update public.new_consults
         set status = 'enrolled', student_id = v_sid, enroll_error = null, updated_at = now()
       where id = c.id;
      v_n := v_n + 1;
    exception when others then
      update public.new_consults set enroll_error = sqlerrm, updated_at = now() where id = c.id;
    end;
  end loop;
  return v_n;
end $$;
grant execute on function public.enroll_due_students() to authenticated;

-- 매일 한국 시간 0시 5분 (UTC 15시 5분)
select cron.schedule('enroll-new-students', '5 15 * * *', $cron$select public.enroll_due_students();$cron$);

commit;
