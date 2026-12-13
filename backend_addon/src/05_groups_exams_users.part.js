// @ts-check
// ---------- مجموعات متعددة / مدرس المجموعة ----------
const uniq = (a) => [...new Set((Array.isArray(a) ? a : []).filter(Boolean))];
const cleanG = (v) => uniq((Array.isArray(v) ? v : []).map((x) => lc(x))).slice(0, 40);
const sg = (u) => { const a = u && Array.isArray(u.gids) ? u.gids.filter(Boolean) : []; return a.length ? a : (u && u.gid ? [u.gid] : []); }; // مجموعات الطالب (يدعم الحقل القديم gid)
const hit = (a, b) => a.some((x) => b.includes(x));
const gNorm = (g) => ({ id: g.id, name: g.name, classId: g.classId || "", subjectId: g.subjectId || "", admins: uniq([...(Array.isArray(g.admins) ? g.admins : []), g.admin]), teachers: uniq(g.teachers), graders: uniq([...(Array.isArray(g.graders) ? g.graders : []), g.grader]), assts: uniq([...(Array.isArray(g.assts) ? g.assts : []), g.asst]) });
const gSave = (g) => ({ id: g.id, name: g.name, classId: g.classId || "", subjectId: g.subjectId || "", admins: g.admins || [], admin: (g.admins || [])[0] || "", teachers: g.teachers, graders: g.graders, assts: g.assts, grader: g.graders[0] || "", asst: g.assts[0] || "" });
const metaNorm = (x) => ({ id: x.id, name: String(x.name || "").trim().slice(0, 100), code: String(x.code || "").trim().slice(0, 30), active: x.active !== false, order: Number(x.order) || 0 });
async function classes(env) { return memo("classes", 30000, () => fq(env, "cl", null, 500).then((L) => L.map(metaNorm).sort((a, b) => a.order - b.order || a.name.localeCompare(b.name, "ar"))), true); }
async function subjects(env) { return memo("subjects", 30000, () => fq(env, "sb", null, 500).then((L) => L.map(metaNorm).sort((a, b) => a.order - b.order || a.name.localeCompare(b.name, "ar"))), true); }
async function metaExists(env, col, id) { return !id || !!(await fget(env, col, id, ["name"])); }
const exG = (e) => (Array.isArray(e.gids) ? e.gids.filter(Boolean) : []); // مجموعات الامتحان: فارغة = موحّد لكل المجموعات
const exFor = (e, gs) => { const x = exG(e); return !x.length || hit(x, gs); };
async function stuG(env, A) { const u = await memo("ug:" + A.c, 30000, () => fget(env, "usr", A.c)); return sg(u); }
// الامتحانات التي يراها هذا المستخدم: المدير/النائب كلها، والبقية الموحّدة + امتحانات مجموعاتهم
async function examsFor(env, A) {
  const L = await exams(env);
  if (ADM.includes(A.r)) return L;
  const gs = A.r === "student" ? await stuG(env, A) : await myGroupIds(env, A);
  return L.filter((e) => exFor(e, gs));
}
const examGet = async (env, A, id) => (await examsFor(env, A)).find((x) => x.id === id);
// المدرس يعدّل/يدير فقط الامتحانات الخاصة بمجموعاته (غير الموحدة)
async function canEditEx(env, A, ex) {
  if (ADM.includes(A.r)) return true;
  if (A.r !== "teacher" && A.r !== "group_admin") return false;
  const x = exG(ex), mine = await myGroupIds(env, A);
  return x.length > 0 && x.every((g) => mine.includes(g));
}
async function attachTo(env, gids, code, field) { // إضافة مستخدم (مدرس/مصحح/مساعد) لمجموعات
  const gl = await groups(env);
  for (const gid of gids) {
    const g = gl.find((x) => x.id === gid); if (!g) continue;
    const o = Object.assign({}, g, { [field]: uniq([...g[field], code]) });
    await fset(env, "gp", g.id, gSave(o));
  }
  bust("gps");
}

// ---------- exams ----------
async function exams(env) {
  return memo("exams", 10000, async () => (await fq(env, "exm", null, 500)).sort((a, b) => a.start - b.start));
}
const isOpen = (e, now) => !e.ended && now >= e.start && now <= e.start + e.mins * 60000 + GRACE;
function cleanExam(b, id) {
  const qs = (Array.isArray(b.qs) ? b.qs : []).slice(0, 60).map((q, i) => ({ n: String(q.n || "س" + (i + 1)).slice(0, 30), max: Math.max(0, Math.min(1000, Number(q.max) || 0)) }));
  return { id, gids: cleanG(b.gids), by: String(b.by || ""), title: String(b.title || "امتحان").slice(0, 120), start: Number(b.start) || Date.now(), mins: Math.max(1, Math.min(1440, Number(b.mins) || 60)), qs, ended: !!b.ended, pub: !!b.pub, qimgs: Array.isArray(b.qimgs) ? b.qimgs : [], aimgs: Array.isArray(b.aimgs) ? b.aimgs : [] };
}

