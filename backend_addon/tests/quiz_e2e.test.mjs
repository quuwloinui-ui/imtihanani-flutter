// مسار المسابقة كاملاً عبر الخادم الحقيقي (جلسة + أدوار + قاعدة بيانات) بدل اقتطاع الأكواد بتعبيرات نمطية.
import { test } from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker, call } from "./harness.mjs";

const quiz = (over = {}) => ({
  id: "q1", title: "T", start: Date.now() - 1000, mins: 10, ended: false,
  qs: [{ t: "a", opts: ["1", "2", "3"], ans: 1, pts: 10, exp: "because" }, { t: "b", opts: ["1", "2"], ans: 0, pts: 5 }],
  ...over,
});

test("الطالب: لا يرى الإجابات، يسلّم مرة واحدة فقط، والدرجة يحسبها الخادم", async () => {
  const w = await loadWorker();
  const { db, env } = makeApp();
  db.seed("qz", "q1", quiz());
  const list = await call(w, env, "student", "GET", "/api/quizzes");
  assert.equal(list.status, 200);
  const q = list.json.quizzes.find((x) => x.id === "q1");
  for (const x of q.qs) { assert.equal("ans" in x, false); assert.equal("exp" in x, false); }

  const first = await call(w, env, "student", "POST", "/api/quiz/submit", { id: "q1", answers: [1, 0], timeSec: 30, score: 999 });
  assert.equal(first.status, 200);
  assert.equal(first.json.score, 15, "الدرجة من الخادم وليس من العميل");

  const again = await call(w, env, "student", "POST", "/api/quiz/submit", { id: "q1", answers: [0, 1] });
  assert.equal(again.json.already, true);
  assert.equal(again.json.score, 15, "إعادة التسليم لا تغيّر الدرجة");
  assert.equal([...db.store.keys()].filter((k) => k.startsWith("qzs/")).length, 1);
});

test("المسابقة: لا تسليم قبل البدء ولا بعد الانتهاء، ولا مسابقة غير موجودة", async () => {
  const w = await loadWorker();
  const { db, env } = makeApp();
  db.seed("qz", "future", quiz({ id: "future", start: Date.now() + 3600000 }));
  db.seed("qz", "done", quiz({ id: "done", ended: true }));
  const sub = (id) => call(w, env, "student", "POST", "/api/quiz/submit", { id, answers: [1, 0] });
  assert.equal((await sub("future")).status, 403);
  assert.equal((await sub("done")).status, 403);
  assert.equal((await sub("nope")).status, 404);
});

test("المسابقة: طالبان مستقلان، والضيف ممنوع من التسليم", async () => {
  const w = await loadWorker();
  const { db, env } = makeApp();
  db.seed("qz", "q1", quiz());
  assert.equal((await call(w, env, "student", "POST", "/api/quiz/submit", { id: "q1", answers: [1, 0] })).json.score, 15);
  assert.equal((await call(w, env, "grader", "POST", "/api/quiz/submit", { id: "q1", answers: [0, 1] })).json.score, 0);
  assert.equal((await call(w, env, "guest", "POST", "/api/quiz/submit", { id: "q1", answers: [1, 0] })).status, 403);
});

test("Expired tournament summaries retain results and counts, details respect visibility", async () => {
  const w = await loadWorker();
  const {db,env} = makeApp();
  db.seed("qz","expired",quiz({id:"expired",start:Date.now()-86400000}));
  db.seed("qz","closed",quiz({id:"closed",ended:true}));
  db.seed("qz","future",quiz({id:"future",start:Date.now()+60000}));
  db.seed("qz","other",quiz({id:"other",gids:["other"]}));
  db.seed("qzs","expired_student1",{quiz:"expired",code:"student1",score:10});
  const get = (query="", role="student") => call(w,env,role,"GET","/api/quizzes"+query);
  const rows = (await get()).json.quizzes;
  assert.equal(rows.length,3);
  for (const row of rows) {
    assert.equal(row.questionCount,2);
    assert.equal(row.maxPoints,15);
    assert.deepEqual(row.qs,[]);
  }
  assert.equal(rows.find(q=>q.id==="expired").myScore,10);
  assert.equal((await get("?detail=other")).status,404);
  assert.equal((await get("?detail=future")).json.quizzes[0].qs.length,0);
  const detail = (await get("?detail=expired")).json.quizzes;
  assert.equal(detail.length,1);
  assert.equal(detail[0].qs.length,2);
  for(const q of detail[0].qs) for(const k of ["ans","exp","modelAnswer"]) assert.ok(!(k in q));
  assert.equal((await get("","admin")).json.quizzes.find(q=>q.id==="closed").qs[0].ans,1);
});
