// 학부모 앱 푸시 알림 보내기 (Supabase Edge Function: send-push)
// Database Webhook이 attendance(추가·수정), notices(추가), perf_records(재시 날짜), parent_messages(추가, 셔틀 변경 등) 변경을 알려 주면
// 해당 학부모(또는 학원 전체)의 휴대폰으로 푸시 알림을 보내요.
//
// 필요한 Secrets (Edge Functions > Secrets):
//   WEBHOOK_SECRET  : Database Webhook 헤더 x-webhook-secret 와 같은 값
//   VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY : 푸시 키
import { createClient } from 'npm:@supabase/supabase-js@2';
import webpush from 'npm:web-push@3';

const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { 'Content-Type': 'application/json' } });
const digits = (p: string | null) => String(p || '').replace(/\D/g, '');
const ymdK = (d: string) => { const t = new Date(d + 'T00:00:00Z'); return `${t.getUTCMonth() + 1}/${t.getUTCDate()}(${'일월화수목금토'[t.getUTCDay()]})`; };
const hm = (iso: string) => new Date(iso).toLocaleTimeString('ko-KR', { timeZone: 'Asia/Seoul', hour: '2-digit', minute: '2-digit', hour12: false });

Deno.serve(async (req) => {
  if (req.headers.get('x-webhook-secret') !== Deno.env.get('WEBHOOK_SECRET')) return json({ error: 'forbidden' }, 403);

  let secretKey = '';
  try { secretKey = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') || '{}').default || ''; } catch { /* 무시 */ }
  secretKey = secretKey || Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '';
  const db = createClient(Deno.env.get('SUPABASE_URL')!, secretKey, { auth: { persistSession: false } });
  webpush.setVapidDetails('mailto:whysedu2015@gmail.com', Deno.env.get('VAPID_PUBLIC_KEY')!, Deno.env.get('VAPID_PRIVATE_KEY')!);

  const { type, table, record: r, old_record: o } = await req.json();
  let academyId = '', phone = '', title = '', body = '';

  if (table === 'attendance' && r) {
    // 어떤 알림인지 판단 (밤 마감 자동 결석은 알림 없음)
    let kind = '';
    if (r.status === 'present' && r.check_in_at && (type === 'INSERT' || !o?.check_in_at)) kind = 'in';
    if (type === 'UPDATE' && r.check_out_at && !o?.check_out_at) kind = 'out';
    if (r.status === 'absent' && r.method !== 'auto' && (type === 'INSERT' || o?.status !== 'absent')) kind = 'absent';
    if (!kind) return json({ skip: 'no event' });
    // 지난 날짜를 고친 기록은 알림 없음
    const todayKst = new Date(Date.now() + 9 * 3600 * 1000).toISOString().slice(0, 10);
    if (r.att_date && r.att_date !== todayKst) return json({ skip: 'past date' });

    // 태블릿은 오늘 수업 반마다 한 줄씩 기록하므로, 같은 시각의 첫 줄만 알림
    if (kind === 'in' || kind === 'out') {
      const col = kind === 'in' ? 'check_in_at' : 'check_out_at';
      const { data: same } = await db.from('attendance').select('id').eq('student_id', r.student_id)
        .eq('att_date', r.att_date).eq(col, r[col]).order('id').limit(1);
      if (same && same[0] && same[0].id !== r.id) return json({ skip: 'duplicate' });
    }

    const { data: s } = await db.from('students').select('name, parent_phone, academy_id').eq('id', r.student_id).maybeSingle();
    if (!s) return json({ skip: 'no student' });
    academyId = s.academy_id; phone = digits(s.parent_phone);
    if (phone.length < 4) return json({ skip: 'no phone' });

    let cls = '';
    if (r.class_id) { const { data: c } = await db.from('classes').select('name').eq('id', r.class_id).maybeSingle(); cls = c?.name || ''; }
    body = kind === 'in' ? `${s.name} 학생이 ${hm(r.check_in_at)}에 등원했어요.`
         : kind === 'out' ? `${s.name} 학생이 ${hm(r.check_out_at)}에 하원했어요.`
         : `${s.name} 학생이 오늘 ${cls ? cls + ' ' : ''}수업에 결석했어요.`;
  } else if (table === 'perf_records' && r) {
    // 재시·재재시 날짜가 새로 정해지거나 바뀌었을 때만 알림
    let which = '', day = '';
    if (r.reretest_on && r.reretest_on !== o?.reretest_on) { which = '재재시험'; day = r.reretest_on; }
    else if (r.retest_on && r.retest_on !== o?.retest_on) { which = '재시험'; day = r.retest_on; }
    if (!which) return json({ skip: 'no retest date' });
    const { data: s } = await db.from('students').select('name, parent_phone, academy_id').eq('id', r.student_id).maybeSingle();
    if (!s) return json({ skip: 'no student' });
    academyId = s.academy_id; phone = digits(s.parent_phone);
    if (phone.length < 4) return json({ skip: 'no phone' });
    const { data: ses } = await db.from('perf_sessions').select('label, item_id').eq('id', r.session_id).maybeSingle();
    let item = '';
    if (ses) { const { data: it } = await db.from('perf_items').select('name').eq('id', ses.item_id).maybeSingle(); item = it?.name || ''; }
    body = `${s.name} 학생 ${item}${ses?.label ? `(${ses.label})` : ''} ${which}이 있어요 · ${ymdK(day)}`;
  } else if (table === 'parent_messages' && type === 'INSERT' && r) {
    // 관리 화면에서 '학부모에게 알림 보내기'로 넣은 알림 (셔틀 변경 등)
    const { data: s } = await db.from('students').select('parent_phone, academy_id').eq('id', r.student_id).maybeSingle();
    if (!s) return json({ skip: 'no student' });
    academyId = s.academy_id; phone = digits(s.parent_phone);
    if (phone.length < 4) return json({ skip: 'no phone' });
    body = String(r.body || '').slice(0, 300);
    if (!body) return json({ skip: 'empty' });
  } else if (table === 'notices' && type === 'INSERT' && r) {
    academyId = r.academy_id;
    body = `[공지] ${r.title}`;
  } else {
    return json({ skip: 'not handled' });
  }

  const { data: a } = await db.from('academies').select('name').eq('id', academyId).maybeSingle();
  title = a?.name || '루체테어학원';

  let q = db.from('push_subscriptions').select('id, endpoint, p256dh, auth').eq('academy_id', academyId);
  if (phone) q = q.eq('phone_digits', phone);
  const { data: subs } = await q;

  const payload = JSON.stringify({ title, body, url: 'parent.html' });
  let sent = 0;
  for (const sub of subs || []) {
    try {
      await webpush.sendNotification({ endpoint: sub.endpoint, keys: { p256dh: sub.p256dh, auth: sub.auth } }, payload, { TTL: 60 * 60 * 12 });
      sent++;
    } catch (e) {
      const code = (e as { statusCode?: number }).statusCode;
      if (code === 404 || code === 410) await db.from('push_subscriptions').delete().eq('id', sub.id);   // 앱 삭제·알림 해제된 기기 정리
    }
  }
  return json({ ok: true, sent });
});
