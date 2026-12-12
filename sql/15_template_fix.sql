-- =====================================================================
-- 15단계: 본부 공통 기본틀 고치기
-- 1) LAT → '듣기평가 (LAT)' (기본틀과 이미 만들어진 반 수행 항목 모두)
-- 2) 'E3 ~ E4-1' → 'E3'으로 바꾸고, 'E4-1' 기본틀 새로 (E3 항목 + 패턴시험)
--    (패턴시험은 E4부터, WING은 지금처럼 E4-2 이상)
-- 3) M반 문법고사 기본 회차를 ch1, ch2, ch3, ch4로
-- 여러 번 실행해도 같은 결과가 나오도록 만들었습니다.
-- =====================================================================
begin;

do $$
declare v_hq uuid; v_e3 uuid; v_e41 uuid; v_e42 uuid;
begin
  select id into v_hq from public.academies where code = 'R9WWGY';
  if v_hq is null then raise exception '본부 학원 코드 R9WWGY를 찾지 못했어요'; end if;

  -- 1) 듣기평가 (LAT)
  update public.perf_template_items set name = '듣기평가 (LAT)' where name = 'LAT';
  update public.perf_items          set name = '듣기평가 (LAT)' where name = 'LAT';

  -- 2) E3 / E4-1 나누기
  update public.perf_templates set name = 'E3', match = 'E3'
   where academy_id = v_hq and is_global and name = 'E3 ~ E4-1';
  select id into v_e3  from public.perf_templates where academy_id = v_hq and is_global and name = 'E3';
  select id into v_e42 from public.perf_templates where academy_id = v_hq and is_global and name = 'E4-2 이상';
  if v_e3 is null or v_e42 is null then raise exception 'E3 또는 E4-2 이상 기본틀을 찾지 못했어요'; end if;

  if not exists (select 1 from public.perf_templates where academy_id = v_hq and is_global and name = 'E4-1') then
    insert into public.perf_templates (academy_id, name, match, sort, is_global)
    values (v_hq, 'E4-1', 'E4-1', 3, true) returning id into v_e41;
    -- E3 항목 그대로
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort)
    select v_e41, v_hq, name, kind, pass_score, pass_of, retest, sessions, sort
      from public.perf_template_items where template_id = v_e3;
    -- 패턴시험 추가 (E4-2 이상 기본틀의 설정 그대로)
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort)
    select v_e41, v_hq, name, kind, pass_score, pass_of, retest, sessions, 5
      from public.perf_template_items where template_id = v_e42 and name = '패턴시험';
  end if;
  update public.perf_templates set sort = 4 where academy_id = v_hq and is_global and name = 'E4-2 이상';
  update public.perf_templates set sort = 5 where academy_id = v_hq and is_global and name = 'M반';

  -- 3) 중등 문법고사 회차
  update public.perf_template_items i set sessions = 'ch1,ch2,ch3,ch4'
    from public.perf_templates t
   where i.template_id = t.id and t.academy_id = v_hq and t.is_global and t.name = 'M반' and i.name = '문법고사';
end $$;

commit;
