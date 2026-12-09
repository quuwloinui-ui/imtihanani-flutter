// @ts-check
// ---------- ranking / stats / prefs / objections / reminders ----------
const rankList = (env, e) => memo("rank:" + e, 30000, async () => (await fq(env, "sub", [["exam", e], ["graded", true]], 20000, false, ["code", "name", "total", "graded"])).filter((s) => s.graded).sort((a, b) => b.total - a.total));
const r1 = (x) => Math.round(x * 10) / 10;
const AVGP = new Map();
async function examAvg(env, x) {      // متوسط الامتحان: يُحسب مرة واحدة ويُحفظ في وثيقة الامتحان
  if (typeof x.avg === "number") return x.avg;
  if (AVGP.has(x.id)) return AVGP.get(x.id);
  const p = (async () => { const R = await rankList(env, x.id); if (!R.length) return null; const v = r1(R.reduce((a, b) => a + b.total, 0) / R.length); try { await fupd(env, "exm", x.id, { avg: v }); bust("exams"); } catch (e) { /* اختياري */ } return v; })();
  AVGP.set(x.id, p); p.then(() => setTimeout(() => AVGP.delete(x.id), 120000), () => AVGP.delete(x.id));
  return p;
}
const HEX = /^#[0-9a-fA-F]{6}$/;
async function examStats(env, A, e) {
  const ex = await examGet(env, A, e);
  if (!ex) return null;
  const [stu0, subs, gl] = await Promise.all([usersOf(env, A, "student"), fq(env, "sub", [["exam", e]], 20000, false, ["code", "pages", "done", "doneAt", "graded", "scores", "total"]), groups(env)]);
  const stu = stu0.filter((u) => exFor(ex, sg(u))); // فقط الطلاب المشمولون بالامتحان
  const m = new Map(subs.map((x) => [x.code, x])), max = ex.qs.reduce((a, q) => a + q.max, 0);
  const gn = new Map(gl.map((g) => [g.id, g.name]));
  const rows = stu.map((u) => { const x = m.get(u.id); const n = x ? pageList(x).length : 0; return { code: u.id, name: u.name, group: sg(u).map((g) => gn.get(g)).filter(Boolean).join("، "), gid: sg(u)[0] || "", gids: sg(u), prov: u.prov || "", n, done: !!(x && x.done), graded: !!(x && x.graded), scores: x && x.graded ? x.scores || [] : [], total: x && x.graded ? x.total || 0 : null }; });
  const G = rows.filter((r) => r.graded), tot = G.map((r) => r.total);
  const avg = G.length ? r1(tot.reduce((a, b) => a + b, 0) / G.length) : 0;
  const qs = ex.qs.map((q, i) => { const v = G.map((r) => Number(r.scores[i]) || 0); return { n: q.n, max: q.max, avg: v.length ? r1(v.reduce((a, b) => a + b, 0) / v.length) : 0 }; });
  const pc = (r) => (max ? (r.total / max) * 100 : 0), dist = [0, 0, 0, 0];
  G.forEach((r) => { const x = pc(r); dist[x < 50 ? 0 : x < 65 ? 1 : x < 80 ? 2 : 3]++; });
  const byG = {}; G.forEach((r) => { const xg = exG(ex), rel = xg.length ? r.gids.filter((g) => xg.includes(g)) : r.gids; (rel.length ? rel : ["-"]).forEach((k) => { (byG[k] = byG[k] || []).push(r.total); }); });
  const groups2 = Object.keys(byG).map((k) => ({ name: k === "-" ? "بدون مجموعة" : gn.get(k) || k, n: byG[k].length, avg: r1(byG[k].reduce((a, b) => a + b, 0) / byG[k].length) }));
  return { exam: { id: ex.id, title: ex.title, start: ex.start, qs: ex.qs, max }, total: rows.length, submitted: rows.filter((r) => r.n > 0).length, none: rows.filter((r) => r.n === 0).length, graded: G.length, pending: rows.filter((r) => r.n > 0 && !r.graded).length, avg, hi: G.length ? Math.max(...tot) : 0, lo: G.length ? Math.min(...tot) : 0, dist, qs, groups: groups2, rows };
}
async function prefsGet(env, c) { const d = await fget(env, "prf", c); return d ? { thm: d.thm || "", thc: d.thc || "", ink: d.ink || "", qc: Array.isArray(d.qc) ? d.qc : [] } : null; }
function prefsClean(b) {
  const o = {};
  if ("thm" in b) o.thm = b.thm === "light" || b.thm === "dark" ? b.thm : "";
  if ("thc" in b) o.thc = HEX.test(b.thc || "") ? String(b.thc).toLowerCase() : "";
  if ("ink" in b) o.ink = HEX.test(b.ink || "") ? String(b.ink).toLowerCase() : "";
  if ("qc" in b) o.qc = (Array.isArray(b.qc) ? b.qc : []).map((x) => String(x || "").trim().slice(0, 80)).filter(Boolean).slice(0, 12);
  return o;
}
const objView = (o) => (o ? { q: o.q == null ? -1 : o.q, text: o.text || "", status: o.status || "open", reply: o.reply || "", at: o.at || 0, n: o.n || 1 } : null);
async function say(env, u, t) { if (!u || !u.tgid) return false; try { return (await tg(env, "sendMessage", { chat_id: u.tgid, text: t })).ok; } catch (e) { return false; } }
const fmtT = (t) => { try { return new Date(t).toLocaleTimeString("ar-IQ", { timeZone: "Asia/Baghdad", hour: "2-digit", minute: "2-digit" }); } catch (e) { return ""; } };
async function reminders(env) {
  const now = Date.now(), M = 60000;
  const L = (await fq(env, "exm", null, 500)).filter((e) => !e.ended);
  /** @type {Array<[any, string]>} */
  const cand = [];
  for (const e of L) {
    const toS = e.start - now, toE = e.start + e.mins * M - now;
    if (toS > 15 * M && toS <= 60 * M) cand.push([e, "h1"]);
    else if (toS > 0 && toS <= 15 * M) cand.push([e, "m15"]);
    if (now >= e.start && toE > 0 && toE <= 10 * M) cand.push([e, "e10"]);
  }
  /** @type {Array<[any, string, any]>} */
  const todo = [];
  for (const [e, k] of cand) { const d = await fget(env, "rem", e.id + "_" + k); if (!(d && d.fin)) todo.push([e, k, d]); }
  if (!todo.length) return { sent: 0, exams: L.length };
  const stu = (await allStudents(env)).filter((u) => u.tgid && !isLocked(u)).sort((a, b) => (a.id < b.id ? -1 : 1));
  let left = 30, sent = 0; const log = [];
  for (const [e, k, d] of todo) {
    if (left <= 0) break;
    const id = e.id + "_" + k;
    let list = stu.filter((u) => exFor(e, sg(u)));
    if (k === "e10") { const subs = await fq(env, "sub", [["exam", e.id]], 20000, false, ["code", "done"]); const dn = new Set(subs.filter((x) => x.done).map((x) => x.code)); list = list.filter((u) => !dn.has(u.id)); }
    const i = d ? d.i || 0 : 0, part = list.slice(i, i + left);
    if (!part.length) { await fset(env, "rem", id, { i, fin: true, t: now }); continue; }
    const mins = Math.max(1, Math.round((k === "e10" ? e.start + e.mins * M - now : e.start - now) / M));
    const text = k === "e10"
      ? "⌛ بقي " + mins + " دقائق على انتهاء امتحان «" + e.title + "».\nارفع صفحاتك المتبقية الآن من داخل المنصة، ثم اضغط «إنهاء التسليم»."
      : "⏰ تذكير: امتحان «" + e.title + "» يبدأ بعد " + mins + " دقيقة" + (fmtT(e.start) ? " (الساعة " + fmtT(e.start) + ")" : "") + ".\nجهّز أوراقك وقلمك، وارفع صور إجاباتك من داخل المنصة أثناء الامتحان.";
    await Promise.all(part.map((u) => say(env, u, text)));
    left -= part.length; sent += part.length;
    await fset(env, "rem", id, { i: i + part.length, fin: i + part.length >= list.length, t: now });
    log.push({ exam: e.title, kind: k, sent: part.length, done: i + part.length >= list.length });
  }
  return { sent, log };
}

