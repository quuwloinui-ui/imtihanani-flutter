// مصفوفة صلاحيات: يشغّل الخادم الحقيقي بكل الأدوار ويتأكد أن كل مسار حساس مغلق أمام من لا يملكه.
import { test } from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker, call } from "./harness.mjs";

const worker = await loadWorker();
const FULL = ["owner", "admin"];
const ADM = ["owner", "admin", "deputy"];
const MGR = ["owner", "admin", "deputy", "group_admin", "teacher"];
const STAFF = [...MGR, "assistant", "grader"];
const ALL = ["guest", "student", "grader", "assistant", "teacher", "group_admin", "deputy", "admin", "owner"];

// [method, path, الأدوار المسموح لها]. أي دور خارج القائمة يجب ألا ينجح.
const MATRIX = [
  ["GET", "/api/users", STAFF],
  ["GET", "/api/groups", STAFF],
  ["GET", "/api/assignments", STAFF],
  ["GET", "/api/stats?exam=e1", STAFF],
  ["GET", "/api/subs?exam=e1", STAFF],
  ["POST", "/api/user", MGR],
  ["POST", "/api/user/edit", MGR],
  ["POST", "/api/user/groups", MGR],
  ["POST", "/api/users/bulk", MGR],
  ["POST", "/api/user/del", FULL],
  ["POST", "/api/group", MGR],
  ["POST", "/api/group/del", FULL],
  ["POST", "/api/assignment", MGR],
  ["POST", "/api/assign/auto", ADM],
  ["POST", "/api/class", ADM],
  ["POST", "/api/class/del", FULL],
  ["POST", "/api/subject", ADM],
  ["POST", "/api/subject/del", FULL],
  ["POST", "/api/news/add", ADM],
  ["POST", "/api/news/del", FULL],
  ["POST", "/api/exam", MGR],
  ["POST", "/api/exam/del", [...FULL, "teacher"]],
  ["POST", "/api/exam/end", [...MGR, "assistant"]],
  ["POST", "/api/exam/pub", [...MGR, "assistant"]],
  ["POST", "/api/imgup", MGR],
  ["POST", "/api/imgdel", MGR],
  ["POST", "/api/wipe", FULL],
  ["GET", "/api/monthly", FULL],
  ["POST", "/api/quiz", MGR],
  ["POST", "/api/bank/add", MGR],
  ["POST", "/api/quiz/generate-from-booklet", MGR],
  ["POST", "/api/student/find", MGR],
  ["GET", "/api/subscription/requests", ADM],
  ["POST", "/api/subscription/activate", ADM],
  ["POST", "/api/grade", ["grader"]],
  ["POST", "/api/sendimg", ["grader"]],
  ["POST", "/api/finish", ["student"]],
  ["POST", "/api/obj", ["student"]],
  ["POST", "/api/upload", ["student"]],
  ["POST", "/api/replace", ["student"]],
];

// نعتبر النجاح 2xx فقط؛ الأدوار المسموحة قد ترجع 400/404 لأن الجسم فارغ وهذا مقبول.
// المسار "وصل للمعالج" إذا لم يسقط في حاجز الدور (404 غير موجود) ولا حاجز الطريقة (405) ولا الجلسة (401 انتهت الجلسة).
// ردود 403/401 المرتبطة بقواعد العمل (المجموعة، إعادة إدخال كلمة المرور، انتهاء الامتحان) تعني أن الدور مقبول.
// مسارات تقرأ سجلاً محدداً: 404 "غير موجود" منها يعني أن المعالج اشتغل لأن السجل غير مُنشأ في قاعدة الاختبار.
const RECORD_LOOKUP = ["/api/stats", "/api/subs", "/api/user/edit", "/api/imgdel"];
const reachedHandler = (r, path = "") => RECORD_LOOKUP.some((x) => path.startsWith(x)) ? r.status !== 405 && r.status !== 401 : !(r.status === 405 || (r.status === 404 && r.json && r.json.error === "غير موجود") || (r.status === 401 && r.json && r.json.error === "انتهت الجلسة"));

test("كل مسار حساس مغلق أمام الأدوار غير المصرّح لها (403/401/404 وليس 2xx)", async () => {
  const { env } = makeApp();
  const leaks = [];
  for (const [method, path, roles] of MATRIX) {
    for (const role of ALL.filter((r) => !roles.includes(r))) {
      const r = await call(worker, env, role, method, path, method === "POST" ? {} : undefined);
      if (r.status >= 200 && r.status < 300) leaks.push(`${role} ${method} ${path} -> ${r.status}`);
    }
  }
  assert.deepEqual(leaks, []);
});

test("الأدوار المسموح لها لا تُحجب بـ 401/403 (لا إغلاق زائد)", async () => {
  const { env } = makeApp();
  const wrongly = [];
  for (const [method, path, roles] of MATRIX) {
    for (const role of roles) {
      const r = await call(worker, env, role, method, path, method === "POST" ? {} : undefined);
      if (!reachedHandler(r, path)) wrongly.push(`${role} ${method} ${path} -> ${r.status}`);
    }
  }
  assert.deepEqual(wrongly, []);
});

