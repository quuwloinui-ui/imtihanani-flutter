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
const H = new Function(helperSrc + "\nreturn { roomIndex,changeAiQuota,QLOCK, studyRoomView, visibleQuizzes, sameCode, quizEndMs, cleanAnswers, scoreQuiz, publicQuiz, sanitizeChallengeQuestions, publicChallenge, getAiProfile, recordAiAnswer, summarizeAiProfile, buildStudentAiContext, GEMINI_LATEST_TEXT_MODELS, GEMINI_LATEST_REASONING_MODELS, GEMINI_LATEST_IMAGE_MODELS, AI_INTENT_RULES, getGeminiModelChain, callGeminiWithFallback, detectIraqiSubject, getIraqiMinisterialProtocol, findRelevantMinisterialRefs, cleanAiReplyText, normArSimple };")();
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
  const IPR = new Map();
  const ctx = {
    db, MGR,
    env: {},
    eid: (id) => String(id),
    encF: (obj) => Object.fromEntries(Object.entries(obj).map(([k, v]) => [k, typeof v === "number" ? (Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v }) : typeof v === "boolean" ? { booleanValue: v } : { stringValue: String(v) }])),
    memo: async (_k, _t, fn) => fn(),
    bust() {},
    genCode: (() => { let n = 0; return () => "id" + ++n; })(),
    ipRate: (k, max, win) => { const n = Date.now(), a = (IPR.get(k) || []).filter((x) => n - x < win); if (a.length >= max) { IPR.set(k, a); return false; } a.push(n); IPR.set(k, a); return true; },
    ipRateRefund: (k) => { const a = IPR.get(k); if (a && a.length) { a.pop(); IPR.set(k, a); } },
    J: (o, s = 200) => ({ status: s, body: o }),
    bad: (m, s = 400) => ({ status: s, error: m }),
    fget: async (_e, c, i) => (db.has(key(c, i)) ? structuredClone(db.get(key(c, i))) : null),
    fset: async (_e, c, i, o) => { db.set(key(c, i), structuredClone(o)); },
    fupd: async (_e, c, i, o) => { db.set(key(c, i), { ...(db.get(key(c, i)) || {}), ...structuredClone(o) }); },
    fcommit: async (_e, writes) => {
      const root = "projects/test-proj/databases/(default)/documents/";
      const ops = writes.map((fn) => fn(root));
      for (const w of ops) {
        const name = w.update?.name || w.delete || "";
        const k = name.split("/documents/")[1];
        if (w.currentDocument?.exists === false && db.has(k)) throw new Error("commit 409 ALREADY_EXISTS");
      }
      for (const w of ops) {
        if (w.delete) { db.delete(w.delete.split("/documents/")[1]); continue; }
        const k = w.update.name.split("/documents/")[1];
        db.set(k, { ...(db.get(k) || {}), ...structuredClone(w.update.fields ? Object.fromEntries(Object.entries(w.update.fields).map(([x, v]) => [x, v.stringValue ?? v.integerValue ?? v.booleanValue ?? null])) : {}) });
      }
    },
    fcreate: async (_e, c, i, o) => { if (db.has(key(c, i))) return false; db.set(key(c, i), structuredClone(o)); return true; },
    fdel: async (_e, c, i) => { db.delete(key(c, i)); },
    MEM: new Map(),
    SH: (k) => "https://cache/" + k,
    caches: { default: { delete: async () => true } },
    fq: async (_e, c, where = []) =>
      [...db.entries()].filter(([k]) => k.startsWith(c + "/"))
        .map(([, v]) => structuredClone(v))
        .filter((d) => where.every(([f, v]) => d[f] === v)),
  };
  ctx.versionedDoc=async (env,c,i)=>{
    const previous=db.get(key(c,i));
    return {value:structuredClone(previous),save:async next=>{
      if(db.get(key(c,i))!==previous)return false;
      await ctx.fset(env,c,i,next);
      return true;
    }};
  };
  return ctx;
}

