// @ts-check
// ---------- API ----------
function cookieValue(req, name) {
  const h = req.headers.get("cookie") || "";
  const m = h.match(new RegExp("(?:^|;\\s*)" + name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "=([^;]*)"));
  return m ? decodeURIComponent(m[1]) : "";
}
const SESSION_MS = 30 * 86400000; // تنتهي الجلسة بعد 30 يوماً من الخمول، وتتجدد 30 يوماً كاملة مع كل فتح للتطبيق
function sessionResponse(body, token) {
  const r = J(body);
  r.headers.set("set-cookie", "__Host-session=" + encodeURIComponent(token) + "; Path=/; Max-Age=2592000; Secure; HttpOnly; SameSite=Strict");
  return r;
}
function clearSessionResponse() {
  const r = J({ ok: true });
  r.headers.set("set-cookie", "__Host-session=; Path=/; Max-Age=0; Secure; HttpOnly; SameSite=Strict");
  return r;
}
async function audit(env, A, action, meta) {
  try { await fset(env, "audit", pid(), { by: A ? A.c : "system", role: A ? A.r : "system", action, meta: JSON.stringify(meta || {}).slice(0, 2000), at: Date.now() }); } catch (e) { console.error("audit", e.message); }
}

async function purgeExamData(env, examId, exam) {
  const removed = { sub: 0, obj: 0, pgi: 0, img: 0, r2: 0 };
  const subs = await fq(env, "sub", [["exam", examId]], 20000, false, ["pages"]);
  for (const s of subs) {
    for (const raw of (s.pages || [])) {
      const fid = String(raw).split("|")[0];
      if (fid.startsWith("f/")) { await fdel(env, "pgi", fid.slice(2)); removed.pgi++; }
      if (fid.startsWith("p/") && env.R2) { await env.R2.delete(fid); removed.r2++; }
    }
    await fdel(env, "sub", s.id); removed.sub++;
  }
  const objs = await fq(env, "obj", [["exam", examId]], 20000, false);
  for (const o of objs) { await fdel(env, "obj", o.id); removed.obj++; }
  for (const id of [...(exam.qimgs || []), ...(exam.aimgs || [])]) { await fdel(env, "img", id); removed.img++; }
  if (env.R2) {
    const pageKeys = await env.R2.list({ prefix: "p/" + examId + "/", limit: 1000 });
    const keys = (pageKeys.objects || []).map((o) => o.key);
    if (keys.length) { await env.R2.delete(keys); removed.r2 += keys.length; }
  }
  return removed;
}