test("بدون جلسة أو بجلسة مزوّرة: كل مسارات /api المحمية ترجع 401", async () => {
  const { env } = makeApp();
  for (const [method, path] of MATRIX) {
    const r = await call(worker, env, null, method, path, method === "POST" ? {} : undefined);
    assert.equal(r.status, 401, `${method} ${path}`);
  }
  const forged = new Request("https://app.test/api/users", { headers: { cookie: "__Host-session=" + encodeURIComponent("eyJyIjoib3duZXIifQ.AAAA") } });
  assert.equal((await worker.fetch(forged, env)).status, 401);
});

test("الضيف لا يصل لغير قائمة المسارات المسموحة", async () => {
  const { env } = makeApp();
  for (const p of ["/api/exams", "/api/my", "/api/chat", "/api/rank?exam=e1", "/api/quizzes", "/api/friends", "/api/news"]) {
    const r = await call(worker, env, "guest", "GET", p);
    assert.equal(r.status, 403, p);
  }
});

test("الجلسات منتهية الصلاحية أو لحساب مقفل أو بدور مغيّر مرفوضة", async () => {
  const worker = await loadWorker(); // نسخة جديدة حتى لا يؤثر كاش الحساب (30 ثانية) من الاختبارات السابقة
  const { db, env } = makeApp();
  db.store.set("usr/student1", { ...db.store.get("usr/student1"), locked: true });
  assert.equal((await call(worker, env, "student", "GET", "/api/exams")).status, 401);
  db.store.set("usr/teacher1", { ...db.store.get("usr/teacher1"), role: "student" });
  assert.equal((await call(worker, env, "teacher", "GET", "/api/users")).status, 401);
});

test("الطالب لا يرى ملفات طالب آخر ولا يعدّل مسارات الإدارة بطرق GET", async () => {
  const { db, env } = makeApp();
  db.seed("exm", "e1", { id: "e1", title: "E", start: Date.now() - 1e6, mins: 10, ended: true, pub: true, subj: "s", cls: "c", pages: [] });
  db.seed("sub", "e1_student2", { id: "e1_student2", exam: "e1", code: "student2", pages: ["f/x"], done: true, graded: true, scores: [9], total: 9 });
  const r = await call(worker, env, "student", "GET", "/api/sub?exam=e1&code=student2");
  assert.equal(JSON.stringify(r.json || {}).includes("student2") && JSON.stringify(r.json).includes("f/x"), false, "تسريب صفحات طالب آخر");
  for (const p of ["/api/exam", "/api/user"]) {
    const x = await call(worker, env, "teacher", "GET", p);
    assert.equal(x.status, 405, p);
  }
  const w = await call(worker, env, "owner", "GET", "/api/wipe");
  assert.ok(w.status >= 400, "wipe عبر GET يجب ألا ينجح");
});

test("مسارات الصيانة تتطلب مفتاح الإدارة", async () => {
  const { env } = makeApp();
  for (const p of ["/api/health", "/api/cron", "/api/setup"]) {
    const r = await worker.fetch(new Request("https://app.test" + p, { headers: { "CF-Connecting-IP": "9.9.9.9" } }), env);
    assert.equal(r.status, 403, p);
  }
  const bad = await worker.fetch(new Request("https://app.test/webhook", { method: "POST", body: "{}" }), env);
  assert.equal(bad.status, 403);
});

test("/api/client-log: بدون جلسة، محدود المعدل والطريقة، ولا يسرّب شيئاً", async () => {
  const { env } = makeApp();
  const w = await loadWorker();
  const logs = []; const orig = console.error; console.error = (...a) => logs.push(a.join(" "));
  try {
    const post = (ip, body) => w.fetch(new Request("https://app.test/api/client-log", { method: "POST", headers: { "CF-Connecting-IP": ip, "content-type": "application/json" }, body: JSON.stringify(body) }), env);
    const ok = await post("7.7.7.7", { where: "flutter", error: "boom\nINJECT", stack: "x".repeat(5000) });
    assert.equal(ok.status, 200);
    const line = logs.find((l) => l.startsWith("client-error"));
    assert.ok(line && !line.includes("\n") && line.length < 2200);
    const get = await w.fetch(new Request("https://app.test/api/client-log", { headers: { "CF-Connecting-IP": "7.7.7.8" } }), env);
    assert.equal(get.status, 405);
    let last; for (let i = 0; i < 25; i++) last = await post("7.7.7.9", { where: "x" });
    assert.equal(last.status, 429);
  } finally { console.error = orig; }
});

