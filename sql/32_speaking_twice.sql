begin;
-- =====================================================================
-- 32단계: Speaking mate 주 2회 → 회차 칸을 두 배로 (7 → 7-1, 7-2)
--  1. 본부(R9WWGY) 공통 기본틀의 Speaking mate 항목: 기본 회차를 두 배로
--     (예: week1,week2 → week1-1,week1-2,week2-1,week2-2)
--  2. 이번 달(2026년 12월) 모든 캠퍼스의 Speaking mate 항목도 칸을 두 배로
--     원래 칸은 '-1'로 이름만 바꿔서 이미 적은 기록은 그대로 남고, 옆에 '-2' 칸이 새로 생겨요.
--  11월까지의 표는 그대로 둡니다. 여러 번 실행해도 괜찮아요 (이미 나눈 항목은 건너뜀).
-- =====================================================================

do $$
declare
  v_hq uuid; t record; it record; s record; v_n int := 0; v_m int := 0;
begin
  select id into v_hq from public.academies where code = 'R9WWGY';
  if v_hq is null then raise exception '본부 학원 코드 R9WWGY를 찾지 못했어요'; end if;

  -- 1. 기본틀
  for t in
    select i.* from public.perf_template_items i
      join public.perf_templates p on p.id = i.template_id
     where p.academy_id = v_hq and p.is_global and i.name ~* '^\s*speaking'
       and coalesce(i.sessions, '') <> '' and i.sessions !~ '-2(\s*,|\s*$)'
  loop
    update public.perf_template_items
       set sessions = (select string_agg(trim(x) || '-1,' || trim(x) || '-2', ',' order by n)
                         from unnest(string_to_array(t.sessions, ',')) with ordinality as u(x, n)
                        where trim(x) <> '')
     where id = t.id;
    v_n := v_n + 1;
  end loop;

  -- 2. 이번 달(12월) 표
  for it in
    select * from public.perf_items
     where month = date '2026-12-01' and name ~* '^\s*speaking'
       and not exists (select 1 from public.perf_sessions ps where ps.item_id = perf_items.id and ps.label ~ '-2$')
  loop
    for s in select * from public.perf_sessions where item_id = it.id order by sort, label loop
      update public.perf_sessions set label = s.label || '-1', sort = s.sort * 2 where id = s.id;
      insert into public.perf_sessions (academy_id, item_id, label, sort)
      values (s.academy_id, it.id, s.label || '-2', s.sort * 2 + 1);
    end loop;
    v_m := v_m + 1;
  end loop;

  raise notice '기본틀 Speaking mate %개, 12월 반 표 %개를 두 칸씩으로 바꿨어요', v_n, v_m;
end $$;

commit;
