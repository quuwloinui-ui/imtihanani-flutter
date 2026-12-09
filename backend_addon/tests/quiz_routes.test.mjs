// تشغيل: node --test backend_addon/tests/
// يختبر كود المسارات الحقيقي المقتطع من _worker.js مع قاعدة بيانات وهمية في الذاكرة.
import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const src = fs.readFileSync(path.join(here, "..", "_worker.js"), "utf8");
const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;

const helperSrc = src.slice(src.indexOf("// ===== دوال مساعدة للمسابقات"));
// تُقيَّم مرة واحدة كما في الخادم الحقيقي (QLOCK مشترك على مستوى الملف)
const H = new Function(helperSrc + "\nreturn { QLOCK, sameCode, quizEndMs, cleanAnswers, scoreQuiz, publicQuiz };")();
function block(route) {
  const re = new RegExp('^if \\(p === "' + route.replace(/[/]/g, "\\/") + '"[^\\n]*\\{\\n[\\s\\S]*?^\\}\\n', "m");
  const m = src.match(re);
  assert.ok(m, "route block not found: " + route);
  return m[0];
}
const MGR = ["owner", "admin", "deputy", "group_admin", "teacher"];

function makeEnv() {
  const db = new Map();
  const key = (c, i) => c + "/" + i;
  const ctx = {
    db, MGR,
    env: {},
    memo: async (_k, _t, fn) => fn(),
    bust() {},
    genCode: (() => { let n = 0; return () => "id" + ++n; })(),
    ipRate: () => true,
    J: (o) => ({ status: 200, body: o }),
    bad: (m, s = 400) => ({ status: s, error: m }),
    fget: async (_e, c, i) => (db.has(key(c, i)) ? structuredClone(db.get(key(c, i))) : null),
    fset: async (_e, c, i, o) => { db.set(key(c, i), structuredClone(o)); },
    fupd: async (_e, c, i, o) => { db.set(key(c, i), { ...(db.get(key(c, i)) || {}), ...structuredClone(o) }); },
    fcreate: async (_e, c, i, o) => { if (db.has(key(c, i))) return false; db.set(key(c, i), structuredClone(o)); return true; },
    fq: async (_e, c, where = []) =>
      [...db.entries()].filter(([k]) => k.startsWith(c + "/"))
        .map(([, v]) => structuredClone(v))
        .filter((d) => where.every(([f, v]) => d[f] === v)),
  };
  return ctx;
}

// يبني دالة تنفذ مسار واحداً ويعيد استجابته
const bankHelperStart = src.indexOf("// دالة مساعدة: خلط مصفوفة عشوائياً");
const bankHelperSrc = bankHelperStart >= 0 ? src.slice(bankHelperStart) : "";
function runner(ctx, route) {
  const fn = new AsyncFunction(
    "ctx",
    "const {p,req,url,body,A,env,memo,bust,genCode,ipRate,J,bad,fget,fset,fupd,fcreate,fq,MGR,QLOCK,sameCode,quizEndMs,cleanAnswers,scoreQuiz,publicQuiz} = ctx;\n" +
      bankHelperSrc + "\n" +
      block(route) + "\nreturn null;"
  );
  return (over) => fn({ ...ctx, ...H, req: { method: "POST" }, url: new URL("https://x/y"), body: {}, p: route, ...over });
}

const student = (c) => ({ c, r: "student", n: c });
const quizDoc = (over = {}) => ({
  id: "q1", title: "T", start: Date.now() - 1000, mins: 10, ended: false,
  qs: [
    { t: "a", opts: ["1", "2", "3"], ans: 1, pts: 10, exp: "because" },
    { t: "b", opts: ["1", "2"], ans: 0, pts: 5 },
  ],
  ...over,
});
const seedQuiz = (ctx, over) => ctx.db.set("qz/q1", quizDoc(over));