test("جسم الطلب: مصفوفة/نص/تداخل مفرط مرفوض مركزياً (400) حتى للمدير", async () => {
  const { env } = makeApp();
  const w = await loadWorker();
  const send = async (raw) => {
    const mk = (await import("./harness.mjs")).mkToken;
    const tok = mk({ r: "teacher", n: "t", c: "teacher1", e: Date.now() + 3600000 });
    return w.fetch(new Request("https://app.test/api/exam", { method: "POST", headers: { cookie: "__Host-session=" + encodeURIComponent(tok), "content-type": "application/json", "CF-Connecting-IP": "2.2.2.2" }, body: raw }), env);
  };
  assert.equal((await send("[1,2,3]")).status, 400);
  assert.equal((await send('"x"')).status, 400);
  assert.equal((await send("null")).status, 400);
  let deep = "1"; for (let i = 0; i < 20; i++) deep = '{"a":' + deep + "}";
  assert.equal((await send(deep)).status, 400);
  const okBody = await send("{}"); // الجسم الصالح يصل للمعالج ويُرفض بقاعدة عمل (مجموعة) لا بفحص الشكل
  assert.notEqual(okBody.json && okBody.json.error, "جسم الطلب غير صالح");
});

test("/api/wipe: القفل الدائم في Firestore يصمد حتى لو اختفت ذاكرة الخادم", async () => {
  const { db, env } = makeApp();
  const call2 = async (worker) => call(worker, env, "owner", "POST", "/api/wipe", { code: "owner", pw: "wrong" });
  let w = await loadWorker();
  for (let i = 0; i < 5; i++) assert.equal((await call2(w)).status, 401);
  w = await loadWorker(); // نسخة خادم جديدة = ذاكرة فارغة
  assert.equal((await call2(w)).status, 429);
  assert.ok([...db.store.keys()].some((k) => k.startsWith("rl/")));
});


test("عزل الطلاب: الطالب لا يقرأ تسليمات أو صور طالب آخر عبر /api/sub و/api/img", async () => {
  const { db, env } = makeApp();
  const w = await loadWorker();
  db.seed("usr", "s1", { role: "student", name: "S1", gids: ["g1"], trialEnd: Date.now() + 3600000 });
  db.seed("usr", "s2", { role: "student", name: "S2", gids: ["g1"], trialEnd: Date.now() + 3600000 });
  db.seed("exm", "ex1", { title: "E1", gids: ["g1"], start: Date.now() - 10000, mins: 60, qs: [] });
  db.seed("sub", "ex1_s2", { exam: "ex1", code: "s2", imgs: ["img2"], graded: true });
  db.seed("img", "img2", { exam: "ex1", kind: "s", code: "s2", d: "AAAA" });

  const rSub = await call(w, env, "student", "GET", "/api/sub?exam=ex1&code=s2", null, { code: "s1" });
  assert.equal(rSub.status, 403);
  const rImg = await call(w, env, "student", "GET", "/api/img?id=img2", null, { code: "s1" });
  assert.equal(rImg.status, 403);
});

test("عزل الدردشة: الطالب لا يقرأ رسائل دردشة طالب آخر", async () => {
  const { db, env } = makeApp();
  const w = await loadWorker();
  db.seed("usr", "s1", { role: "student", name: "S1", gids: ["g1"], trialEnd: Date.now() + 3600000 });
  db.seed("usr", "s2", { role: "student", name: "S2", gids: ["g1"], trialEnd: Date.now() + 3600000 });
  db.seed("cht", "ch_s2", { stu: "s2", by: "s2", r: "student", txt: "خاص", at: Date.now() });

  const rChat = await call(w, env, "student", "GET", "/api/chat?stu=s2", null, { code: "s1" });
  assert.equal(rChat.status, 403);
});

test("عزل المدرس: لا يعدّل أو ينهي امتحان مجموعة لا ينتمي إليها", async () => {
  const { db, env } = makeApp();
  const w = await loadWorker();
  db.seed("usr", "t1", { role: "teacher", name: "T1" });
  db.seed("gp", "g1", { name: "G1", teachers: ["t1"], graders: [], assts: [] });
  db.seed("gp", "g2", { name: "G2", teachers: ["t2"], graders: [], assts: [] });
  db.seed("exm", "ex_g2", { title: "E2", gids: ["g2"], start: Date.now(), mins: 60, qs: [] });

  const rEnd = await call(w, env, "teacher", "POST", "/api/exam/end", { id: "ex_g2" }, { code: "t1" });
  assert.ok([403, 404].includes(rEnd.status));
});

test("حذف الحساب الذاتي /api/account/delete: يحذف حساب الطالب وينهي الجلسة", async () => {
  const { db, env } = makeApp();
  const w = await loadWorker();
  db.seed("usr", "s1", { role: "student", name: "S1", gids: [], trialEnd: Date.now() + 3600000 });

  const res = await call(w, env, "student", "POST", "/api/account/delete", {}, { code: "s1" });
  assert.equal(res.status, 200);
  assert.equal(db.store.has("usr/s1"), false);
});

test("قفل التجربة بعد 3 ساعات: يمنع الميزات ويسمح بحالة الاشتراك وحذف الحساب", async () => {
  const { db, env } = makeApp();
  const w = await loadWorker();
  db.seed("usr", "s1", { role: "student", name: "S1", gids: [], trialEnd: Date.now() - 1000, subEnd: 0 });

  const rExams = await call(w, env, "student", "GET", "/api/exams", null, { code: "s1" });
  assert.equal(rExams.status, 403);
  const rStatus = await call(w, env, "student", "GET", "/api/subscription/status", null, { code: "s1" });
  assert.equal(rStatus.status, 200);
});

