import { sendPush } from './webpush.js';

const COOKIE = 'dayroom_invite';
const PUBLIC = new Set(['/manifest.json', '/favicon.png', '/push_sw.js', '/privacy', '/privacy.html']);
const MAX_ITEMS = 300;
const STALE_MS = 30 * 60 * 1000;

function codes(env) {
  return (env.INVITE_CODES || '')
    .split(',')
    .map((c) => c.trim())
    .filter((c) => c.length >= 4);
}

function cookieOf(request) {
  const raw = request.headers.get('Cookie') || '';
  for (const part of raw.split(';')) {
    const [k, ...v] = part.trim().split('=');
    if (k === COOKIE) return decodeURIComponent(v.join('='));
  }
  return null;
}

function allowed(request, env) {
  const c = cookieOf(request);
  return c !== null && codes(env).includes(c);
}

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' },
  });
}

function gatePage(error) {
  const html = `<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#F5F3EF">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="dayroom">
<link rel="apple-touch-icon" href="icons/Icon-192.png">
<link rel="manifest" href="manifest.json">
<title>dayroom</title>
<style>
*{box-sizing:border-box}
body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#F5F3EF;color:#1D1D1B;
font-family:-apple-system,BlinkMacSystemFont,"Apple SD Gothic Neo","Noto Sans KR",sans-serif}
main{width:100%;max-width:340px;padding:24px}
img{width:72px;height:72px;border-radius:18px;display:block;margin-bottom:28px}
h1{font-size:28px;font-weight:300;letter-spacing:-.5px;margin:0 0 6px}
p{color:#8A857E;font-size:14px;margin:0 0 28px;line-height:1.5}
input{width:100%;font-size:18px;padding:12px 0;border:0;border-bottom:1px solid #DDD8D0;background:transparent;outline:none;color:#1D1D1B;letter-spacing:1px}
input:focus{border-bottom-color:#1D1D1B}
button{margin-top:28px;width:100%;padding:15px;border:0;border-radius:999px;background:#1D1D1B;color:#F5F3EF;font-size:16px}
.err{color:#D9634A;font-size:13px;margin-top:10px;min-height:18px}
</style></head><body><main>
<img src="icons/Icon-192.png" alt="">
<h1>dayroom</h1>
<p>초대받은 사람만 들어올 수 있어요.<br>받은 초대 코드를 넣어 주세요.</p>
<form method="post" action="gate">
<input name="code" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="초대 코드" required>
<div class="err">${error ? '초대 코드가 맞지 않아요.' : ''}</div>
<button type="submit">들어가기</button>
</form></main></body></html>`;
  return new Response(html, {
    status: error ? 401 : 200,
    headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' },
  });
}

