# lucete-erp 작업 규칙

루체테어학원 출석·학원 관리 앱 (GitHub Pages + Supabase `voca-test` 프로젝트 공유).

## 진행 방식
- 항상 먼저 물어보고 확인받은 뒤 작업한다. 앞서 나가지 않는다.
- 대화로 하나씩 결정하며 진행한다.

## 실수에서 나온 규칙
- 짙은 남색 배경 위에는 **흰색 로고**를 바로 올린다. 로고 뒤에 흰색 바탕 상자를 깔지 않는다.
- 학부모 알림(알림톡)이 연결되기 전에는 화면에 "학부모님께 알림을 보냈어요" 같은 문구를 쓰지 않는다.
- 길이가 긴 SQL은 채팅에 붙이지 말고 파일로 주고, 실행 전에 첫 줄 `begin;`과 마지막 줄 `commit;`을 확인하게 한다 (채팅 복사 시 잘린 적 있음).
- 지각 기능은 쓰지 않는다 (출석 상태는 출석·결석·하원만).
- 새 표를 만드는 SQL에는 RLS 규칙과 함께 **`grant select, insert, update, delete ... to authenticated`도 꼭 넣는다** (이 프로젝트는 새 표에 권한이 자동으로 주어지지 않아 "permission denied"가 난 적 있음).
- 특정 학원에만 넣는 SQL은 학원 이름(like '%삼송%')이 아니라 **학원 코드**로 찾는다 (이름이 비슷한 학원이 여러 개라 실패한 적 있음). 코드를 모르면 먼저 물어본다.
- 파일을 줄 때는 **어디에 붙여 넣는지**(SQL Editor인지, Edge Functions 코드 편집기인지) 파일마다 따로 분명히 안내한다. .sql은 SQL Editor, .ts는 Edge Functions (Supabase 코드를 SQL Editor에 붙여 넣은 적 있음).
- 예약 작업(pg_cron)은 `cron.job` 표를 직접 update하면 permission denied가 난다. 끄기는 `select cron.unschedule('이름');`, 켜기는 `select cron.schedule(...)`로 안내한다.
- 앱을 고쳐 올린 뒤에는 브라우저가 옛 버전을 보여줄 수 있으니 Ctrl + Shift + R 새로고침을 안내한다.
- 칸에 **새 값**(예: attendance.method 'past')을 쓰기 시작할 때는 그 칸의 check 제약(허용 값 목록)을 먼저 확인하고, 필요하면 SQL로 넓힌다 (지난 날짜 출석이 'attendance_method_check' 오류로 저장 안 된 적 있음).

