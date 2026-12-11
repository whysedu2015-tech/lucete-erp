-- =====================================================================
-- 9단계: 수행 기록 (레벨별 기본틀 + 반·월별 수행 표 + 재시 날짜)
-- 새 표만 만들고, classes에는 칸 하나(perf_template_id)만 추가합니다.
-- 여러 번 실행해도 같은 결과가 나오도록 만들었습니다.
-- =====================================================================

begin;

-- 1. 레벨별 기본틀 (예: BUD, E4, M) - 원장만 만들고 고침
create table if not exists public.perf_templates (
  id          uuid primary key default gen_random_uuid(),
  academy_id  uuid not null references public.academies(id) on delete cascade,
  name        text not null,              -- 기본틀 이름 (예: BUD)
  match       text,                       -- 반 이름이 이 글자로 시작하면 자동 연결 (예: BUD)
  sort        integer not null default 0,
  created_at  timestamptz not null default now()
);

create table if not exists public.perf_template_items (
  id           uuid primary key default gen_random_uuid(),
  template_id  uuid not null references public.perf_templates(id) on delete cascade,
  academy_id   uuid not null references public.academies(id) on delete cascade,
  name         text not null,             -- 예: 단어시험, Dictation, Homework
  kind         text not null default 'score' check (kind in ('score', 'check')),  -- 점수 / O·X
  pass_score   numeric,                   -- 통과 점수 (예: 90, 또는 17)
  pass_of      numeric,                   -- 몇 개 중인지 (예: 24 → 24개 중 17개)
  retest       boolean not null default false,  -- 재시 대상 시험
  sessions     text,                      -- 기본 회차 이름 (쉼표로, 예: week1,week2,week3,week4)
  sort         integer not null default 0
);

-- 2. 반에 기본틀 연결 (비어 있으면 반 이름으로 자동 연결)
alter table public.classes
  add column if not exists perf_template_id uuid references public.perf_templates(id) on delete set null;

-- 3. 반·월별 수행 항목 (기본틀에서 가져온 뒤 반에서 고칠 수 있음)
create table if not exists public.perf_items (
  id          uuid primary key default gen_random_uuid(),
  academy_id  uuid not null references public.academies(id) on delete cascade,
  class_id    uuid not null references public.classes(id) on delete cascade,
  month       date not null,              -- 그 달 1일
  name        text not null,
  kind        text not null default 'score' check (kind in ('score', 'check')),
  pass_score  numeric,
  pass_of     numeric,
  retest      boolean not null default false,
  sort        integer not null default 0,
  created_at  timestamptz not null default now()
);
create index if not exists perf_items_class_month_idx on public.perf_items (class_id, month);

-- 4. 회차 (예: unit 5, week1, 35회)
create table if not exists public.perf_sessions (
  id          uuid primary key default gen_random_uuid(),
  academy_id  uuid not null references public.academies(id) on delete cascade,
  item_id     uuid not null references public.perf_items(id) on delete cascade,
  label       text not null,
  held_on     date,
  sort        integer not null default 0
);
create index if not exists perf_sessions_item_idx on public.perf_sessions (item_id);

-- 5. 학생별 기록 (칸 하나: 80/85/95, O, 결석 …) + 재시·재재시 날짜
create table if not exists public.perf_records (
  id           uuid primary key default gen_random_uuid(),
  academy_id   uuid not null references public.academies(id) on delete cascade,
  session_id   uuid not null references public.perf_sessions(id) on delete cascade,
  student_id   uuid not null references public.students(id) on delete cascade,
  value        text,
  retest_on    date,
  reretest_on  date,
  updated_by   uuid,
  updated_at   timestamptz not null default now(),
  unique (session_id, student_id)
);
create index if not exists perf_records_student_idx on public.perf_records (student_id);

-- 6. 접근 규칙: 같은 학원 선생님은 모두 보고 기록, 기본틀은 원장만 고침
alter table public.perf_templates      enable row level security;
alter table public.perf_template_items enable row level security;
alter table public.perf_items          enable row level security;
alter table public.perf_sessions       enable row level security;
alter table public.perf_records        enable row level security;

drop policy if exists perf_templates_select on public.perf_templates;
create policy perf_templates_select on public.perf_templates
  for select to authenticated using (academy_id = my_academy_id());
drop policy if exists perf_templates_owner on public.perf_templates;
create policy perf_templates_owner on public.perf_templates
  for all to authenticated
  using (academy_id = my_academy_id() and is_owner())
  with check (academy_id = my_academy_id() and is_owner());

drop policy if exists perf_template_items_select on public.perf_template_items;
create policy perf_template_items_select on public.perf_template_items
  for select to authenticated using (academy_id = my_academy_id());
drop policy if exists perf_template_items_owner on public.perf_template_items;
create policy perf_template_items_owner on public.perf_template_items
  for all to authenticated
  using (academy_id = my_academy_id() and is_owner())
  with check (academy_id = my_academy_id() and is_owner());

drop policy if exists perf_items_all on public.perf_items;
create policy perf_items_all on public.perf_items
  for all to authenticated
  using (academy_id = my_academy_id()) with check (academy_id = my_academy_id());

drop policy if exists perf_sessions_all on public.perf_sessions;
create policy perf_sessions_all on public.perf_sessions
  for all to authenticated
  using (academy_id = my_academy_id()) with check (academy_id = my_academy_id());

drop policy if exists perf_records_all on public.perf_records;
create policy perf_records_all on public.perf_records
  for all to authenticated
  using (academy_id = my_academy_id()) with check (academy_id = my_academy_id());

grant select, insert, update, delete on
  public.perf_templates, public.perf_template_items,
  public.perf_items, public.perf_sessions, public.perf_records
to authenticated;

commit;