async function subId(endpoint) {
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(endpoint));
  return [...new Uint8Array(hash)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

function validSub(sub) {
  return (
    sub &&
    typeof sub.endpoint === 'string' &&
    sub.endpoint.startsWith('https://') &&
    sub.endpoint.length < 1000 &&
    sub.keys &&
    typeof sub.keys.p256dh === 'string' &&
    typeof sub.keys.auth === 'string' &&
    sub.keys.p256dh.length < 200 &&
    sub.keys.auth.length < 100
  );
}

function cleanSub(sub) {
  return { endpoint: sub.endpoint, keys: { p256dh: sub.keys.p256dh, auth: sub.keys.auth } };
}

function text(v, max) {
  return typeof v === 'string' ? v.slice(0, max) : '';
}

async function readJson(request) {
  if ((Number(request.headers.get('content-length')) || 0) > 200_000) return null;
  try {
    return await request.json();
  } catch {
    return null;
  }
}

async function savePlan(request, env) {
  const data = await readJson(request);
  if (!data || !validSub(data.sub) || !Array.isArray(data.items) || data.items.length > MAX_ITEMS) {
    return json({ error: 'bad request' }, 400);
  }
  const now = Date.now();
  const items = [];
  for (const i of data.items) {
    const at = Number(i?.at);
    if (!Number.isFinite(at) || at < now - STALE_MS || at > now + 21 * 86400000) continue;
    const body = text(i.body, 300);
    if (!body) continue;
    items.push([Math.floor(at), text(i.title, 40) || 'dayroom', body]);
  }
  const sub = cleanSub(data.sub);
  const id = await subId(sub.endpoint);
  const origin = new URL(request.url).origin;
  const stmts = [
    env.DB.prepare(
      'INSERT INTO subs (id, sub, origin, updated) VALUES (?1, ?2, ?3, ?4) ON CONFLICT(id) DO UPDATE SET sub = ?2, origin = ?3, updated = ?4',
    ).bind(id, JSON.stringify(sub), origin, now),
    env.DB.prepare('DELETE FROM items WHERE sub_id = ?1').bind(id),
    ...items.map(([at, title, body]) =>
      env.DB.prepare('INSERT INTO items (sub_id, at, title, body) VALUES (?1, ?2, ?3, ?4)').bind(id, at, title, body),
    ),
  ];
  await env.DB.batch(stmts);
  return json({ ok: true, count: items.length });
}

async function sendTest(request, env) {
  const data = await readJson(request);
  if (!data || !validSub(data.sub)) return json({ error: 'bad request' }, 400);
  const status = await sendPush(
    cleanSub(data.sub),
    { title: text(data.title, 40) || 'dayroom', body: text(data.body, 300) || '알림이 잘 와요!' },
    env,
    new URL(request.url).origin,
  );
  return status >= 200 && status < 300 ? json({ ok: true }) : json({ error: 'push failed', status }, 502);
}

async function handle(request, env) {
  const url = new URL(request.url);
  const path = url.pathname;

  if (path === '/gate' && request.method === 'POST') {
    const form = await request.formData().catch(() => null);
    const code = String(form?.get('code') || '').trim();
    if (!codes(env).includes(code)) return gatePage(true);
    return new Response(null, {
      status: 303,
      headers: {
        location: '/',
        'set-cookie': `${COOKIE}=${encodeURIComponent(code)}; Path=/; Max-Age=34560000; HttpOnly; Secure; SameSite=Lax`,
      },
    });
  }

  if (PUBLIC.has(path) || path.startsWith('/icons/')) return env.ASSETS.fetch(request);

  if (!allowed(request, env)) {
    if (path.startsWith('/api/')) return json({ error: 'invite required' }, 401);
    return gatePage(false);
  }

  if (path === '/api/key' && request.method === 'GET') return json({ key: env.VAPID_PUBLIC });
  if (path === '/api/plan' && request.method === 'POST') return savePlan(request, env);
  if (path === '/api/test' && request.method === 'POST') return sendTest(request, env);
  if (path.startsWith('/api/')) return json({ error: 'not found' }, 404);

  return env.ASSETS.fetch(request);
}

async function deliver(env) {
  const now = Date.now();
  const { results } = await env.DB.prepare(
    'SELECT i.rowid AS rid, i.sub_id, i.at, i.title, i.body, s.sub, s.origin FROM items i JOIN subs s ON s.id = i.sub_id WHERE i.at <= ?1 ORDER BY i.at LIMIT 200',
  )
    .bind(now)
    .all();
  const done = [];
  const gone = new Set();
  for (const r of results) {
    done.push(r.rid);
    if (gone.has(r.sub_id) || r.at < now - STALE_MS) continue;
    try {
      const status = await sendPush(JSON.parse(r.sub), { title: r.title, body: r.body }, env, r.origin);
      if (status === 404 || status === 410) gone.add(r.sub_id);
    } catch {}
  }
  const stmts = done.map((rid) => env.DB.prepare('DELETE FROM items WHERE rowid = ?1').bind(rid));
  for (const id of gone) {
    stmts.push(env.DB.prepare('DELETE FROM items WHERE sub_id = ?1').bind(id));
    stmts.push(env.DB.prepare('DELETE FROM subs WHERE id = ?1').bind(id));
  }
  stmts.push(
    env.DB.prepare('DELETE FROM subs WHERE updated < ?1 AND id NOT IN (SELECT DISTINCT sub_id FROM items)').bind(now - 60 * 86400000),
  );
  await env.DB.batch(stmts);
}

export default {
  fetch: (request, env) => handle(request, env),
  scheduled: (_event, env, ctx) => ctx.waitUntil(deliver(env)),
};