## 구조
- `index.html` 관리 페이지(원장·선생님), `kiosk.html` 출석 태블릿, `parent.html` 학부모 앱(웹앱 푸시), `sw.js` 푸시용 서비스 워커, `config.js` Supabase 공개 키
- `sql/` 실행한 SQL 기록, `supabase/functions/` Edge Function 코드 (create-teacher, send-push)
- 학부모 알림은 카카오 대신 웹앱 푸시만 사용 (학부모 로그인: 학생 아이디 + 학부모 전화번호 뒷 4자리)
- 비밀 키(VAPID 개인 키, WEBHOOK_SECRET)는 저장소에 올리지 않는다
- 학생·반 명단의 원본은 이 앱이다. 단어테스트 앱은 같은 표를 가져다 쓴다.
- 기존 voca-test 표는 지우거나 바꾸지 않고, 칸·표 추가만 한다.
- 색: 남색 #1B2340, 루체테 빨강 #D7141C
- 역할: 원장(role=owner) · 행정(role=teacher + is_office) · 교사. 원비·수강료·매출·특이사항은 원장·행정만 (`can_see_money()`, `student_fees` 표)
- 수행 기록 기본틀은 전국 공통(본부 학원 R9WWGY, `academies.is_hq`, `perf_templates.is_global`). 본부 원장만 고치고, 캠퍼스는 반·월별 항목만 고친다.
- 자동 결석 처리는 학원마다 설정의 '자동 결석 처리 사용'(academy_settings.auto_close, 기본 꺼짐)으로 켠다. 예약 작업은 항상 켜 두고, 켠 학원만 처리한다 (14 SQL).
- 지난 날짜 출석 수정은 method 'past', 등원 시각 없이 기록하고 학부모 알림을 보내지 않는다 (send-push도 오늘 날짜만 알림).
- 수행 기록: M반(기본틀 이름이 M으로 시작)은 회차 대신 시험 날짜가 칸 제목. O·X 항목은 O·△·X 고르기(△=주황, 불통 아님). 칸에 처음 기록한 날이 그 칸의 날짜(held_on)가 되고, [불통 모아보기]는 그 날짜로 모든 반의 불통 학생을 시험 종류별로 모은다.
- 셔틀 시간표: `shuttle_plans`(판: 이름·시작일, 시작일 지난 가장 최근 판 = 지금 시간표) + `shuttle_rides`(학생·요일·등원/하원·호차·slot·ride_time·장소). 등원 slot=수업 시간, ride_time=태우는 시간 / 하원 slot=출발 시간, ride_time=내리는 시간(없어도 됨). 도봉 첫 판은 27 SQL. 보기는 모두, 고치기는 원장·행정(can_see_money). 새 판은 보고 있는 판을 복사. 퇴원생은 화면에서 자동 제외. 학부모 앱은 parent_overview의 'shuttle'(16 SQL).
- 셔틀 하루 변경: `shuttle_changes`(학생·날짜·등원/하원, 시간·장소·호차 또는 cancel=안 탐). 학부모 알림은 `parent_messages`에 한 줄 넣으면 Database Webhook(INSERT) → send-push가 그 학생 학부모에게 푸시 (18 SQL). 한 명 고칠 때 알림 기본 켜짐, 일괄 수정은 기본 꺼짐. 화면 문구는 "알림을 보냈어요 (알림을 켠 분께 가요)"처럼 푸시를 켠 학부모에게만 간다는 걸 밝힌다.
- 보강한 선생님: `makeup_lessons.done_by`(선생님) 또는 `by_kind`('video' 화상수업 / 'class2' 수업2, 20 SQL), 보강 목록에서 언제든 고름. 선생님 직함은 `teachers.title`(원장이 설정에서, rpc set_teacher_title), 비어 있으면 원장/선생님. 선생님별 보강 건수는 원장만. 학부모 앱에는 누가 보강했는지 보이지 않는다.
- 로그인 화면: 제목은 만델라 명언 + 원장님이 정한 문구. 기능 꼬리표는 위쪽 메뉴(nav)에서 자동으로 만든다 — 새 메뉴를 추가하면 `heroChips()`의 NAME에 보여 줄 이름만 넣는다 (사람·설정은 뺌, '학부모 앱 알림'은 항상 끝에).
- 학부모 앱은 보강 목록을 자동으로 보여 주지 않는다. 학원이 보낸 개별 알림(`parent_messages`: kind makeup/shuttle, ref_id)만 학부모 앱 '메시지' 탭에 보인다 (21 SQL). 보강 알림은 [알림 보내기] 버튼으로만 보내고(일시를 넣을 때 자동으로 묻지 않음), 보낸 알림은 지우지 않고 관리 화면 공지 탭 '학부모 개별 알림 기록'에 모두 남긴다. 개별 알림은 같은 학원 선생님 모두 보낼 수 있다.
- 레벨 이동 합산(중등): 수행 기록 [레벨 이동 합산]. M반의 '모의고사' 40% + '문법고사' 30% + '해석영작고사' 30%, 재시는 1차 점수, 기간 안에 여러 번이면 평균, 결석 0점. 기준 M11 65 · M12~M14 75 · M15 80 + 모의고사 평균 90(M15는 고3 모의). 기본 기간은 지난달~이번 달.
- 반 이동: 반 전체가 올라가면 [반 수정]으로 이름만 바꾼다. 몇 명만 옮길 때는 학생·반 탭에서 체크 → [반 이동] (원장만). 정규반이 바뀔 때마다 `class_moves`에 기록(그때 반 이름도 저장, 25 SQL), 학생 상세에 '반 이동'으로 보인다.
- 학습 리포트(관리 '리포트' 탭, 학부모 앱 '리포트' 탭, 26 SQL `reports`: comment=고친 코멘트, data=보낼 때 내용 고정, status draft/sent, 보내기는 원장만 → parent_messages kind 'report'로 푸시). 공용 화면 `report-view.js`·`report.css`: 월별 + 레벨 완성(SEED 1개월·에콩 2개월·E 3개월, 기간 선택). 서명은 교사 이름 대신 "루체테어학원 ○○캠퍼스". 시험은 내 평균/100 · 같은 레벨(같은 기본틀) 학원 평균, O·X는 수행률 %, 그래프는 마지막에 한 번에. 코멘트는 루브릭으로 자동 초안(잘한 점 최대 3 · 더 노력할 점 최대 2 · 다음 목표 1) → 선생님이 필요할 때만 고침. 루브릭 원본: Docs '리포트 코멘트 루브릭' https://claude.ai/artifact/7H6kXPwXQgCUsembmpLWpW