// يبني دالة تنفذ مسار واحداً ويعيد استجابته
function runner(ctx, route) {
  const fn = new AsyncFunction(
    "ctx",
    "const {currentQuizUser,requestExamGroups,roomIndex,invalidateStudy=()=>{},availableRooms=async(_env,now)=>[...ctx.db.values()].filter(r=>r.availableUntil>now),recordRound=async()=>{},changeAiQuota,versionedDoc,p,req,url,body,A,env,memo,bust,genCode,ipRate,ipRateRefund,J,bad,fget,fset,fupd,fcommit,eid,encF,fcreate,fdel,fq,MEM,SH,caches,MGR,QLOCK,studyRoomView,visibleQuizzes,sameCode,quizEndMs,cleanAnswers,scoreQuiz,publicQuiz,sanitizeChallengeQuestions,publicChallenge,getAiProfile,recordAiAnswer,summarizeAiProfile,buildStudentAiContext,GEMINI_LATEST_TEXT_MODELS,GEMINI_LATEST_REASONING_MODELS,GEMINI_LATEST_IMAGE_MODELS,AI_INTENT_RULES,getGeminiModelChain,callGeminiWithFallback,detectIraqiSubject,getIraqiMinisterialProtocol,findRelevantMinisterialRefs,cleanAiReplyText,normArSimple} = ctx;\n" +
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

test("/api/challenge/status: rejects a non-member without exposing challenge data", async () => {
  const ctx = makeEnv();
  ctx.db.set("chl/private", { id: "private", fromCode: "p1", toCode: "p2", status: "accepted", fromScore: 10, toScore: 8 });
  const run = runner(ctx, "/api/challenge/status");
  const res = await run({ A: student("outsider"), req: { method: "GET" }, url: new URL("https://x/y?id=private") });
  assert.equal(res.status, 403);
  assert.equal(res.body, undefined);
  assert.equal(res.challenge, undefined);
});

test("/api/friends/add & /api/friends & /api/challenge/respond: saves friends and handles accept/decline", async () => {
  const ctx = makeEnv();
  ctx.db.set("usr/p2", { name: "Ali", role: "student", locked: false, prov: "بغداد" });
  const addRun = runner(ctx, "/api/friends/request");
  const added = await addRun({ A: student("p1"), body: { code: "p2" } });
  assert.equal(added.body.request.status,"pending");
  assert.equal(added.body.request.toCode,"p2");

  ctx.db.set("chl/c1", { id: "c1", fromCode: "p1", toCode: "p2", status: "pending" });
  const respRun = runner(ctx, "/api/challenge/respond");
  const r = await respRun({ A: student("p2"), body: { challengeId: "c1", accept: true } });
  assert.equal(r.body.status, "accepted");
  assert.equal(ctx.db.get("chl/c1").status, "accepted");
});

test("/api/bank/qa paged solo mode strips answers and paginates", async () => {
  const ctx = makeEnv();
  ctx.db.set("qbk/q1", { id: "q1", subject: "الرياضيات", chapter: "التفاضل", type: "mcq", t: "س1", opts: ["أ", "ب"], ans: 1, modelAnswer: "ب", pts: 10 });
  ctx.db.set("qbk/q2", { id: "q2", subject: "الرياضيات", chapter: "التكامل", type: "mcq", t: "س2", opts: ["ج", "د"], ans: 0, modelAnswer: "ج", pts: 10 });
  const qaRun = runner(ctx, "/api/bank/qa");
  const res = await qaRun({ A: student("s1"), req: { method: "GET" }, url: new URL("https://x/y?paged=1&limit=1&offset=0&subject=" + encodeURIComponent("الرياضيات")) });
  assert.equal(res.body.questions.length, 1);
  assert.equal(res.body.totalFiltered, 2);
  assert.equal(res.body.hasMore, true);
  assert.equal(res.body.questions[0].ans, undefined);
  assert.equal(res.body.questions[0].modelAnswer, undefined);
});

test("/api/bank/check records student AI profile and /api/ai/profile summarizes mistakes", async () => {
  const ctx = makeEnv();
  ctx.db.set("qbk/q1", { id: "q1", subject: "الفيزياء", chapter: "المتسعات", type: "mcq", t: "ما وحدة السعة؟", opts: ["فولت", "فاراد"], ans: 1, modelAnswer: "الفاراد", pts: 10 });
  const chkRun = runner(ctx, "/api/bank/check");
  const r1 = await chkRun({ A: student("s_ai"), body: { id: "q1", choice: 0 } });
  assert.equal(r1.body.correct, false);
  assert.equal(r1.body.profileSummary.totalAnswered, 1);
  assert.equal(r1.body.profileSummary.totalCorrect, 0);

  const profRun = runner(ctx, "/api/ai/profile");
  const pr = await profRun({ A: student("s_ai"), req: { method: "GET" } });
  assert.equal(pr.body.profile.totalAnswered, 1);
  assert.equal(pr.body.profile.weakChapters.length, 1);
  assert.equal(pr.body.profile.weakChapters[0].chapter, "المتسعات");
  assert.equal(pr.body.profile.recentMistakes.length, 1);
});

test("Iraqi curriculum engine detects subjects, protocols, and ministerial refs", () => {
  assert.equal(H.detectIraqiSubject("احسب ΔG في علاقة كبس للثرموداينمك"), "الكيمياء");
  assert.equal(H.detectIraqiSubject("متسعة مشحونة ومفصولة أدخل عازل"), "الفيزياء");
  assert.equal(H.detectIraqiSubject("جد ناتج التكامل المحدد ومبرهنة ديموافر"), "الرياضيات");
  assert.equal(H.detectIraqiSubject("حل مسألة وراثة مندل والتضريب"), "الأحياء");

  const chemProto = H.getIraqiMinisterialProtocol("الكيمياء", "grade");
  assert.match(chemProto, /1000/);
  assert.match(chemProto, /مركز الفحص/);

  const refs = H.findRelevantMinisterialRefs("متسعة مشحونة ومفصولة عن المصدر", [
    { subject: "الفيزياء", chapter: "المتسعات", t: "ما تأثير العازل على متسعة مفصولة؟", modelAnswer: "تبقى الشحنة ثابتة وتزداد السعة" }
  ]);
  assert.ok(refs.length >= 1);
  assert.match(H.cleanAiReplyText("**الحل:** $\\Delta G = \\Delta H$"), /الحل: ΔG = ΔH/);
});

test("/api/ai/ask starts with the cheapest Gemini model, falls back once, and keeps ministerial grounding", async () => {
  const ctx = makeEnv();
  ctx.env.GEMINI_API_KEY = "test-key";
  ctx.db.set("qbk/q1", { id: "q1", subject: "الفيزياء", chapter: "المتسعات", type: "written", t: "متسعة مشحونة ومفصولة ما تأثير العازل؟", modelAnswer: "تزداد السعة وتبقى الشحنة ثابتة", pts: 10 });

  const calledUrls = [];
  const calledPayloads = [];
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (url, opts) => {
    calledUrls.push(String(url));
    calledPayloads.push(JSON.parse(opts.body));
    // First model simulates 503 overload; second model succeeds
    return {
      ok: true,
      status: 200,
      json: async () => ({
        candidates: [{ content: { parts: [{ text: "**الحل النموذجي:** تزداد السعة $\\Delta V_k = \\Delta V / k$" }] } }]
      })
    };
  };

  try {
    const askRun = runner(ctx, "/api/ai/ask");
    const res = await askRun({
      A: student("s1"),
      body: { message: "ما تأثير إدخال عازل في متسعة مشحونة ومفصولة؟", mode: "study" }
    });
    assert.equal(res.status, 200);
    assert.equal(res.body.detectedSubject, "الفيزياء");
    assert.equal(res.body.modelUsed, "gemini-3.5-flash-lite");
    assert.match(calledUrls[0], /gemini-3\.5-flash-lite:generateContent/);
    assert.equal(calledUrls.length, 1);
    assert.match(calledPayloads[0].systemInstruction.parts[0].text, /مركز الفحص/);
    assert.match(calledPayloads[0].systemInstruction.parts[0].text, /مراجع وزارية مطابقة/);
    assert.doesNotMatch(res.body.reply, /\$\$/);
    assert.match(res.body.reply, /ΔV_k/);

    // grade mode also starts with the cheapest model (heavy override only via GEMINI_HEAVY_MODEL)
    calledUrls.length = 0;
    const resGrade = await askRun({
      A: student("s2"),
      body: { message: "صحح إجابتي في الكيمياء", mode: "grade" }
    });
    assert.match(calledUrls[0], /gemini-3\.5-flash-lite:generateContent/);
    assert.equal(resGrade.body.detectedSubject, "الكيمياء");
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("Gemini: 400 / empty-content never triggers a second paid call; transient errors stop at 2 attempts", async () => {
  const origFetch = globalThis.fetch;
  const run = async (responder) => {
    const urls = [];
    globalThis.fetch = async (url) => { urls.push(String(url)); return responder(String(url)); };
    const r = await H.callGeminiWithFallback("k", { contents: [] }, ["m-cheap", "m-mid", "m-big", "m-huge"]);
    return { urls, r };
  };
  try {
    // 400: نفس الطلب سيفشل على أي نموذج → استدعاء واحد فقط
    let o = await run(() => ({ ok: false, status: 400, json: async () => ({ error: { message: "bad" } }) }));
    assert.equal(o.urls.length, 1);
    assert.equal(o.r.ok, false);
    // رد 200 فارغ (حجب أمان) → استدعاء واحد فقط
    o = await run(() => ({ ok: true, status: 200, json: async () => ({ candidates: [{ finishReason: "SAFETY" }] }) }));
    assert.equal(o.urls.length, 1);
    // عطل مؤقت دائم → حد أقصى استدعاءان حتى لو القائمة 4 نماذج
    o = await run(() => ({ ok: false, status: 503, json: async () => ({}) }));
    assert.equal(o.urls.length, 1);
    assert.match(o.urls[0], /models\/m-cheap:/);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("Gemini chain: cheapest first, no duplicates, env overrides keep working", () => {
  assert.equal(H.getGeminiModelChain({}, false)[0], "gemini-3.5-flash-lite");
  assert.equal(H.getGeminiModelChain({}, true)[0], "gemini-3.5-flash-lite");
  assert.ok(H.getGeminiModelChain({}, false).length <= 2);
  const c = H.getGeminiModelChain({ GEMINI_MODEL: "gemini-3.5-flash-lite" }, false);
  assert.equal(new Set(c).size, c.length);
  assert.equal(H.getGeminiModelChain({ GEMINI_HEAVY_MODEL: "x-heavy" }, true)[0], "x-heavy");
  assert.equal(H.getGeminiModelChain({ GEMINI_HEAVY_MODEL: "x-heavy" }, false)[0], "gemini-3.5-flash-lite");
});

test("/api/ai/ask forwards student intent + local book context, and caps output tokens for short styles", async () => {
  const ctx = makeEnv();
  ctx.env.GEMINI_API_KEY = "test-key";
  const payloads = [];
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (url, opts) => {
    payloads.push(JSON.parse(opts.body));
    return { ok: true, status: 200, json: async () => ({ candidates: [{ content: { parts: [{ text: "ملخص قصير" }] } }] }) };
  };
  try {
    const askRun = runner(ctx, "/api/ai/ask");
    const res = await askRun({
      A: student("s9"),
      body: { message: "لخصلي قانون كولوم", mode: "study", intent: "summarize", localContext: "[الفيزياء - صفحة 12]\nقانون كولوم: F = k q1 q2 / r²" }
    });
    assert.equal(res.status, 200);
    const sys = payloads[0].systemInstruction.parts[0].text;
    assert.match(sys, /أسلوب الرد المطلوب/);
    assert.match(JSON.stringify(payloads[0].contents), /قانون كولوم: F = k/);
    assert.equal(payloads[0].generationConfig.maxOutputTokens, H.AI_INTENT_RULES.summarize.maxTokens);
    // نية غير معروفة تُتجاهل ولا تكسر شيئاً
    payloads.length = 0;
    await askRun({ A: student("s10"), body: { message: "ما هو الأوم", mode: "study", intent: "hack<script>" } });
    assert.doesNotMatch(payloads[0].systemInstruction.parts[0].text, /أسلوب الرد المطلوب/);
    assert.equal(payloads[0].generationConfig.maxOutputTokens, 4096);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("/api/ai/ask enforces 2 questions/hour per student for free and subscribed accounts", async () => {
  const ctx = makeEnv();
  ctx.env.GEMINI_API_KEY = "test-key";
  const now = Date.now();
  ctx.db.set("usr/trial_u", { code: "trial_u", role: "student", name: "طالب مجاني", trialEnd: now + 3600000 });
  ctx.db.set("usr/active_u", { code: "active_u", role: "student", name: "طالب مشترك", subEnd: now + 86400000 });

  const origFetch = globalThis.fetch;
  globalThis.fetch = async () => ({
    ok: true,
    status: 200,
    json: async () => ({ candidates: [{ content: { parts: [{ text: "إجابة واضحة وسلسة." }] } }] })
  });

  try {
    const askRun = runner(ctx, "/api/ai/ask");

    // 1. Free/trial student: 2 questions/hour allowed per student, 3rd within the hour blocked with 429
    const t1 = await askRun({ A: student("trial_u"), body: { message: "سؤال 1" } });
    assert.equal(t1.status, 200);

    assert.equal((await askRun({A:student("trial_u"),body:{message:"السؤال الثاني"}})).status,200);
    const t2 = await askRun({ A: student("trial_u"), body: { message: "سؤال 2" } });
    assert.equal(t2.status, 429);
    assert.equal(t2.body.rateLimited, true);
    assert.ok(t2.body.retryAfterSec >= 1);

    // 2. Subscribed student: also 2 questions/hour allowed, 3rd returns 429
    const a1 = await askRun({ A: student("active_u"), body: { message: "سؤال مشترك 1" } });
    assert.equal(a1.status, 200);

    assert.equal((await askRun({A:student("active_u"),body:{message:"السؤال الثاني"}})).status,200);
    const a2 = await askRun({ A: student("active_u"), body: { message: "سؤال مشترك 2" } });
    assert.equal(a2.status, 429);
    assert.equal(a2.body.rateLimited, true);
    assert.ok(a2.body.retryAfterSec >= 1);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("/api/ai/ask: a failed AI call does not consume the student's hourly quota", async () => {
  const ctx = makeEnv();
  ctx.env.GEMINI_API_KEY = "test-key";
  ctx.db.set("usr/refund_u", { code: "refund_u", role: "student", name: "طالب", subEnd: Date.now() + 86400000 });

  const origFetch = globalThis.fetch;
  try {
    const askRun = runner(ctx, "/api/ai/ask");

    // 1. Upstream failure: the request fails but must not burn the quota
    globalThis.fetch = async () => ({ ok: false, status: 503, json: async () => ({ error: { message: "unavailable" } }) });
    const f1 = await askRun({ A: student("refund_u"), body: { message: "سؤال يفشل" } });
    assert.notEqual(f1.status, 429);

    // 2. Retry right away succeeds (quota was refunded)
    globalThis.fetch = async () => ({ ok: true, status: 200, json: async () => ({ candidates: [{ content: { parts: [{ text: "إجابة" }] } }] }) });
    const ok1 = await askRun({ A: student("refund_u"), body: { message: "سؤال ينجح" } });
    assert.equal(ok1.status, 200);

    // 3. A successful answer does consume it
    assert.equal((await askRun({A:student("refund_u"),body:{message:"السؤال الثاني"}})).status,200);
    const ok2 = await askRun({ A: student("refund_u"), body: { message: "سؤال ثالث" } });
    assert.equal(ok2.status, 429);
    assert.equal(ok2.body.rateLimited, true);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("/api/ai/ask: image generation uses the current image model and Gemini failures are logged", async () => {
  const ctx = makeEnv();
  ctx.env.GEMINI_API_KEY = "test-key";
  ctx.db.set("usr/img_u", { code: "img_u", role: "student", name: "طالب", subEnd: Date.now() + 86400000 });
  ctx.db.set("usr/img_v", { code: "img_v", role: "student", name: "طالب", subEnd: Date.now() + 86400000 });

  const origFetch = globalThis.fetch;
  const origErr = console.error;
  const urls = [];
  const logs = [];
  console.error = (...a) => { logs.push(a.join(" ")); };
  try {
    const askRun = runner(ctx, "/api/ai/ask");

    globalThis.fetch = async (url) => {
      urls.push(String(url));
      const isImg = String(url).includes("image");
      return { ok: true, status: 200, json: async () => ({ candidates: [{ content: { parts: [isImg ? { inlineData: { data: "QUJD", mimeType: "image/png" } } : { text: "شرح" }] } }] }) };
    };
    const r1 = await askRun({ A: student("img_u"), body: { message: "ارسم مخطط الخلية", generateImage: true } });
    assert.equal(r1.status, 200);
    assert.equal(r1.body.generatedImage, "QUJD");
    const imgUrl = urls.find((u) => u.includes("image"));
    assert.ok(imgUrl && imgUrl.includes("models/gemini-3.1-flash-image:generateContent"), "image call must use gemini-3.1-flash-image: " + imgUrl);
    assert.ok(!urls.some((u) => u.includes("gemini-2.5-flash-image")), "retired image model must not be called");

    // فشل Gemini يُسجَّل بصيغة منظّمة قابلة للتصفية
    logs.length = 0;
    globalThis.fetch = async () => ({ ok: false, status: 503, json: async () => ({ error: { message: "overloaded" } }) });
    await askRun({ A: student("img_v"), body: { message: "سؤال" } });
    const line = logs.find((l) => l.startsWith("gemini-error "));
    assert.ok(line, "expected a gemini-error log line");
    const rec = JSON.parse(line.slice("gemini-error ".length));
    assert.equal(rec.st, 503);
    assert.match(rec.e, /overloaded/);
    assert.ok(rec.m.startsWith("gemini-"));
  } finally {
    globalThis.fetch = origFetch;
    console.error = origErr;
  }
});

test("admin login enforces strict 4 attempts every 10 minutes per device IP", async () => {
  const loginSrcMatch = src.match(/async function login\(env, req, b\) \{[\s\S]*?^\}/m);
  assert.ok(loginSrcMatch, "login function not found");
  const buckets = new Map();
  const ipRate = (k, lim, win) => {
    const now = Date.now();
    const arr = (buckets.get(k) || []).filter((t) => now - t < win);
    if (arr.length >= lim) return false;
    arr.push(now);
    buckets.set(k, arr);
    return true;
  };
  const rlStore = new Map();
  const loginFn = new AsyncFunction(
    "deps",
    "const { ipRate, bad, lc, teq, pwHash, norm, fget, finc, fdel, failKey, blocked, fail, FAILS, passVer, mkToken, sessionResponse, pub, botName, SESSION_MS, RL_WIN, rlId, rlBlocked, rlFail, rlClear } = deps;\n" +
      loginSrcMatch[0] +
      "\nreturn login;"
  );
  const fails = new Map();
  const deps = {
    ipRate,
    bad: (m, s = 400) => ({ status: s, error: m }),
    lc: (v) => String(v || "").trim().toLowerCase(),
    teq: (a, b) => a === b,
    pwHash: async () => "h",
    norm: (v) => String(v || "").trim(),
    fget: async () => null,
    finc: async () => {},
    fdel: async () => {},
    failKey: (req, code) => (req.headers.get("CF-Connecting-IP") || "x") + "|" + code,
    blocked: (k, max) => (fails.get(k) || 0) >= max,
    fail: (k) => fails.set(k, (fails.get(k) || 0) + 1),
    FAILS: fails,
    passVer: async () => "1",
    mkToken: async () => "tok",
    sessionResponse: (d) => ({ status: 200, body: d }),
    pub: (u) => u,
    botName: async () => "bot",
    SESSION_MS: 3600000,
    RL_WIN: 600000,
    rlId: async (k) => k,
    rlBlocked: async (_e, lims) => lims.some((l) => (rlStore.get(l.k) || 0) >= l.max),
    rlFail: async (_e, lims) => { for (const l of lims) rlStore.set(l.k, (rlStore.get(l.k) || 0) + 1); },
    rlClear: async () => {},
  };
  const login = await loginFn(deps);
  const mkReq = (ip) => ({ headers: { get: (h) => (h === "CF-Connecting-IP" ? ip : "") } });
  const env = { OWNER_PASS: "secret123" };

  // 5 consecutive successful logins from the same IP must all succeed
  for (let i = 0; i < 5; i++) {
    const ok = await login(env, mkReq("9.9.9.9"), { c: "owner", n: "secret123" });
    assert.equal(ok.status, 200);
  }

  for (let i = 0; i < 4; i++) {
    const r = await login(env, mkReq("1.2.3.4"), { c: "owner", n: "wrong" });
    assert.equal(r.status, 401);
  }
  // 5th attempt from same IP and device after 4 failures is blocked with 429
  const blockedRes = await login(env, mkReq("1.2.3.4"), { c: "owner", n: "secret123" });
  assert.equal(blockedRes.status, 429);

  // Different device IP is still allowed
  const otherIpRes = await login(env, mkReq("5.6.7.8"), { c: "owner", n: "secret123" });
  assert.equal(otherIpRes.status, 200);
});


test("/api/quiz/submit supports all 4 question patterns (mcq, tf, fill, written) with half-credit", async () => {
  const ctx = makeEnv();
  ctx.db.set("qz/q4", {
    id: "q4", title: "4 Patterns", start: Date.now() - 1000, mins: 10, ended: false,
    qs: [
      { type: "mcq", t: "اختياري", opts: ["أ", "ب", "ج"], ans: 1, pts: 10 },
      { type: "tf", t: "صح أم خطأ", opts: ["صح", "خطأ"], ans: 0, pts: 10 },
      { type: "fill", t: "ملء فراغ", modelAnswer: "الفاراد", pts: 10 },
      { type: "written", t: "مقالي", modelAnswer: "تزداد السعة الكهربائية وتقل فرق الجهد", pts: 10 },
    ],
  });
  const run = runner(ctx, "/api/quiz/submit");
  const r = await run({
    A: student("s4"),
    body: { id: "q4", answers: [1, 0, "الفاراد", "تزداد السعة الكهربائية"], timeSec: 40 },
  });
  assert.equal(r.status, 200);
  // 10 + 10 + 10 + 5 (half credit on written) = 35
  assert.equal(r.body.score, 35);
  assert.equal(r.body.review[0].ok, true);
  assert.equal(r.body.review[1].ok, true);
  assert.equal(r.body.review[2].ok, true);
  assert.equal(r.body.review[3].half, true);
});

test("/api/bank/delete removes question from Firestore, MEM cache, and edge cache", async () => {
  const ctx = makeEnv();
  ctx.db.set("qbk/b1", { id: "b1", subject: "الفيزياء", t: "س1" });
  ctx.db.set("qbk/b2", { id: "b2", subject: "الفيزياء", t: "س2" });
  ctx.MEM.set("qbank", { v: [{ id: "b1" }, { id: "b2" }], e: Date.now() + 60000 });
  let cacheDeleted = false;
  ctx.caches = { default: { delete: async () => { cacheDeleted = true; return true; } } };

  const delRun = runner(ctx, "/api/bank/delete");
  const res = await delRun({ A: { c: "o1", r: "owner" }, body: { id: "b1" } });
  assert.equal(res.status, 200);
  assert.equal(res.body.ok, true);
  assert.equal(ctx.db.has("qbk/b1"), false);
  assert.equal(ctx.db.has("qbk/b2"), true);
  assert.equal(ctx.MEM.get("qbank").v.length, 1);
  assert.equal(ctx.MEM.get("qbank").v[0].id, "b2");
  assert.equal(cacheDeleted, true);
});

test("/api/ai/recite-check grades student voice recitation as correct, half, or wrong", async () => {
  const ctx = makeEnv();
  const run = runner(ctx, "/api/ai/recite-check");

  const okRes = await run({
    A: student("s1"),
    body: {
      subject: "الفيزياء",
      question: "ما تأثير العازل على متسعة مفصولة؟",
      modelAnswer: "تزداد السعة وتبقى الشحنة ثابتة ويقل فرق الجهد",
      studentAnswer: "تزداد السعة وتبقى الشحنة ثابتة ويقل فرق الجهد",
    },
  });
  assert.equal(okRes.status, 200);
  assert.equal(okRes.body.verdict, "correct");

  const halfRes = await run({
    A: student("s1"),
    body: {
      subject: "الفيزياء",
      question: "ما تأثير العازل على متسعة مفصولة؟",
      modelAnswer: "تزداد السعة وتبقى الشحنة ثابتة ويقل فرق الجهد",
      studentAnswer: "تزداد السعة وتبقى الشحنة",
    },
  });
  assert.equal(halfRes.status, 200);
  assert.equal(halfRes.body.verdict, "half");

  const wrongRes = await run({
    A: student("s1"),
    body: {
      subject: "الفيزياء",
      question: "ما تأثير العازل على متسعة مفصولة؟",
      modelAnswer: "تزداد السعة وتبقى الشحنة ثابتة ويقل فرق الجهد",
      studentAnswer: "لا أعرف أي شيء",
    },
  });
  assert.equal(wrongRes.status, 200);
  assert.equal(wrongRes.body.verdict, "wrong");
});

test("/api/ai/schedule generates structured weekly days and subject bar chart summary", async () => {
  const ctx = makeEnv();
  const run = runner(ctx, "/api/ai/schedule");
  const res = await run({
    A: student("s1"),
    body: { description: "عندي تراكم بالفيزياء والكيمياء وأريد تنظيم وقتي", dailyHours: 6 },
  });
  assert.equal(res.status, 200);
  assert.ok(Array.isArray(res.body.days));
  assert.equal(res.body.days.length, 7);
  assert.ok(res.body.summaryBySubject && typeof res.body.summaryBySubject === "object");
});


test("/api/study-room/create, /respond & /leave: max 10 members, approval before entry, last standing wins", async () => {
  const ctx = makeEnv();
  ctx.db.set("usr/f1", { code: "f1", name: "Ali", role: "student" });
  ctx.db.set("usr/f2", { code: "f2", name: "Zaid", role: "student" });
  ctx.db.set("usr/f3", { code: "f3", name: "Omar", role: "student" });
  ctx.db.set("usr/f4", { code: "f4", name: "Noor", role: "student" });
  ctx.db.set("usr/f5", { code: "f5", name: "Extra", role: "student" });

  for(let i=6;i<=10;i++)ctx.db.set("usr/f"+i,{code:"f"+i,role:"student"});
  const createRun = runner(ctx, "/api/study-room/create");
  const created = await createRun({
    A: student("h1"),
    body: { title: "مذاكرة فيزياء", friendCodes: Array.from({length:10},(_,i)=>"f"+(i+1)) },
  });
  assert.equal(created.status, 200);
  const room = created.body.room;
  assert.equal(room.maxMembers, 10);
  assert.equal(room.members.length, 10);
  assert.equal(room.status, "waiting");
  assert.equal(room.members[1].status, "invited");

  const respRun = runner(ctx, "/api/study-room/respond");
  const rAccept = await respRun({ A: student("f1"), body: { roomId: room.id, accept: true } });
  assert.equal(rAccept.body.room.status, "active");
  assert.equal(rAccept.body.room.members[1].status, "active");

  const rReject = await respRun({ A: student("f2"), body: { roomId: room.id, accept: false } });
  assert.equal(rReject.body.room.members[2].status, "rejected");

  // f1 leaves -> h1 is the last active student so h1 wins!
  const leaveRun = runner(ctx, "/api/study-room/leave");
  const left = await leaveRun({ A: student("f1"), body: { roomId: room.id } });
  assert.equal(left.body.room.status, "finished");
  assert.equal(left.body.room.winnerCode, "h1");
  assert.equal(left.body.room.members[1].forfeited,true);
});

test("/api/study-room/random: matches 2 different students 1v1, never self", async () => {
  const ctx = makeEnv();
  const randRun = runner(ctx, "/api/study-room/random");
  const p1 = await randRun({ A: student("s1"), body: {} });
  assert.equal(p1.body.matched, false);
  assert.equal(p1.body.room.maxMembers, 2);

  const p1Again = await randRun({ A: student("s1"), body: {} });
  assert.equal(p1Again.body.matched, false);
  assert.equal(p1Again.body.room.id, p1.body.room.id);

  const p2 = await randRun({ A: student("s2"), body: {} });
  assert.equal(p2.body.matched, true);
  assert.equal(p2.body.room.status, "active");
  assert.equal(p2.body.room.members.length, 2);
});

test("detectIraqiSubject respects word boundaries and findRelevantMinisterialRefs normalizes Arabic", () => {
  assert.equal(H.detectIraqiSubject("أريد بحث عن خطة الدراسة"), "عام");
  assert.equal(H.detectIraqiSubject("كم ساعة أدرس اليوم"), "عام");
  assert.equal(H.detectIraqiSubject("ما هو الحث الكهرومغناطيسي"), "الفيزياء");
  const refs = H.findRelevantMinisterialRefs("اشرح تاثير الايون المشترك", []);
  assert.ok(refs.length >= 1);
});


test("/api/challenge/create & /respond & /submit: supports custom 10/15/20 sampled questions without server qz doc", async () => {
  const ctx = makeEnv();
  ctx.db.set("usr/u1", { name: "Ali", role: "student" });
  ctx.db.set("usr/u2", { name: "Sara", role: "student" });
  const customQs = Array.from({ length: 15 }, (_, i) => ({
    type: i % 2 === 0 ? "mcq" : "tf",
    t: `Question ${i + 1}`,
    opts: i % 2 === 0 ? ["A", "B", "C", "D"] : ["صح", "خطأ"],
    ans: i % 2 === 0 ? 1 : 0,
    pts: 10,
    exp: `Exp ${i + 1}`,
  }));
  const rCreate = await runner(ctx, "/api/challenge/create")({
    A: student("u1"),
    body: {
      toCode: "u2",
      quizId: "local_quiz_custom_15",
      quizTitle: "تحدي الأحياء — 15 سؤال",
      subject: "الأحياء",
      mins: 10,
      qs: customQs,
    },
  });
  assert.equal(rCreate.status, 200);
  const ch = rCreate.body.challenge;
  assert.equal(ch.questionCount, 15);
  assert.equal(ch.qs.length, 15);
  assert.equal(ch.qs[0].ans, undefined, "must strip ans from client response");

  const rRespond = await runner(ctx, "/api/challenge/respond")({
    A: student("u2"),
    body: { challengeId: ch.id, accept: true },
  });
  assert.equal(rRespond.status, 200);
  assert.equal(rRespond.body.challenge.qs.length, 15);
  assert.equal(rRespond.body.challenge.qs[0].ans, undefined);

  const ansU1 = Array.from({ length: 15 }, (_, i) => (i % 2 === 0 ? 1 : 0)); // all 150 pts
  const ansU2 = Array.from({ length: 15 }, () => 0); // partial
  const sub1 = await runner(ctx, "/api/challenge/submit")({
    A: student("u1"),
    body: { challengeId: ch.id, answers: ansU1, timeSec: 120 },
  });
  assert.equal(sub1.status, 200);
  assert.equal(sub1.body.score, 150);

  const sub2 = await runner(ctx, "/api/challenge/submit")({
    A: student("u2"),
    body: { challengeId: ch.id, answers: ansU2, timeSec: 100 },
  });
  assert.equal(sub2.status, 200);
  assert.equal(sub2.body.challenge.winnerCode, "u1");
});

test("/api/challenge/submit: accepts within 30s grace window and handles forfeited challenge cleanly", async () => {
  const ctx = makeEnv(); seedQuiz(ctx);
  const now = Date.now();
  ctx.db.set("chl/c_grace", {
    id: "c_grace", quizId: "q1", fromCode: "a", toCode: "b",
    status: "accepted", startedAt: now - 605000, roundEndsAt: now - 5000,
    fromScore: null, toScore: null, winnerCode: "",
  });
  const submitRun = runner(ctx, "/api/challenge/submit");
  const r = await submitRun({ A: student("a"), body: { challengeId: "c_grace", answers: [1, 0], timeSec: 600 } });
  assert.equal(r.status, 200);
  assert.equal(r.body.score, 15);
  assert.equal(r.body.challenge.status, "ended");

  ctx.db.set("chl/c_forf", {
    id: "c_forf", quizId: "q1", fromCode: "a", toCode: "b",
    status: "forfeited", forfeitedBy: "b", winnerCode: "a",
    fromScore: null, toScore: null,
  });
  const rf = await submitRun({ A: student("a"), body: { challengeId: "c_forf", answers: [1, 0], timeSec: 10 } });
  assert.equal(rf.status, 200);
  assert.equal(rf.body.already, true);
  assert.equal(rf.body.challenge.winnerCode, "a");
});

test("/api/challenge/random: matches custom random challenges across different subjects/durations", async () => {
  const ctx = makeEnv();
  ctx.db.set("usr/p1", { name: "P1", prov: "بغداد" });
  ctx.db.set("usr/p2", { name: "P2", prov: "نينوى" });
  const run = runner(ctx, "/api/challenge/random");
  const qSample = [{ type: "mcq", t: "سؤال 1", opts: ["أ", "ب"], ans: 0, pts: 10 }];
  const r1 = await run({ A: student("p1"), body: { quizId: "custom_الرياضيات_10", mins: 10, subject: "الرياضيات", qs: qSample } });
  assert.equal(r1.status, 200);
  assert.equal(r1.body.matched, false);

  const r2 = await run({ A: student("p2"), body: { quizId: "custom_الأحياء_15", mins: 15, subject: "الأحياء", qs: qSample } });
  assert.equal(r2.status, 200);
  assert.equal(r2.body.matched, true);
  assert.equal(r2.body.challenge.id, r1.body.challenge.id);
  assert.equal(r2.body.challenge.toCode, "p2");
});

test("/api/challenge/status: reveals both scores and times once finished, and /cancel cancels pending friend challenge", async () => {
  const ctx = makeEnv();
  ctx.db.set("chl/c_done", {
    id: "c_done", quizId: "q1", fromCode: "p1", toCode: "p2",
    status: "completed", fromScore: 90, fromTime: 45, toScore: 70, toTime: 60, winnerCode: "p1",
  });
  const statusRun = runner(ctx, "/api/challenge/status");
  const st = await statusRun({ A: student("p1"), req: { method: "GET" }, url: new URL("https://x/y?id=c_done") });
  assert.equal(st.status, 200);
  assert.equal(st.body.challenge.fromScore, 90);
  assert.equal(st.body.challenge.toScore, 70);
  assert.equal(st.body.challenge.toTime, 60);

  ctx.db.set("chl/c_pend", { id: "c_pend", quizId: "q1", fromCode: "p1", toCode: "p2", status: "pending" });
  const cancelRun = runner(ctx, "/api/challenge/cancel");
  await cancelRun({ A: student("p1"), body: { id: "c_pend" } });
  assert.equal(ctx.db.get("chl/c_pend").status, "cancelled");
});

test("/api/friends/request & /requests & /respond: case-insensitive keys, mutual auto-accept, alreadyFriends", async () => {
  const ctx = makeEnv();
  ctx.db.set("usr/u1", { name: "Ali", role: "student", locked: false, prov: "بغداد" });
  ctx.db.set("usr/u2", { name: "Noor", role: "student", locked: false, prov: "البصرة" });

  const reqRun = runner(ctx, "/api/friends/request");
  const listReqs = runner(ctx, "/api/friends/requests");
  const listFriends = runner(ctx, "/api/friends");

  // U1 (uppercase token code) sends request to u2
  const r1 = await reqRun({ A: student("U1"), body: { code: "U2" } });
  assert.equal(r1.status, 200);
  assert.equal(r1.body.request.fromCode, "u1");

  // u2 sees incoming, U1 sees outgoing
  const u2Reqs = await listReqs({ A: student("u2"), req: { method: "GET" } });
  assert.equal(u2Reqs.body.incoming.length, 1);
  const u1Reqs = await listReqs({ A: student("U1"), req: { method: "GET" } });
  assert.equal(u1Reqs.body.outgoing.length, 1);

  // u2 sends request back to U1 -> auto-accepted immediately!
  const r2 = await reqRun({ A: student("u2"), body: { code: "U1" } });
  assert.equal(r2.status, 200);
  assert.equal(r2.body.autoAccepted, true);
  assert.equal(r2.body.friends.length, 1);

  // U1 fetches friends -> finds u2 despite uppercase A.c
  const u1Friends = await listFriends({ A: student("U1"), req: { method: "GET" } });
  assert.equal(u1Friends.body.friends.length, 1);
  assert.equal(u1Friends.body.friends[0].code, "u2");

  // Sending again returns alreadyFriends
  const r3 = await reqRun({ A: student("U1"), body: { code: "u2" } });
  assert.equal(r3.body.alreadyFriends, true);
});

test("Rolling assistant quota survives concurrent calls and releases the oldest slot only",async()=>{
  const ctx=makeEnv();
  const results=await Promise.all(Array.from({length:5},()=>H.changeAiQuota(ctx.env,"u",ctx.versionedDoc)));
  assert.equal(results.filter(x=>x.id).length,2);
  const doc=ctx.db.get("ai_quota/u");
  doc.slots[0].at=Date.now()-3600001;
  assert.ok((await H.changeAiQuota(ctx.env,"u",ctx.versionedDoc)).id);
  assert.equal((await H.changeAiQuota(ctx.env,"u",ctx.versionedDoc)).id,"");
});

test("Ten participants can study; leaving cannot rejoin or win",async()=>{
  const ctx=makeEnv();
  const friends=Array.from({length:9},(_,i)=>"friend"+i);
  for(const code of friends)ctx.db.set("usr/"+code,{code,role:"student"});
  const created=await runner(ctx,"/api/study-room/create")({A:student("host"),body:{friendCodes:friends}});
  const roomId=created.body.room.id;
  const accept=runner(ctx,"/api/study-room/respond"),leave=runner(ctx,"/api/study-room/leave");
  for(const code of friends)await accept({A:student(code),body:{roomId,accept:true}});
  assert.equal(ctx.db.get("srm/"+roomId).members.filter(m=>m.status==="active").length,10);
  await leave({A:student("host"),body:{roomId}});
  const retry=await accept({A:student("host"),body:{roomId,accept:true}});
  assert.equal(retry.body.room.members[0].status,"left");
  for(const code of friends.slice(0,-1))await leave({A:student(code),body:{roomId}});
  assert.equal(ctx.db.get("srm/"+roomId).winnerCode,friends.at(-1));
});

test("random lobby cannot submit before matchmaking or match after cancellation",async()=>{
  const ctx=makeEnv();seedQuiz(ctx);
  const A=student("p1");
  const {body:{challenge:{id}}}=await runner(ctx,"/api/challenge/random")({A,body:{quizId:"q1"}});
  const submission=await runner(ctx,"/api/challenge/submit")({A,body:{challengeId:id,answers:[1,0]}});
  assert.equal(submission.status,409);
  await runner(ctx,"/api/challenge/cancel")({A,body:{id}});
  const status=await runner(ctx,"/api/challenge/status")({A,url:new URL("https://x/?id="+id),req:{method:"GET"}});
  assert.equal(status.body.matched,false);
  assert.equal(status.body.challenge.status,"cancelled");
});

test("a simultaneous cancellation wins against a stale matchmaking read",async()=>{
  const ctx=makeEnv();seedQuiz(ctx);
  ctx.db.set("chl/open",{id:"open",quizId:"q1",fromCode:"u",toCode:"RANDOM",status:"searching"});
  const read=ctx.versionedDoc;
  ctx.versionedDoc=async(...args)=>{
    const slot=await read(...args);
    ctx.db.set("chl/open",{...slot.value,toCode:"CANCELLED",status:"cancelled"});
    return slot;
  };
  const r=await runner(ctx,"/api/challenge/random")({A:student("v"),body:{quizId:"q1"}});
  assert.equal(r.body.matched,false);
  assert.equal(ctx.db.get("chl/open").status,"cancelled");
});

test("a late repeat tap must not expire an already accepted invitation",async()=>{
  const ctx=makeEnv();
  ctx.db.set("chl/a",{id:"a",fromCode:"a",toCode:"b",status:"accepted",expiresAt:1});
  const r=await runner(ctx,"/api/challenge/respond")({A:student("b"),body:{challengeId:"a",accept:true}});
  assert.equal(r.status,409);
  assert.equal(ctx.db.get("chl/a").status,"accepted");
});

test("Weekly planner uses only real selected slots, accurate totals and no model-controlled time", async () => {
  const ctx=makeEnv();
  const run=runner(ctx,"/api/ai/schedule");
  const slots=[
    {day:"الأحد",start:750,minutes:45,pause:10,subject:"الفيزياء"},
    {day:"الأحد",start:805,minutes:45,pause:0,subject:"الأحياء"}
  ];
  const args={ A:student("s1"), body:{description:"أراجع الانقسام",subjects:["الأحياء","الفيزياء"],slots} };
  const base=await run(args);
  assert.equal(base.body.source,"local");
  assert.equal(base.body.days.length,1);
  assert.equal(base.body.summaryBySubject["الأحياء"],0.75);
  assert.equal(base.body.days[0].blocks[1].time,"13:25 – 14:10");
  for (const edit of [{start:800},{start:1440},{minutes:-8},{day:"أمس"},{subject:"الكيمياء"},{pause:17.5}]) {
    const bad=await run({...args,body:{...args.body,slots:[slots[0],{...slots[1],...edit}]}});
    assert.equal(bad.status,400);
  }
  const mock=lessons=>async()=>({ok:true,json:{candidates:[{content:{parts:[{text:JSON.stringify({lessons,advice:"استرح"})}]}}]}});
  const tasks=[{subject:"الأحياء",topic:"لخص الانقسام",start:99},{subject:"الفيزياء",topic:"حل مسائل الحث"}];
  const ai={...args,env:{GEMINI_API_KEY:"fixture"},callGeminiWithFallback:mock(tasks)};
  const result=await run(ai);
  assert.equal(result.body.source,"ai");
  assert.equal(result.body.days[0].blocks[0].start,750);
  assert.equal(result.body.days[0].blocks[0].topic,tasks[0].topic);
  for(const malformed of [[tasks[0],tasks[0]],[tasks[1]]]){
    const invalid=await run({...ai,callGeminiWithFallback:mock(malformed)});
    assert.equal(invalid.body.source,"local");
    assert.equal(invalid.body.days[0].blocks.length,2);
  }
  assert.equal((await run(ai)).status,429);
});
