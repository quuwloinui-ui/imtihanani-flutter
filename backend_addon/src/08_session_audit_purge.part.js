// @ts-check
// ---------- API ----------
function cookieValue(req, name) {
  const h = req.headers.get("cookie") || "";
  const m = h.match(new RegExp("(?:^|;\\s*)" + name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "=([^;]*)"));
  if (!m) return "";
  try { return decodeURIComponent(m[1]); } catch (_) { return ""; }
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
  try { await fset(env, "audit", pid(), { by: A ? A.c : "system", role: A ? A.r : "system", action, meta: JSON.stringify(meta || {}).slice(0, 2000), at: Date.now() }); } catch (e) { console.error("audit write failed"); }
}

async function purgeExamData(env, examId, exam) {
  exam = exam || {};
  const removed = { sub: 0, obj: 0, pgi: 0, img: 0, r2: 0 };
  const delBatch = [];
  const subs = await fq(env, "sub", [["exam", examId]], 20000, false, ["pages"]);
  for (const s of subs) {
    for (const raw of (s.pages || [])) {
      const fid = String(raw).split("|")[0];
      if (fid.startsWith("f/")) { delBatch.push((root) => ({ delete: root + "pgi/" + eid(fid.slice(2)) })); removed.pgi++; }
      if (fid.startsWith("p/") && env.R2) { await env.R2.delete(fid).catch(() => {}); removed.r2++; }
    }
    delBatch.push((root) => ({ delete: root + "sub/" + eid(s.id) })); removed.sub++;
  }
  const objs = await fq(env, "obj", [["exam", examId]], 20000, false);
  for (const o of objs) { delBatch.push((root) => ({ delete: root + "obj/" + eid(o.id) })); removed.obj++; }
  for (const id of [...(exam.qimgs || []), ...(exam.aimgs || [])]) { delBatch.push((root) => ({ delete: root + "img/" + eid(id) })); removed.img++; }
  for (let i = 0; i < delBatch.length; i += 400) {
    await fcommit(env, delBatch.slice(i, i + 400)).catch(() => {});
  }
  if (env.R2) {
    let cursor;
    do {
      const pageKeys = await env.R2.list({ prefix: "p/" + examId + "/", limit: 1000, cursor });
      const keys = (pageKeys.objects || []).map((o) => o.key);
      if (keys.length) { await env.R2.delete(keys); removed.r2 += keys.length; }
      cursor = pageKeys.truncated ? pageKeys.cursor : undefined;
    } while (cursor);
  }
  return removed;
}

