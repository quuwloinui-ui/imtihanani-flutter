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
  return { exam: s.exam, code: s.code, name: s.name, n: pageList(s).length, pages: pageList(s).map(x=>staff||s.done||g?x:{...x,key:String(s.pages[x.i]).split("|")[3]||""}), done: !!s.done, doneAt: s.done ? Number(s.doneAt)||0 : 0, receipt:s.done ? s.receipt||"" : "", graded: g, scores: g ? s.scores || [] : [], total: g ? s.total || 0 : null, comment: g ? s.comment || "" : "", ann: g || staff ? s.ann || [] : [] };
}
// Only materialize the student membership fields needed to authorize the chat.
// In particular, an assistant assignment must never grant grader access.
function chatStudentAllowed(A, u, scope) {
  if (!u || u.role !== "student") return false;
  if (scope === null) return true;
  if (A.r === "grader") {
    if (u.grd && u.grd !== A.c) return false;
    // A legacy direct assignment is sufficient only for ungrouped students.
    // Never let an old grd value override a revoked group permission.
    if (!sg(u).length) return u.grd === A.c;
  }
  return hit(sg(u),scope);
}
async function canSee(env, A, code) {
  if (A.r === "student") return A.c === code;
  if (!STAFF.includes(A.r)) return false;
  const [student, scope] = await Promise.all([
    fget(env,"usr",code,["role","gid","gids","grd"]), examScope(env,A)
  ]);
  return chatStudentAllowed(A,student,scope);
}

// In low-traffic inboxes, checking the entire school on every poll is wasteful.
// For large inboxes use one projected roster query instead of hundreds of RPCs.
async function unreadCandidates(env, ids) {
  const fields = ["role","grd","gid","gids"];
  if (ids.length <= 2000) {
    const chunks = [];
    for (let i=0; i<ids.length; i+=500) {
      chunks.push(fbatchGet(env,"usr",ids.slice(i,i+500),fields,true,500));
    }
    return (await Promise.all(chunks)).flat();
  }
  return shareCurrentRead("roster:inbox",()=>fq(env,"usr",[["role","student"]],20000,false,fields));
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
async function roomAcc(env, A, room, actor = null) {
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
  if (A.r === "student") { const u = actor || await fget(env, "usr", A.c, ["gid","gids"]); return u && sg(u).includes(gid) ? { w: false } : null; }
  return STAFF.includes(A.r) && (await examScope(env,A)).includes(gid) ? { w: true } : null;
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

// A DM has two sides: the student and their authorized staff. Another staff
// member viewing a colleague's reply is not a receipt from the student.
function chatCanAcknowledge(A, room, m) {
  if (!m.c || m.c === A.c || m.room !== room || m.readEd === (m.ed || 0)) return false;
  if (room === "staff") return STAFF.includes(A.r);
  if (room.startsWith("g_")) return A.r === "student" || STAFF.includes(A.r);
  if (!room.startsWith("d_")) return false;
  return A.r === "student"
    ? A.c === room.slice(2) && STAFF.includes(m.r)
    : STAFF.includes(A.r) && m.r === "student" && m.c === room.slice(2);
}

// Only acknowledge exact, visible revisions. No reader names or timestamps.
// One projection and one conditional commit for all visible messages. An edit
// or deletion between the two cancels the batch, which the client may retry.
async function ackChatMessages(env, A, room, revisions) {
  const root = "projects/" + (await getToken(env)).project + "/databases/(default)/documents/msg/";
  const response = await F(env, "POST", ":batchGet", {
    documents: [...revisions.keys()].map(id => root + eid(id)),
    mask: { fieldPaths: ["room", "r", "c", "ed", "readEd"] }
  });
  if (!response.ok) return bad("تعذّر تحديث القراءة", 503);
  const writes = [];
  for (const row of await response.json()) {
    const m = toDoc(row.found);
    if (!m || !row.found.updateTime || !chatCanAcknowledge(A, room, m)) continue;
    const ed = m.ed || 0;
    if (revisions.get(m.id) !== ed) continue;
    writes.push({
      update: { name: row.found.name, fields: encF({readEd: ed}) },
      updateMask: {fieldPaths: ["readEd"]},
      currentDocument: { updateTime: row.found.updateTime }
    });
  }
  if (writes.length) {
    const result = await F(env, "POST", ":commit", {writes});
    if (!result.ok) return bad("تعذّر تحديث القراءة", 503);
    MEM.delete("chat:" + room);
    ERRU.delete("chat:" + room);
  }
  // Missing, self-authored and cross-room ids reveal no information.
  return J({ok: true});
}

function ownSubmissionRows(env, code) {
  return fq(env, "sub", [["code", code]], 500, false,
    ["exam", "code", "name", "pages", "done", "doneAt", "receipt", "graded", "scores", "total", "comment"]);
}
async function studentSubmissions(env, code, visible, rows, averages) {
  const ids = new Set(visible.map(e => e.id));
  const own = rows.filter(row => row.code === code && ids.has(row.exam));
  const avg = {};
  if (averages) {
    const done = new Set(own.filter(x=>x.graded).map(x=>x.exam));
    const pubs = visible.filter(x=>x.pub && done.has(x.id)).sort((a,b)=>b.start-a.start).slice(0,12);
    await Promise.allSettled(pubs.map(async x => {
      const value = await examAvg(env,x);
      if (value != null) avg[x.id]=value;
    }));
  }
  return {subs:own.map(x=>subView(x)),avg};
}
