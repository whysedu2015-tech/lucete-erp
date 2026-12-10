// 원장이 선생님 계정을 바로 만드는 기능 (Supabase Edge Function: create-teacher)
// - 로그인한 사람이 승인된 "원장"인지 확인한 뒤
// - 이메일 인증 없이 바로 쓸 수 있는 계정을 만들고, 같은 학원 선생님으로 등록해요.
import { createClient } from 'npm:@supabase/supabase-js@2';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);

  try {
    // 새 방식(sb_secret_...) 키가 있으면 그것을, 없으면 예전 service_role 키를 사용
    let secretKey = '';
    try { secretKey = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') || '{}').default || ''; } catch { /* 무시 */ }
    secretKey = secretKey || Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '';
    if (!secretKey) return json({ error: '서버 키를 찾지 못했어요' }, 500);
    const admin = createClient(Deno.env.get('SUPABASE_URL')!, secretKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    // 1) 요청한 사람 확인
    const token = (req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, '');
    const { data: { user }, error: userErr } = await admin.auth.getUser(token);
    if (userErr || !user) return json({ error: '로그인이 필요해요' }, 401);

    const { data: me } = await admin.from('teachers')
      .select('academy_id, role, status').eq('id', user.id).maybeSingle();
    if (!me || me.role !== 'owner' || me.status !== 'approved') {
      return json({ error: '원장만 선생님 계정을 만들 수 있어요' }, 403);
    }

    // 2) 입력 확인
    const body = await req.json().catch(() => ({}));
    const name = String(body.name || '').trim();
    const email = String(body.email || '').trim().toLowerCase();
    const password = String(body.password || '');
    const role = body.role === 'owner' ? 'owner' : 'teacher';
    if (!name) return json({ error: '이름을 입력해 주세요' }, 400);
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return json({ error: '이메일 형식이 올바르지 않아요' }, 400);
    if (password.length < 6) return json({ error: '비밀번호는 6자 이상이어야 해요' }, 400);

    // 3) 계정 만들기 (이메일 인증 없이 바로 사용)
    const { data: created, error: createErr } = await admin.auth.admin.createUser({
      email, password, email_confirm: true, user_metadata: { name },
    });
    if (createErr || !created?.user) {
      const m = createErr?.message || '';
      return json({ error: /already|registered|exists/i.test(m) ? '이미 가입된 이메일이에요' : (m || '계정을 만들지 못했어요') }, 400);
    }

    // 4) 같은 학원 선생님으로 등록 (승인된 상태)
    const { error: tErr } = await admin.from('teachers').insert({
      id: created.user.id, academy_id: me.academy_id, name, email, role, status: 'approved',
    });
    if (tErr) {
      await admin.auth.admin.deleteUser(created.user.id);
      return json({ error: '선생님 등록에 실패했어요: ' + tErr.message }, 400);
    }

    return json({ ok: true });
  } catch (e) {
    return json({ error: String((e as Error)?.message || e) }, 500);
  }
});
