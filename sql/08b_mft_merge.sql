-- =====================================================================
-- 도봉(TUH653): 'MFT' 반 옛 학생의 기록을 'MFT (화목)' 반 새 학생에게 옮기고,
-- 옛 학생과 'MFT' 반을 지웁니다. 이름이 같은 학생끼리 짝을 짓습니다.
-- 짝이 안 맞는 학생이 하나라도 있으면 아무것도 바꾸지 않고 멈춥니다.
-- =====================================================================
begin;

do $$
declare
  v_ac uuid; v_old uuid; v_new uuid; v_pairs int; v_olds int;
  r record; fk record;
begin
  select id into v_ac from public.academies where code = 'TUH653';
  select id into v_old from public.classes where academy_id = v_ac and name = 'MFT';
  select id into v_new from public.classes where academy_id = v_ac and name = 'MFT (화목)';
  if v_ac is null or v_old is null or v_new is null then
    raise exception '학원 또는 반을 찾지 못했어요 (MFT / MFT (화목))';
  end if;

  -- 짝 만들기 (옛 학생 → 새 학생)
  create temp table pairs on commit drop as
    select o.id as old_id, n.id as new_id, o.name
    from (select s.* from public.students s where s.academy_id = v_ac and (s.class_id = v_old or exists (select 1 from public.student_classes sc where sc.student_id = s.id and sc.class_id = v_old))) o
    join (select s.* from public.students s where s.academy_id = v_ac and (s.class_id = v_new or exists (select 1 from public.student_classes sc where sc.student_id = s.id and sc.class_id = v_new))) n
      on regexp_replace(lower(o.name), '\s|\(.*\)', '', 'g') = regexp_replace(lower(n.name), '\s|\(.*\)', '', 'g');
  select count(*) into v_pairs from pairs;
  select count(*) into v_olds from public.students s where s.academy_id = v_ac and (s.class_id = v_old or exists (select 1 from public.student_classes sc where sc.student_id = s.id and sc.class_id = v_old));
  if v_pairs = 0 or v_pairs <> v_olds or v_pairs <> (select count(distinct new_id) from pairs) then
    raise exception '짝이 맞지 않아요: 옛 학생 %명, 짝 %명. 미리 보기로 이름을 확인해 주세요', v_olds, v_pairs;
  end if;

  -- 옛 반 연결은 지움 (새 학생은 이미 MFT (화목)에 있음)
  delete from public.student_classes where class_id = v_old;

  -- 학생을 가리키는 모든 표의 기록을 새 학생으로 옮김 (단어시험·출석·보강·상담·수강료 등)
  for fk in
    select c.conrelid::regclass as tbl, a.attname as col
    from pg_constraint c
    join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
    where c.contype = 'f' and c.confrelid = 'public.students'::regclass and array_length(c.conkey, 1) = 1
      and c.conrelid <> 'public.student_classes'::regclass
  loop
    for r in select * from pairs loop
      begin
        execute format('update %s set %I = $1 where %I = $2', fk.tbl, fk.col, fk.col) using r.new_id, r.old_id;
      exception when unique_violation then
        raise exception '% 학생의 % 기록이 새 학생 기록과 겹쳐서 옮기지 못했어요', r.name, fk.tbl;
      end;
    end loop;
  end loop;

  -- 출석·보강의 반도 새 반으로
  update public.attendance set class_id = v_new where class_id = v_old;
  update public.makeup_lessons set class_id = v_new where class_id = v_old;

  -- 단어시험 반 배정이 있으면 새 반에도 배정
  if to_regclass('public.test_classes') is not null then
    begin
      insert into public.test_classes (test_id, class_id)
        select t.test_id, v_new from public.test_classes t
        where t.class_id = v_old
          and not exists (select 1 from public.test_classes x where x.test_id = t.test_id and x.class_id = v_new);
    exception when others then
      raise notice '단어시험 반 배정은 옮기지 못했어요. 단어테스트 앱에서 MFT (화목) 반에 다시 배정해 주세요';
    end;
  end if;

  -- 옛 학생과 옛 반 지우기
  delete from public.students where id in (select old_id from pairs);
  delete from public.classes where id = v_old;

  raise notice '%명의 기록을 옮기고 옛 학생과 MFT 반을 지웠어요', v_pairs;
end $$;

commit;
