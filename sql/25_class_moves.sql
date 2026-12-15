-- =====================================================================
-- 25단계: 반 이동 기록 (레벨업 등)
-- 학생의 정규반이 바뀔 때마다 한 줄씩 남깁니다 (언제, 어느 반 → 어느 반, 이유, 누가).
-- 새 표만 만듭니다. 여러 번 실행해도 같은 결과가 나옵니다.
-- =====================================================================
begin;

create table if not exists public.class_moves (
  id          uuid primary key default gen_random_uuid(),
  academy_id  uuid not null references public.academies(id) on delete cascade,
  student_id  uuid not null references public.students(id) on delete cascade,
  from_class  uuid references public.classes(id) on delete set null,
  to_class    uuid references public.classes(id) on delete set null,
  from_name   text,                 -- 그때의 반 이름 (반 이름이 나중에 바뀌어도 남도록)
  to_name     text,
  moved_on    date not null default ((now() at time zone 'Asia/Seoul')::date),
  reason      text,                 -- 예: 레벨업 (합산 78점)
  moved_by    uuid default auth.uid(),
  created_at  timestamptz not null default now()
);
create index if not exists class_moves_student_idx on public.class_moves (student_id, moved_on);

alter table public.class_moves enable row level security;
drop policy if exists class_moves_select on public.class_moves;
create policy class_moves_select on public.class_moves
  for select to authenticated using (academy_id = my_academy_id());
drop policy if exists class_moves_insert on public.class_moves;
create policy class_moves_insert on public.class_moves
  for insert to authenticated with check (academy_id = my_academy_id());

grant select, insert on public.class_moves to authenticated;

commit;