test("/api/quizzes: students never receive answers; questions hidden before start; managers see all", async () => {
  const ctx = makeEnv();
  seedQuiz(ctx);
  ctx.db.set("qz/q2", quizDoc({ id: "q2", start: Date.now() + 3600000 }));
  const run = runner(ctx, "/api/quizzes");
  const s = (await run({ A: student("s1"), req: { method: "GET" } })).body.quizzes;
  const open = s.find((q) => q.id === "q1");
  assert.equal(open.qs.length, 2);
  for (const q of open.qs) { assert.equal("ans" in q, false); assert.equal("exp" in q, false); }
  assert.equal(s.find((q) => q.id === "q2").qs.length, 0);
  const m = (await run({ A: { c: "t1", r: "teacher" }, req: { method: "GET" } })).body.quizzes;
  assert.equal(m.find((q) => q.id === "q1").qs[0].ans, 1);
});

test("/api/quiz/submit: server-side scoring, one attempt, sanitised answers", async () => {
  const ctx = makeEnv(); seedQuiz(ctx);
  const run = runner(ctx, "/api/quiz/submit");
  const r1 = await run({ A: student("s1"), body: { id: "q1", answers: [1, 0], timeSec: 30 } });
  assert.equal(r1.body.score, 15);
  assert.deepEqual(r1.body.review.map((x) => x.ok), [true, true]);
  const r2 = await run({ A: student("s1"), body: { id: "q1", answers: [0, 1], timeSec: 5 } });
  assert.equal(r2.body.already, true);
  assert.equal(r2.body.score, 15, "second attempt must not change score");
  const bad = await run({ A: student("s2"), body: { id: "q1", answers: ["1", 99, null], timeSec: -5 } });
  assert.equal(bad.body.score, 0);
  assert.equal(ctx.db.get("qzs/q1_s2").timeSec, 0);
});

test("/api/quiz/submit: rejects before start, after end, ended quizzes, unknown quiz", async () => {
  const ctx = makeEnv();
  const run = runner(ctx, "/api/quiz/submit");
  seedQuiz(ctx, { start: Date.now() + 600000 });
  assert.equal((await run({ A: student("s1"), body: { id: "q1", answers: [] } })).status, 403);
  seedQuiz(ctx, { start: Date.now() - 3600000 });
  assert.equal((await run({ A: student("s1"), body: { id: "q1", answers: [] } })).status, 403);
  seedQuiz(ctx, { ended: true });
  assert.equal((await run({ A: student("s1"), body: { id: "q1", answers: [] } })).status, 403);
  assert.equal((await run({ A: student("s1"), body: { id: "nope", answers: [] } })).status, 404);
});

test("/api/challenge/create: no self-challenge, friend must exist, quiz must have started", async () => {
  const ctx = makeEnv(); seedQuiz(ctx);
  ctx.db.set("usr/f1", { name: "Friend", role: "student" });
  ctx.db.set("usr/s1", { name: "Me", role: "student" });
  const run = runner(ctx, "/api/challenge/create");
  assert.equal((await run({ A: student("s1"), body: { toCode: "S1", quizId: "q1" } })).status, 400);
  assert.equal((await run({ A: student("s1"), body: { toCode: "ghost", quizId: "q1" } })).status, 404);
  const ok = await run({ A: student("s1"), body: { toCode: "f1", quizId: "q1" } });
  assert.equal(ok.status, 200);
  seedQuiz(ctx, { start: Date.now() + 600000 });
  assert.equal((await run({ A: student("s1"), body: { toCode: "f1", quizId: "q1" } })).status, 403);
});

test("/api/challenge/submit: members only, once each, winner decided server-side", async () => {
  const ctx = makeEnv(); seedQuiz(ctx);
  ctx.db.set("chl/c1", { id: "c1", quizId: "q1", fromCode: "a", toCode: "b", fromScore: null, toScore: null, winnerCode: "" });
  const run = runner(ctx, "/api/challenge/submit");
  assert.equal((await run({ A: student("evil"), body: { challengeId: "c1", answers: [1, 0] } })).status, 403);
  const a = await run({ A: student("a"), body: { challengeId: "c1", answers: [1, 0], timeSec: 20 } });
  assert.equal(a.body.score, 15);
  assert.equal(a.body.challenge.winnerCode, "");
  const a2 = await run({ A: student("a"), body: { challengeId: "c1", answers: [0, 1], timeSec: 1 } });
  assert.equal(a2.body.already, true);
  const b = await run({ A: student("B"), body: { challengeId: "c1", answers: [0, 0], timeSec: 10 } });
  assert.equal(b.body.score, 5);
  assert.equal(b.body.challenge.winnerCode, "a");
});

