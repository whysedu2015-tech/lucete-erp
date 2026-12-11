-- 도봉(TUH653): 'MFT' 반의 옛 학생과 'MFT (화목)' 반의 새 학생 짝 미리 보기 (아무것도 바꾸지 않음)
with a as (select id from public.academies where code = 'TUH653'),
old_c as (select c.id from public.classes c, a where c.academy_id = a.id and c.name = 'MFT'),
new_c as (select c.id from public.classes c, a where c.academy_id = a.id and c.name = 'MFT (화목)'),
o as (select s.id, s.name, s.login_id from public.students s, a where s.academy_id = a.id and (s.class_id in (select id from old_c) or exists (select 1 from public.student_classes sc where sc.student_id = s.id and sc.class_id in (select id from old_c)))),
n as (select s.id, s.name, s.login_id from public.students s, a where s.academy_id = a.id and (s.class_id in (select id from new_c) or exists (select 1 from public.student_classes sc where sc.student_id = s.id and sc.class_id in (select id from new_c))))
select o.name as 옛_학생, o.login_id as 옛_아이디, n.name as 새_학생, n.login_id as 새_아이디,
       (select count(*) from public.attempts t where t.student_id = o.id) as 단어시험_기록,
       (select count(*) from public.attendance t where t.student_id = o.id) as 출석_기록
from o left join n on regexp_replace(lower(o.name), '\s|\(.*\)', '', 'g') = regexp_replace(lower(n.name), '\s|\(.*\)', '', 'g')
order by o.name;
