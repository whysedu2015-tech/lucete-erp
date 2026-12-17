begin;
-- =====================================================================
-- 31단계: E레벨·에콩(SEED 제외) 기본틀의 시험 3개를 'Test' 한 항목으로 합치기
--  1. perf_sessions 에 칸마다 통과 점수(pass_score) 칸 추가 (비어 있으면 항목 통과 점수를 씀)
--  2. 본부(R9WWGY) 공통 기본틀 중 M반·Seed·Kinder를 뺀 기본틀에서
--     '받아쓰기 Test' · '해석 Test' · 'Writing Test' 를 빼고
--     'Test' 항목 하나를 넣음: 칸 = Dictation · Translation · Writing (그 기본틀에 있던 시험만)
--     통과 점수 80점, 에콩(E로 시작하지 않는 기본틀)의 Writing 칸만 70점
--  지난 달·이번 달(12월) 표와 기록은 그대로 둡니다. 새 달 표부터 'Test' 하나로 만들어져요.
--  여러 번 실행해도 괜찮아요 (이미 합친 기본틀은 건너뜀).
-- =====================================================================

alter table public.perf_sessions add column if not exists pass_score numeric;

do $$
declare
  v_hq uuid; t record; v_sort int; v_retest boolean; v_ses text[]; v_n int := 0;
begin
  select id into v_hq from public.academies where code = 'R9WWGY';
  if v_hq is null then raise exception '본부 학원 코드 R9WWGY를 찾지 못했어요'; end if;

  for t in
    select * from public.perf_templates
     where academy_id = v_hq and is_global
       and name !~* '^\s*(m|seed|kinder)'
     order by sort, name
  loop
    if not exists (select 1 from public.perf_template_items
                    where template_id = t.id and name in ('받아쓰기 Test', '해석 Test', 'Writing Test')) then
      continue;
    end if;
    if exists (select 1 from public.perf_template_items where template_id = t.id and name = 'Test') then
      continue;
    end if;

    select min(sort), bool_or(retest) into v_sort, v_retest
      from public.perf_template_items
     where template_id = t.id and name in ('받아쓰기 Test', '해석 Test', 'Writing Test');

    v_ses := array[]::text[];
    if exists (select 1 from public.perf_template_items where template_id = t.id and name = '받아쓰기 Test') then
      v_ses := v_ses || 'Dictation'::text; end if;
    if exists (select 1 from public.perf_template_items where template_id = t.id and name = '해석 Test') then
      v_ses := v_ses || 'Translation'::text; end if;
    if exists (select 1 from public.perf_template_items where template_id = t.id and name = 'Writing Test') then
      v_ses := v_ses || (case when t.name ~* '^\s*e' then 'Writing' else 'Writing:70' end); end if;

    delete from public.perf_template_items
     where template_id = t.id and name in ('받아쓰기 Test', '해석 Test', 'Writing Test');
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort)
    values (t.id, v_hq, 'Test', 'score', 80, null, coalesce(v_retest, true), array_to_string(v_ses, ','), coalesce(v_sort, 0));

    v_n := v_n + 1;
    raise notice '기본틀 % → Test (%)', t.name, array_to_string(v_ses, ', ');
  end loop;

  raise notice '기본틀 %개를 바꿨어요', v_n;
end $$;

commit;