test("/api/challenge/submit: tie on score is broken by time, then DRAW", async () => {
  const ctx = makeEnv(); seedQuiz(ctx);
  ctx.db.set("chl/c1", { id: "c1", quizId: "q1", fromCode: "a", toCode: "b", fromScore: null, toScore: null, winnerCode: "" });
  ctx.db.set("chl/c2", { id: "c2", quizId: "q1", fromCode: "a", toCode: "b", fromScore: null, toScore: null, winnerCode: "" });
  const run = runner(ctx, "/api/challenge/submit");
  await run({ A: student("a"), body: { challengeId: "c1", answers: [1, 0], timeSec: 20 } });
  const r = await run({ A: student("b"), body: { challengeId: "c1", answers: [1, 0], timeSec: 10 } });
  assert.equal(r.body.challenge.winnerCode, "b");
  await run({ A: student("a"), body: { challengeId: "c2", answers: [1, 0], timeSec: 10 } });
  const d = await run({ A: student("b"), body: { challengeId: "c2", answers: [1, 0], timeSec: 10 } });
  assert.equal(d.body.challenge.winnerCode, "DRAW");
});

test("/api/challenge/random: matches a different player, never yourself, respects the lock", async () => {
  const ctx = makeEnv(); seedQuiz(ctx);
  ctx.db.set("usr/p1", { name: "P1" }); ctx.db.set("usr/p2", { name: "P2" });
  const run = runner(ctx, "/api/challenge/random");
  const first = await run({ A: student("p1"), body: { quizId: "q1" } });
  assert.equal(first.body.matched, false);
  const again = await run({ A: student("p1"), body: { quizId: "q1" } });
  assert.equal(again.body.matched, false, "must not match with yourself");
  assert.equal(again.body.challenge.id, first.body.challenge.id, "no duplicate open challenge");
  const second = await run({ A: student("p2"), body: { quizId: "q1" } });
  assert.equal(second.body.matched, true);
  assert.equal(second.body.challenge.toCode, "p2");
  assert.equal(ctx.db.get("chl/" + first.body.challenge.id).toCode, "p2");
});

test("/api/challenge/random: parallel requests cannot double-match the same challenge", async () => {
  const ctx = makeEnv(); seedQuiz(ctx);
  ctx.db.set("usr/p1", { name: "P1" });
  ctx.db.set("chl/open", { id: "open", quizId: "q1", fromCode: "p1", toCode: "RANDOM" });
  const run = runner(ctx, "/api/challenge/random");
  const [x, y] = await Promise.all([
    run({ A: student("p2"), body: { quizId: "q1" } }),
    run({ A: student("p3"), body: { quizId: "q1" } }),
  ]);
  const statuses = [x.status, y.status].sort();
  assert.deepEqual(statuses, [200, 429]);
  const matched = [x, y].filter((r) => r.status === 200 && r.body.matched);
  assert.equal(matched.length, 1);
});

test("/api/bank: students get no answers; /bank/check grades MCQ on the server", async () => {
  const ctx = makeEnv();
  ctx.db.set("qbk/b1", { id: "b1", subject: "chem", type: "mcq", t: "q", opts: ["x", "y", "z"], ans: 2, modelAnswer: "model", pts: 10 });
  const list = runner(ctx, "/api/bank");
  const s = (await list({ A: student("s1"), req: { method: "GET" } })).body.questions[0];
  assert.equal("ans" in s, false); assert.equal("modelAnswer" in s, false);
  const m = (await list({ A: { c: "t", r: "teacher" }, req: { method: "GET" } })).body.questions[0];
  assert.equal(m.ans, 2);

  const check = runner(ctx, "/api/bank/check");
  const ok = await check({ A: student("s1"), body: { id: "b1", choice: 2 } });
  assert.deepEqual([ok.body.correct, ok.body.score], [true, 10]);
  const wrong = await check({ A: student("s1"), body: { id: "b1", choice: 0 } });
  assert.deepEqual([wrong.body.correct, wrong.body.score], [false, 0]);
  assert.equal((await check({ A: student("s1"), body: { id: "b1", choice: 9 } })).status, 400);
  const give = await check({ A: student("s1"), body: { id: "b1", giveUp: true } });
  assert.equal(give.body.score, 0); assert.equal(give.body.feedback, "model");
});

