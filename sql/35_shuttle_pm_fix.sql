begin;
-- =====================================================================
-- 35단계: 셔틀 시간 오전/오후 바로잡기
--  시간 칸에서 '오전'으로 잘못 골라 저장된 셔틀 시간(오전 1시~8시 59분)을 오후로 바꿉니다.
--  (예: 오전 2:45 → 오후 2:45) 셔틀은 모두 오후라서 화면 순서가 어긋났던 원인이에요.
--  앞으로는 앱이 저장할 때 알아서 오후로 바꿔요. 여러 번 실행해도 괜찮아요.
-- =====================================================================

update public.shuttle_rides set slot = slot + interval '12 hours'
 where slot >= time '01:00' and slot < time '09:00';
update public.shuttle_rides set ride_time = ride_time + interval '12 hours'
 where ride_time >= time '01:00' and ride_time < time '09:00';

update public.shuttle_changes set slot = slot + interval '12 hours'
 where slot >= time '01:00' and slot < time '09:00';
update public.shuttle_changes set ride_time = ride_time + interval '12 hours'
 where ride_time >= time '01:00' and ride_time < time '09:00';

commit;
