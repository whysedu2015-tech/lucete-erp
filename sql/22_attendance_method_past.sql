-- =====================================================================
-- 22단계: 출석 기록 방식에 'past'(지난 날짜 수정) 허용
-- 지난 날짜 출석·결석을 고칠 때 method='past'로 저장하는데, 출석 표가
-- tablet/teacher/auto 만 받도록 되어 있어 저장이 안 되던 문제를 고칩니다.
-- 받는 값을 넓히기만 하고, 기존 기록은 바뀌지 않습니다. 여러 번 실행해도 됩니다.
-- =====================================================================
begin;

alter table public.attendance drop constraint if exists attendance_method_check;
alter table public.attendance
  add constraint attendance_method_check check (method in ('tablet', 'teacher', 'auto', 'past'));

commit;