test("/api/challenge/find: validates id format and only returns students", async () => {
  const ctx = makeEnv();
  ctx.db.set("usr/stu", { name: "S", role: "student" });
  ctx.db.set("usr/tea", { name: "T", role: "teacher" });
  const run = runner(ctx, "/api/challenge/find");
  const q = (id) => ({ A: student("me"), req: { method: "GET" }, url: new URL("https://x/y?id=" + encodeURIComponent(id)) });
  assert.equal((await run(q("../etc"))).status, 400);
  assert.equal((await run(q("ME"))).status, 400);
  assert.equal((await run(q("tea"))).status, 404);
  assert.equal((await run(q("STU"))).body.friend.name, "S");
});

test("/api/challenge/status: detects 5-minute expiry and /api/challenge/cancel cancels", async () => {
  const ctx = makeEnv();
  const oldAt = Date.now() - 6 * 60000;
  ctx.db.set("chl/c_exp", { id: "c_exp", quizId: "q1", fromCode: "p1", toCode: "RANDOM", at: oldAt, expiresAt: oldAt + 5 * 60000 });
  const statusRun = runner(ctx, "/api/challenge/status");
  const st = await statusRun({ A: student("p1"), req: { method: "GET" }, url: new URL("https://x/y?id=c_exp") });
  assert.equal(st.body.expired, true);
  assert.equal(st.body.matched, false);

  const cancelRun = runner(ctx, "/api/challenge/cancel");
  await cancelRun({ A: student("p1"), body: { id: "c_exp" } });
  assert.equal(ctx.db.get("chl/c_exp").toCode, "CANCELLED");
});

test("/api/friends/add & /api/friends/respond & /api/challenge/enter: requires approval and room entry", async () => {
  const ctx = makeEnv();
  ctx.db.set("usr/p1", { name: "Noor", role: "student", locked: false, prov: "نينوى" });
  ctx.db.set("usr/p2", { name: "Ali", role: "student", locked: false, prov: "بغداد" });
  const addRun = runner(ctx, "/api/friends/add");
  const added = await addRun({ A: student("p1"), body: { code: "p2" } });
  assert.equal(added.body.pending, true);
  assert.equal(added.body.friends.length, 0);

  const fRespRun = runner(ctx, "/api/friends/respond");
  const accepted = await fRespRun({ A: student("p2"), body: { fromCode: "p1", accept: true } });
  assert.equal(accepted.body.accepted, true);
  assert.equal(accepted.body.friends.length, 1);
  assert.equal(accepted.body.friends[0].code, "p1");
  assert.equal(ctx.db.get("frnd/p1").list.length, 1);
  assert.equal(ctx.db.get("frnd/p1").list[0].prov, "بغداد");

  ctx.db.set("chl/c1", { id: "c1", fromCode: "p1", toCode: "p2", status: "pending", fromInRoom: false, toInRoom: false });
  const respRun = runner(ctx, "/api/challenge/respond");
  const r = await respRun({ A: student("p2"), body: { challengeId: "c1", accept: true } });
  assert.equal(r.body.status, "accepted");

  const enterRun = runner(ctx, "/api/challenge/enter");
  const e1 = await enterRun({ A: student("p1"), body: { challengeId: "c1" } });
  assert.equal(e1.body.bothReady, false);
  const e2 = await enterRun({ A: student("p2"), body: { challengeId: "c1" } });
  assert.equal(e2.body.bothReady, true);
  assert.equal(e2.body.challenge.status, "ready");
});

test("/api/quiz/submit: scores mcq, tf, and written answers", async () => {
  const ctx = makeEnv();
  const now = Date.now();
  ctx.db.set("qz/q_mix", {
    id: "q_mix", title: "Mix", start: now - 1000, mins: 10, open24h: true,
    qs: [
      { t: "Q1", type: "mcq", opts: ["a", "b"], ans: 1, pts: 10 },
      { t: "Q2", type: "tf", opts: ["صح", "خطأ"], ans: 0, pts: 10 },
      { t: "Q3", type: "written", opts: [], modelAnswer: "التفاعل الباعث للحرارة", pts: 10 },
    ],
  });
  const subRun = runner(ctx, "/api/quiz/submit");
  const res = await subRun({ A: student("s1"), body: { id: "q_mix", answers: [1, 0, "التفاعل الباعث للحراره"], timeSec: 25 } });
  assert.equal(res.status, 200);
  assert.equal(res.body.score, 30);
});

