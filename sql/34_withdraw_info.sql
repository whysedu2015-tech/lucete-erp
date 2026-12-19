begin;
-- =====================================================================
-- 34단계: 퇴원 기록 (퇴원일 · 퇴원 사유 · 메모)
--  학생(students) 표에 칸 3개만 추가합니다. 기존 칸·기록은 그대로예요.
--  이미 퇴원 상태인 학생은 퇴원일이 비어 있어요 (학생·반 탭 → [퇴원] 목록에서 넣을 수 있어요).
--  여러 번 실행해도 괜찮아요.
-- =====================================================================

alter table public.students add column if not exists withdrawn_on    date;
alter table public.students add column if not exists withdraw_reason text;
alter table public.students add column if not exists withdraw_note   text;

commit;
