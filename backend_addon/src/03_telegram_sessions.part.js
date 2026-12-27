// @ts-check
// ---------- Telegram ----------
async function tg(env, method, body) {
  if (!cbCanRun("telegram")) {
    return new Response(JSON.stringify({ ok: false, description: "telegram circuit open" }), { status: 503, headers: { "content-type": "application/json" } });
  }
  const go = () => fetchWithTimeout("https://api.telegram.org/bot" + env.BOT_TOKEN + "/" + method, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body || {}) }, 8000);
  try {
    let r = await go();
    if (r.status === 429) { // حد تليكرام: ننتظر المدة التي يطلبها (حتى 5 ثوانٍ) ونعيد مرة واحدة
      let ra = 1; try { ra = Number((await r.clone().json()).parameters.retry_after) || 1; } catch (e) { /* ignore */ }
      await new Promise((s) => setTimeout(s, Math.min(ra, 5) * 1000 + Math.random() * 500));
      r = await go();
    }
    if (r.status >= 500) cbFailure("telegram", "HTTP " + r.status, 5, 30000);
    else cbSuccess("telegram");
    return r;
  } catch (e) {
    cbFailure("telegram", e && e.message, 5, 30000);
    throw e;
  }
}
async function botName(_env) {
  return "";
}

// ---------- sessions ----------
async function hkey(env) { return crypto.subtle.importKey("raw", new TextEncoder().encode(env.SESSION_SECRET), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]); }
async function mkToken(env, p) {
  const body = b64u(JSON.stringify(p));
  const sig = b64u(await crypto.subtle.sign("HMAC", await hkey(env), new TextEncoder().encode(body)));
  return body + "." + sig;
}
async function readToken(env, t) {
  if (!t || t.length > 8192 || !env.SESSION_SECRET) return null;
  const parts = String(t).split(".");
  if (parts.length !== 2) return null;
  const [body, sig] = parts;
  if (!body || !sig) return null;
  const ok = teq(b64u(await crypto.subtle.sign("HMAC", await hkey(env), new TextEncoder().encode(body))), sig);
  if (!ok) return null;
  try {
    const p = JSON.parse(unb64u(body));
    if (!p || typeof p.c !== "string" || typeof p.r !== "string" || typeof p.e !== "number") return null;
    return p.e > Date.now() ? p : null;
  } catch (e) { return null; }
}
let FRESH_AT = 0;
const IPR = new Map();
let rateNextSweep=0;
function ipRate(k,max,win){
  const now=Date.now();
  if(now>=rateNextSweep){
    rateNextSweep=now+30000;
    for(const [key,list] of IPR)if(!list.length||list.expires<=now)IPR.delete(key);
  }
  const a=(IPR.get(k)||[]).filter(t=>now-t<win);
  if(a.length>=max)return false;
  a.push(now);
  a.expires=now+win;
  IPR.set(k,a);
  return true;
}
// يُعيد الحصة المستهلكة في ipRate (يحذف آخر طابع زمني) عندما لا يُنجَز الطلب فعلياً.
function ipRateRefund(k) { const a = IPR.get(k); if (a && a.length) { a.pop(); IPR.set(k, a); } }
async function passVer(env, role) { const s = role === "owner" ? env.OWNER_PASS : env.ADMIN_PASS; const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(String(env.SESSION_SECRET) + "|" + role + "|" + s)); return [...new Uint8Array(d)].slice(0, 6).map((b) => b.toString(16).padStart(2, "0")).join(""); }