test("/api/quiz/monthly-leaderboard: returns top50 and exact rank", async () => {
  const ctx = makeEnv();
  const now = Date.now();
  const dt = new Date(now + 3 * 3600000);
  const ym = dt.getUTCFullYear() + "-" + String(dt.getUTCMonth() + 1).padStart(2, "0");
  ctx.db.set("usr/s1", { code: "s1", name: "S1", role: "student", prov: "نينوى" });
  ctx.db.set("usr/s2", { code: "s2", name: "S2", role: "student", prov: "بغداد" });
  ctx.db.set("qzs/q1_s1", { quiz: "q1", code: "s1", name: "S1", score: 50, timeSec: 20, at: now });
  ctx.db.set("qzs/q1_s2", { quiz: "q1", code: "s2", name: "S2", score: 80, timeSec: 30, at: now });
  const lbRun = runner(ctx, "/api/quiz/monthly-leaderboard");
  const res = await lbRun({ A: student("s1"), req: { method: "GET" }, url: new URL("https://x/y?month=" + ym) });
  assert.equal(res.body.top50.length, 2);
  assert.equal(res.body.top50[0].name, "S2");
  assert.equal(res.body.myRank, 2);
  assert.equal(res.body.myScore, 50);
});

test("/api/bank/add & /api/bank/qa: packs questions into qpack (100/doc) and paginates", async () => {
  const ctx = makeEnv();
  const addRun = runner(ctx, "/api/bank/add");
  for (let i = 1; i <= 5; i++) {
    const r = await addRun({
      A: { c: "mgr1", r: "admin", n: "Mgr" },
      body: { subject: "الكيمياء", type: "mcq", t: "سؤال " + i, opts: ["أ", "ب"], ans: 0 },
    });
    assert.equal(r.status, 200);
  }
  const packs = [...ctx.db.entries()].filter(([k]) => k.startsWith("qpack/"));
  assert.equal(packs.length, 1);
  assert.equal(packs[0][1].items.length, 5);

  const qaRun = runner(ctx, "/api/bank/qa");
  const page1 = await qaRun({ A: student("s1"), req: { method: "GET" }, url: new URL("https://x/y?subject=" + encodeURIComponent("الكيمياء") + "&page=1&limit=2") });
  assert.equal(page1.body.questions.length, 2);
  assert.equal(page1.body.total, 5);
  assert.equal(page1.body.hasMore, true);
});

test("/api/ai/ask: extracts and strips [SCHEDULE_JSON] when schedule is generated", async () => {
  const ctx = makeEnv();
  ctx.env.GEMINI_API_KEY = "test-key";
  const origFetch = globalThis.fetch;
  globalThis.fetch = async () => ({
    json: async () => ({
      candidates: [{
        content: {
          parts: [{
            text: 'تفضل جدولك الدراسي:\n[SCHEDULE_JSON]{"title":"جدول المراجعة","subtitle":"الأسبوع الأول","days":[{"day":"السبت","slots":[{"time":"4:00 - 6:00 م","subject":"الكيمياء","task":"الفصل الثالث"}]}],"tip":"استمر بالتركيز"}[/SCHEDULE_JSON]'
          }]
        }
      }]
    }),
  });
  try {
    const aiRun = runner(ctx, "/api/ai/ask");
    const res = await aiRun({ A: student("s1"), body: { message: "نظم جدولي", mode: "schedule" } });
    assert.equal(res.status, 200);
    assert.equal(res.body.reply, "تفضل جدولك الدراسي:");
    assert.equal(res.body.schedule.title, "جدول المراجعة");
    assert.equal(res.body.schedule.days.length, 1);
    assert.equal(res.body.schedule.days[0].slots[0].subject, "الكيمياء");
  } finally {
    globalThis.fetch = origFetch;
  }
});
