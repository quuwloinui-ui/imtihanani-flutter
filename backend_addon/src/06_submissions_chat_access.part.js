// @ts-check
// ---------- subs ----------
const sid = (e, c) => e + "__" + c;
const pageList = (s) => {
  const seen = new Set(), out = [];
  (s.pages || []).forEach((p, i) => { const a = String(p).split("|"), at = Number(a[2]) || 0, k = a[3] || a[0]; if (seen.has(k)) return; seen.add(k); out.push({ i, at, v: Number(a[4]) || 0 }); });
  return out;
};
function subView(s, staff) {
  const g = !!s.graded;
  return { exam: s.exam, code: s.code, name: s.name, n: pageList(s).length, pages: pageList(s), done: !!s.done, graded: g, scores: g ? s.scores || [] : [], total: g ? s.total || 0 : null, comment: g ? s.comment || "" : "", ann: g || staff ? s.ann || [] : [] };
}
async function canSee(env, A, code) {
  if (A.r === "student") return A.c === code;
  if (A.r === "grader" || A.r === "assistant" || A.r === "teacher" || A.r === "group_admin") {
    const u = await fget(env, "usr", code); if (!u) return false;
    if (A.r === "assistant") return canMonitorSubmission(env, A, code);
    if (A.r === "grader" && u.grd === A.c) return true;
    return hit(sg(u), await myGroupIds(env, A));
  }
  return ADM.includes(A.r);
}
// صلاحية موحّدة للوصول إلى ورقة/صورة: يجب أن يملك المستخدم صلاحية الطالب والامتحان معاً.
async function canSeeSubmission(env, A, examId, code) {
  if (!code || !examId || String(examId).includes("__") || String(examId).includes("/")) return false;
  if (A.r === "student" && A.c !== code) return false;
  const [ex, u, gs] = await Promise.all([fget(env,"exm",examId), fget(env,"usr",code), examScope(env,A)]);
  return !!ex && inExamScope(A, ex, gs) && paperInScope(A, ex, u, gs);
}
const mayReadPaper = (env,A,e,c) => ["grader","student"].includes(A.r) && canSeeSubmission(env,A,e,c);
const pid = () => String(Date.now()).padStart(14, "0") + genCode(3);
const RX = ["lk", "hr", "lf", "an", "wo", "sd"]; // 👍 ❤️ 😂 😡 😮 😢
const nroom = (r) => { r = String(r || ""); return /^d_/.test(r) ? "d_" + lc(r.slice(2)) : r; };
// صلاحية الغرفة: null = ممنوع، وإلا { w: هل يستطيع الكتابة }.
//  staff: فريق العمل فقط | g_<مجموعة>: الطالب يقرأ فقط، والمصحح/المساعد/المدير يكتبون | d_<كود الطالب>: محادثة الطالب مع المصحح
async function roomAcc(env, A, room) {
  room = nroom(room);
  if (room === "staff") return STAFF.includes(A.r) ? { w: true } : null;
  if (/^d_/.test(room)) {
    const c = room.slice(2); if (!c) return null;
    if (A.r === "student") return A.c === c ? { w: true } : null;
    return (await canSee(env, A, c)) ? { w: true } : null;
  }
  if (!/^g_/.test(room)) return null;
  const gid = room.slice(2);
  if (ADM.includes(A.r)) return { w: true };
  if (A.r === "student") { const u = await fget(env, "usr", A.c); return u && sg(u).includes(gid) ? { w: false } : null; }
  return (await myGroupIds(env, A)).includes(gid) ? { w: true } : null;
}
const roomOK = async (env, A, room) => !!(await roomAcc(env, A, room));
// تحديث وثيقة موجودة فقط (لا تُنشأ من جديد إن حُذفت) مع تحويلات مصفوفات ذرّية اختيارية
const wUpd = (col, id, obj, tr) => (root) => ({ update: { name: root + col + "/" + eid(id), fields: encF(obj) }, updateMask: { fieldPaths: Object.keys(obj) }, currentDocument: { exists: true }, ...(tr ? { updateTransforms: tr } : {}) });
async function notifyGrade(env, u, ex, total, scores, comment) {
  if (!u || !u.tgid) return false;
  const max = ex.qs.reduce((a, q) => a + q.max, 0);
  let t = "📊 تم تصحيح امتحانك: " + ex.title + "\n\n🏷 الدرجة: " + total + " / " + max + "\n";
  t += ex.qs.map((q, i) => "• " + q.n + ": " + scores[i] + " / " + q.max).join("\n");
  if (comment) t += "\n\n📝 ملاحظة المصحح: " + comment;
  return false;
}



function paperRevision(sub) {
  if(!sub) return "";
  const pages = pageList(sub).map(p=>[p.at,p.v]);
  return JSON.stringify([sub.gradeVersion || sub.gradedAt || 0,!!sub.done,pages]);
}
