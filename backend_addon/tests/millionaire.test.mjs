// طريق المليون: يختبر مسارات /api/millionaire/* الحقيقية مع قاعدة بيانات وهمية.
import { test } from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker, call } from "./harness.mjs";

const ANS = {};
function seed(db) {
  for (let i = 0; i < 20; i++) {
    const opts = ["أ" + i, "ب" + i, "ج" + i, "د" + i];
    const ans = i % 4;
    ANS["سؤال " + i] = opts[ans];
    db.seed("qbk", "m" + i, { id: "m" + i, subject: "كيمياء", chapter: "ف1", type: "mcq", t: "سؤال " + i, opts, ans, pts: 10 });
  }
  for (let i = 0; i < 3; i++) db.seed("qbk", "f" + i, { id: "f" + i, subject: "قليلة", chapter: "ف1", type: "mcq", t: "قليل " + i, opts: ["1", "2", "3", "4"], ans: 0, pts: 10 });
}
async function begin(role = "student") {
  const { db, env } = makeApp();
  seed(db);
  const worker = await loadWorker();
  const r = await call(worker, env, role, "POST", "/api/millionaire/start", { subject: "كيمياء", options: 4 });
  return { worker, env, r, post: (a, b) => call(worker, env, role, "POST", "/api/millionaire/" + a, b) };
}
const right = (g) => g.question.opts.indexOf(ANS[g.question.t]);

test("المليون: البداية 15 سؤالاً بلا إجابة صحيحة في الرد", async () => {
  const { r } = await begin();
  assert.equal(r.status, 200);
  assert.equal(r.json.prizes.length, 15);
  assert.equal(r.json.question.opts.length, 4);
  assert.equal(r.json.question.ans, undefined);
  assert.equal(JSON.stringify(r.json).includes("\"ans\""), false);
});

test("المليون: مواضيع أقل من 15 سؤالاً ترفض البدء", async () => {
  const { worker, env } = await begin();
  const r = await call(worker, env, "student", "POST", "/api/millionaire/start", { subject: "قليلة" });
  assert.equal(r.status, 400);
});

test("المليون: المساعدات مرة واحدة وصحيحة", async () => {
  const { r, post } = await begin();
  const id = r.json.id, good = right(r.json);
  const f = await post("lifeline", { id, type: "fifty" });
  assert.equal(f.json.question.hidden.length, 2);
  assert.equal(f.json.question.hidden.includes(good), false);
  assert.equal((await post("lifeline", { id, type: "fifty" })).status, 409);
  const a = await post("lifeline", { id, type: "audience" });
  assert.equal(a.json.votes.reduce((x, y) => x + y, 0), 100);
  assert.equal(a.json.votes[good], Math.max(...a.json.votes));
  const c = await post("lifeline", { id, type: "friend" });
  assert.ok(c.json.friend.includes(ANS[r.json.question.t]));
});

test("المليون: خطأ مبكر يُنهي اللعبة بلا رصيد ولا تعاد", async () => {
  const { r, post } = await begin();
  const w = await post("answer", { id: r.json.id, choice: (right(r.json) + 1) % 4 });
  assert.equal(w.json.done, true);
  assert.equal(w.json.won, 0);
  assert.equal((await post("answer", { id: r.json.id, choice: 0 })).status, 409);
});

test("المليون: جلسة غيرك لا تُفتح، والمرحلة الآمنة تحفظ 1000", async () => {
  const { worker, env, r, post } = await begin();
  const id = r.json.id;
  assert.equal((await call(worker, env, "teacher", "POST", "/api/millionaire/answer", { id, choice: 0 })).status, 404);
  let g = r.json;
  for (let i = 0; i < 5; i++) g = (await post("answer", { id, choice: right(g) })).json;
  const w = await post("answer", { id, choice: (right(g) + 1) % 4 });
  assert.equal(w.json.won, 1000);
});

test("المليون: الفوز بالمليون يدخل لوحة الصدارة", async () => {
  const { worker, env, r, post } = await begin();
  let g = r.json;
  for (let i = 0; i < 15; i++) g = (await post("answer", { id: r.json.id, choice: right(g) })).json;
  assert.equal(g.won, 1000000);
  const lb = await call(worker, env, "student", "GET", "/api/millionaire/leaderboard");
  assert.equal(lb.json.rows.length, 1);
  assert.equal(lb.json.rows[0].wins, 1);
});