// ---------- users ----------
const USEL = ["code", "name", "role", "grd", "gid", "gids", "prov", "pph", "sph", "tgid", "dev", "locked", "exp", "at"];
async function allStudents(env) { return memo("stu", 60000, () => fq(env, "usr", [["role", "student"]], 20000, false, USEL), true); }
async function groups(env) { return memo("gps", 30000, async () => (await fq(env, "gp", null, 300)).map(gNorm), true); }
async function myGroupIds(env, A) {
  const g = await groups(env);
  if (ADM.includes(A.r)) return g.map((x) => x.id);
  if (A.r === "teacher") return g.filter((x) => x.teachers.includes(A.c)).map((x) => x.id);
  if (A.r === "group_admin") return g.filter((x) => x.admins.includes(A.c)).map((x) => x.id);
  return g.filter((x) => x.graders.includes(A.c) || x.assts.includes(A.c)).map((x) => x.id);
}
async function usersOf(env, A, role) {
  if (role === "student") {
    if (ADM.includes(A.r)) return allStudents(env);
    return memo("stu:" + A.c, 30000, async () => { // يُشتق من قائمة الطلاب العامة المخزّنة بدل استعلامات خاصة بكل مصحح (كانت تكرر قراءة الأسماء)
      const ids = await myGroupIds(env, A);
      return (await allStudents(env)).filter((u) => hit(sg(u), ids) || (A.r === "grader" && u.grd === A.c));
    });
  }
  return memo("usr:" + role, 30000, () => fq(env, "usr", [["role", role]], 500), true);
}
const fullU = (u) => ({ code: u.id, name: u.name, role: u.role, own: u.own || "", grd: u.grd || "", gid: sg(u)[0] || "", gids: sg(u), prov: u.prov || "", pph: u.pph || "", sph: u.sph || "", tg: !!u.tgid, dev: !!u.dev, locked: isLocked(u), exp: Number(u.exp) || 0 });
async function syncMembershipBatch(env, entries, by) {
  const writes = [];
  for (const x of entries) {
    const b = new Set(sg({ gids: x.before })), n = new Set(sg({ gids: x.after }));
    for (const gid of n) if (!b.has(gid)) writes.push(wSet("mem", x.code + "__" + gid, { student: x.code, group: gid, at: Date.now(), by: by || "system" }));
    for (const gid of b) if (!n.has(gid)) writes.push((root) => ({ delete: root + "mem/" + eid(x.code + "__" + gid) }));
  }
  for (let i = 0; i < writes.length; i += 400) if (writes.slice(i, i + 400).length) await fcommit(env, writes.slice(i, i + 400));
}
async function syncMemberships(env, code, before, after, by) { return syncMembershipBatch(env, [{ code, before, after }], by); }
async function canGradeSubmission(env, A, exam, code) {
  if (A.r !== "grader") return false;
  const u = await fget(env, "usr", code); if (!u || u.role !== "student") return false;
  const ex = await examGet(env, A, exam); if (!ex) return false;
  if (u.grd === A.c) return true;
  const stuGroups = sg(u);
  const gs = exG(ex).length ? exG(ex).filter((g) => stuGroups.includes(g)) : stuGroups;
  const gl = await groups(env);
  for (const gid of gs) {
    const g = gl.find((x) => x.id === gid); if (!g || !g.graders.includes(A.c)) continue;
    const a = await fget(env, "asgn", gid + "__" + A.c, ["canGrade"]);
    if (!a || a.canGrade !== false) return true;
  }
  return false;
}
async function canMonitorSubmission(env, A, code) {
  if (A.r !== "assistant") return false;
  const u = await fget(env, "usr", code); if (!u) return false;
  const gl = await groups(env);
  for (const gid of sg(u)) {
    const g = gl.find((x) => x.id === gid); if (!g || !g.assts.includes(A.c)) continue;
    const a = await fget(env, "asgn", gid + "__" + A.c, ["canMonitor"]);
    if (!a || a.canMonitor !== false) return true;
  }
  return false;
}
async function monitorGroups(env, A, ex) {
  if (A.r !== "assistant") return new Set(exG(ex));
  const wanted = exG(ex), gl = await groups(env), out = new Set();
  for (const g of gl) {
    if (wanted.length && !wanted.includes(g.id)) continue;
    if (!g.assts.includes(A.c)) continue;
    const a = await fget(env, "asgn", g.id + "__" + A.c, ["canMonitor"]);
    if (!a || a.canMonitor !== false) out.add(g.id);
  }
  return out;
}
async function canMonitorExam(env, A, ex) {
  if (A.r !== "assistant") return true;
  return (await monitorGroups(env, A, ex)).size > 0;
}

