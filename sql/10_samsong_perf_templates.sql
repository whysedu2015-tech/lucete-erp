-- 삼송캠퍼스 수행 기록 기본틀 (12월 엑셀에서 뽑은 반별 항목)
begin;

do $$
declare v_ac uuid; v_t uuid; v_n int;
begin
  select count(*) into v_n from public.academies where name like '%삼송%';
  if v_n <> 1 then raise exception '삼송 학원을 하나로 찾지 못했어요 (%개)', v_n; end if;
  select id into v_ac from public.academies where name like '%삼송%';

  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'Seed') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'Seed', 'Seed', 0) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Workbook Test', 'score', null, null, false, '1회,2회,3회,4회', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 2);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'Bud A2') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'Bud A2', 'Bud A2', 1) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '받아쓰기 Test', 'score', null, null, false, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 5);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 6);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'E4-1') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'E4-1', 'E4-1', 2) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '받아쓰기 Test', 'score', null, null, false, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 5);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 6);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 7);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'E6-1-1') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'E6-1-1', 'E6-1-1', 3) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '받아쓰기 Test', 'score', null, null, false, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '패턴시험', 'score', 80, null, true, '1회,2회,3회,4회', 5);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 6);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 7);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 8);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'WING', 'check', null, null, false, '제출,평가,첨삭', 9);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'E6-1-2') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'E6-1-2', 'E6-1-2', 4) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '받아쓰기 Test', 'score', null, null, false, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '패턴시험', 'score', 80, null, true, '1회,2회,3회,4회', 5);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 6);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 7);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 8);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'WING', 'check', null, null, false, '제출,평가,첨삭', 9);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'E8-1') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'E8-1', 'E8-1', 5) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '받아쓰기 Test', 'score', null, null, false, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '패턴시험', 'score', 80, null, true, '1회,2회,3회,4회', 5);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 6);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 7);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 8);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'WING', 'check', null, null, false, '제출,평가,첨삭', 9);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'Sp A2') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'Sp A2', 'Sp A2', 6) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 18, 24, true, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 5);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'Bud A1') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'Bud A1', 'Bud A1', 7) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 18, 24, true, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 5);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'E3-2') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'E3-2', 'E3-2', 8) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 5);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'G 문제 풀이', 'check', null, null, false, 'week1,week2,week3,week4', 6);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 7);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'E4-2') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'E4-2', 'E4-2', 9) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '패턴시험', 'score', 80, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 5);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 6);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'G 문제 풀이', 'check', null, null, false, 'week1,week2,week3,week4', 7);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 8);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'WING', 'check', null, null, false, '제출,평가,첨삭', 9);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'E5-1') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'E5-1', 'E5-1', 10) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Speaking Mate', 'check', null, null, false, 'week1,week2,week3,week4', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Dictation', 'check', null, null, false, 'week1,week2,week3,week4', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '단어시험', 'score', 90, null, true, '1회,2회,3회,4회', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '패턴시험', 'score', 80, null, true, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석 Test', 'score', 80, null, true, '1회,2회,3회,4회', 5);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Writing Test', 'score', 70, null, true, '1회,2회,3회,4회', 6);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 7);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'WING', 'check', null, null, false, '제출,평가,첨삭', 8);
  end if;
  if not exists (select 1 from public.perf_templates where academy_id = v_ac and name = 'M12~M14') then
    insert into public.perf_templates (academy_id, name, match, sort) values (v_ac, 'M12~M14', 'M1', 11) returning id into v_t;
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'LAT', 'score', null, null, false, '1회,2회,3회,4회', 0);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '해석영작고사', 'score', null, null, true, '1회,2회,3회,4회', 1);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Homework', 'check', null, null, false, 'week1,week2,week3,week4', 2);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'WING', 'check', null, null, false, '제출,평가,첨삭', 3);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'VOCAMAP', 'score', null, null, false, '1회,2회,3회,4회', 4);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, 'Reading Voca Test', 'score', null, null, false, '1회,2회,3회,4회', 5);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '문법입력 및 문법고사', 'score', null, null, false, '1회,2회,3회,4회', 6);
    insert into public.perf_template_items (template_id, academy_id, name, kind, pass_score, pass_of, retest, sessions, sort) values (v_t, v_ac, '모의고사', 'score', null, null, false, '1회,2회,3회,4회', 7);
  end if;
end $$;

commit;
