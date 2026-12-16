begin;
-- =====================================================================
-- 30단계: 셔틀 동승(도우미) 선생님을 요일 묶음별로 (월수금 / 화목), 묶음마다 최대 2명
--  - shuttle_cars 에 화목 선생님 칸 추가 (teacher_tt, teacher_tt_phone)
--  - 두 번째 선생님 칸 추가 (teacher2·teacher2_phone = 월수금 두 번째, teacher_tt2·teacher_tt2_phone = 화목 두 번째)
--    기존 teacher / teacher_phone 은 '월수금 선생님'으로 씁니다. 화목이 비어 있으면 월수금 선생님이 보여요.
--  - 학부모 앱용 parent_shuttle_cars 가 화목 선생님도 함께 돌려줌
-- 28 SQL을 먼저 실행해야 합니다. 여러 번 실행해도 괜찮아요.
-- =====================================================================

alter table public.shuttle_cars add column if not exists teacher_tt text;
alter table public.shuttle_cars add column if not exists teacher_tt_phone text;
alter table public.shuttle_cars add column if not exists teacher2 text;
alter table public.shuttle_cars add column if not exists teacher2_phone text;
alter table public.shuttle_cars add column if not exists teacher_tt2 text;
alter table public.shuttle_cars add column if not exists teacher_tt2_phone text;

create or replace function public.parent_shuttle_cars(p_token text)
returns jsonb
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v public.parent_sessions;
begin
  v := public._parent_session(p_token);
  return coalesce((
    select jsonb_agg(jsonb_build_object('car', c.car, 'driver', c.driver, 'driver_phone', c.driver_phone,
             'teacher', c.teacher, 'teacher_phone', c.teacher_phone,
             'teacher2', c.teacher2, 'teacher2_phone', c.teacher2_phone,
             'teacher_tt', c.teacher_tt, 'teacher_tt_phone', c.teacher_tt_phone,
             'teacher_tt2', c.teacher_tt2, 'teacher_tt2_phone', c.teacher_tt2_phone) order by c.car)
    from public.shuttle_cars c where c.academy_id = v.academy_id), '[]'::jsonb);
end $$;
grant execute on function public.parent_shuttle_cars(text) to anon, authenticated;

commit;
