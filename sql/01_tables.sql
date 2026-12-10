-- =====================================================================
-- 출석 관리 시스템 1단계: 표 추가 (voca-test)
-- 기존 표와 데이터는 지우거나 바꾸지 않고, 칸과 표를 "추가"만 합니다.
-- 여러 번 실행해도 같은 결과가 나오도록 만들었습니다.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- 1. 학생(students)에 칸 추가
--    학부모 번호 뒷 4자리는 전체 번호에서 자동으로 만들어집니다.
-- ---------------------------------------------------------------------
alter table public.students
  add column if not exists parent_phone text,
  add column if not exists school       text,
  add column if not exists grade        text,
  add column if not exists enrolled_on  date,
  add column if not exists status       text not null default 'active';

alter table public.students
  add column if not exists parent_phone_last4 text
  generated always as (
    right(regexp_replace(coalesce(parent_phone, ''), '\D', '', 'g'), 4)
  ) stored;

do $$ begin
  alter table public.students
    add constraint students_status_check
    check (status in ('active', 'paused', 'withdrawn'));  -- 재원, 휴원, 퇴원
exception when duplicate_object then null; end $$;

create index if not exists students_academy_last4_idx
  on public.students (academy_id, parent_phone_last4);

-- ---------------------------------------------------------------------
-- 2. 반(classes)에 칸 추가
--    weekdays: 수업 요일 (0=일, 1=월, 2=화, 3=수, 4=목, 5=금, 6=토)
--    kind: regular(정규) / special(특강), 특강은 기간(starts_on~ends_on)
-- ---------------------------------------------------------------------
alter table public.classes
  add column if not exists teacher_id uuid references public.teachers(id) on delete set null,
  add column if not exists weekdays   smallint[] not null default '{}',
  add column if not exists kind       text not null default 'regular',
  add column if not exists starts_on  date,
  add column if not exists ends_on    date;

do $$ begin
  alter table public.classes
    add constraint classes_kind_check check (kind in ('regular', 'special'));
exception when duplicate_object then null; end $$;

-- ---------------------------------------------------------------------
-- 3. 학생-반 연결 (한 학생이 정규반 + 특강반 등 여러 반 수강)
--    지금 students.class_id에 들어 있는 반은 그대로 옮겨 담습니다.
-- ---------------------------------------------------------------------
create table if not exists public.student_classes (
  student_id uuid not null references public.students(id) on delete cascade,
  class_id   uuid not null references public.classes(id)  on delete cascade,
  created_at timestamptz not null default now(),
  primary key (student_id, class_id)
);

insert into public.student_classes (student_id, class_id)
select id, class_id from public.students where class_id is not null
on conflict do nothing;

-- ---------------------------------------------------------------------
-- 4. 출석 기록
--    status: present(출석) / absent(결석), 하원은 check_out_at으로 기록
--    method: tablet(태블릿) / teacher(선생님) / auto(밤 마감 자동 결석)
-- ---------------------------------------------------------------------
create table if not exists public.attendance (
  id             uuid primary key default gen_random_uuid(),
  academy_id     uuid not null references public.academies(id) on delete cascade,
  student_id     uuid not null references public.students(id)  on delete cascade,
  class_id       uuid references public.classes(id) on delete set null,
  att_date       date not null default ((now() at time zone 'Asia/Seoul')::date),
  status         text not null check (status in ('present', 'absent')),
  check_in_at    timestamptz,
  check_out_at   timestamptz,
  method         text check (method in ('tablet', 'teacher', 'auto')),
  absence_reason text,
  marked_by      uuid references public.teachers(id) on delete set null,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (student_id, class_id, att_date)
);

create index if not exists attendance_academy_date_idx
  on public.attendance (academy_id, att_date);

-- ---------------------------------------------------------------------
-- 5. 보강
-- ---------------------------------------------------------------------
create table if not exists public.makeup_lessons (
  id            uuid primary key default gen_random_uuid(),
  academy_id    uuid not null references public.academies(id) on delete cascade,
  student_id    uuid not null references public.students(id)  on delete cascade,
  class_id      uuid references public.classes(id) on delete set null,
  attendance_id uuid references public.attendance(id) on delete set null,
  missed_on     date not null,
  scheduled_at  timestamptz,
  done          boolean not null default false,
  memo          text,
  created_at    timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 6. 상담 기록
-- ---------------------------------------------------------------------
create table if not exists public.counseling_notes (
  id         uuid primary key default gen_random_uuid(),
  academy_id uuid not null references public.academies(id) on delete cascade,
  student_id uuid not null references public.students(id)  on delete cascade,
  teacher_id uuid references public.teachers(id) on delete set null,
  noted_on   date not null default ((now() at time zone 'Asia/Seoul')::date),
  content    text not null,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 7. 수강료 (납부 여부와 날짜만)
--    billing_month: 해당 월의 1일 (예: 2026-12-01)
-- ---------------------------------------------------------------------
create table if not exists public.tuition_payments (
  id            uuid primary key default gen_random_uuid(),
  academy_id    uuid not null references public.academies(id) on delete cascade,
  student_id    uuid not null references public.students(id)  on delete cascade,
  billing_month date not null,
  paid          boolean not null default false,
  paid_on       date,
  memo          text,
  created_at    timestamptz not null default now(),
  unique (student_id, billing_month)
);

-- ---------------------------------------------------------------------
-- 8. 학원 설정 (하루 마감 시각: 밤 10시)
-- ---------------------------------------------------------------------
create table if not exists public.academy_settings (
  academy_id uuid primary key references public.academies(id) on delete cascade,
  close_time time not null default '22:00',
  timezone   text not null default 'Asia/Seoul',
  updated_at timestamptz not null default now()
);

insert into public.academy_settings (academy_id)
select id from public.academies
on conflict do nothing;

-- ---------------------------------------------------------------------
-- 9. 출석 태블릿 등록 (등록된 기기에서만 출석 화면이 열림)
-- ---------------------------------------------------------------------
create table if not exists public.kiosk_devices (
  id           uuid primary key default gen_random_uuid(),
  academy_id   uuid not null references public.academies(id) on delete cascade,
  name         text not null,
  token_hash   text not null unique,
  active       boolean not null default true,
  created_at   timestamptz not null default now(),
  last_seen_at timestamptz
);

-- ---------------------------------------------------------------------
-- 10. 보안: 새 표는 일단 잠가 둡니다 (RLS 켜기).
--     누가 어떤 데이터를 볼 수 있는지 규칙은 다음 단계에서 추가합니다.
-- ---------------------------------------------------------------------
alter table public.student_classes  enable row level security;
alter table public.attendance       enable row level security;
alter table public.makeup_lessons   enable row level security;
alter table public.counseling_notes enable row level security;
alter table public.tuition_payments enable row level security;
alter table public.academy_settings enable row level security;
alter table public.kiosk_devices    enable row level security;

commit;
