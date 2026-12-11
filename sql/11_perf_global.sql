-- =====================================================================
-- 11단계: 수행 기록 기본틀을 본부 공통으로
-- - 본부 학원(코드 R9WWGY)에 is_hq 표시, 본부 기본틀은 모든 캠퍼스가 함께 씀
-- - 기본틀 이름 앞부분은 쉼표로 여러 개 (예: Sprout,Sp,Bud)
-- - 삼송(MYM9VK)에 넣었던 반별 기본틀은 지우고 레벨별 공통 기본틀 5개를 넣음
--   (이미 만들어진 삼송 12월 수행 표와 기록은 그대로 남음)
-- =====================================================================
begin;

alter table public.academies add column if not exists is_hq boolean not null default false;
alter table public.perf_templates add column if not exists is_global boolean not null default false;

-- 본부 기본틀은 모든 학원이 볼 수 있음 (고치는 건 본부 원장만)
drop policy if exists perf_templates_select on public.perf_templates;
create policy perf_templates_select on public.perf_templates
  for select to authenticated using (academy_id = my_academy_id() or is_global);
drop policy if exists perf_template_items_select on public.perf_template_items;
create policy perf_template_items_select on public.perf_template_items
  for select to authenticated using (
    academy_id = my_academy_id()
    or exists (select 1 from public.perf_templates t where t.id = template_id and t.is_global));

do $$
declare v_hq uuid; v_ss uuid; v_t uuid;
begin
  select id into v_hq from public.academies where code = 'R9WWGY';
  if v_hq is null then raise exception '본부 학원 코드 R9WWGY를 찾지 못했어요'; end if;
  select id into v_ss from public.academies where code = 'MYM9VK';
  update public.academies set is_hq = true where id = v_hq;

  -- 삼송 반별 기본틀 지우기 (반에 직접 연결해 둔 것도 풀림)
  if v_ss is not null then delete from public.perf_templates where academy_id = v_ss; end if;
  -- 본부 공통 기본틀을 새로 넣음 (다시 실행해도 겹치지 않게 먼저 지움)
  delete from public.perf_templates where academy_id = v_hq and is_global;

  insert into public.perf_templates (academy_id, name, match, sort, is_global) values (v_hq, 'Seed', 'Seed', 0, true) returning id into v_t;
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Workbook Test', 'score', null, null, false, '1회,2회,3회,4회', 1);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 2);
  insert into public.perf_templates (academy_id, name, match, sort, is_global) values (v_hq, 'Sprout · Bud', 'Sprout,Sp,Bud', 1, true) returning id into v_t;
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 2);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 3);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 4);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 5);
  insert into public.perf_templates (academy_id, name, match, sort, is_global) values (v_hq, 'E3 ~ E4-1', 'E3,E4-1', 2, true) returning id into v_t;
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '받아쓰기 Test', 'score', null, null, false, '1회,2회,3회,4회', 2);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 3);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 4);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 5);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 6);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 7);
  insert into public.perf_templates (academy_id, name, match, sort, is_global) values (v_hq, 'E4-2 이상', 'E4-2,E5,E6,E7,E8', 3, true) returning id into v_t;
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '받아쓰기 Test', 'score', null, null, false, '1회,2회,3회,4회', 2);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 3);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 4);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '패턴시험', 'score', 80, null, true, '1회,2회,3회,4회', 5);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 6);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 7);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 8);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'WING', 'check', null, null, false, '제출,평가,첨삭', 9);
  insert into public.perf_templates (academy_id, name, match, sort, is_global) values (v_hq, 'M반', 'M', 4, true) returning id into v_t;
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'VOCAMAP', 'score', null, null, false, '1회,2회,3회,4회', 0);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Reading Voca Test', 'score', null, null, false, '1회,2회,3회,4회', 1);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 2);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '문법고사', 'score', null, null, false, '1회,2회,3회,4회', 3);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '모의고사', 'score', null, null, false, '1회,2회,3회,4회', 4);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, '해석영작고사', 'score', null, null, true, '1회,2회,3회,4회', 5);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 6);
  insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_hq, 'WING', 'check', null, null, false, '제출,평가,첨삭', 7);
end $$;

commit;
