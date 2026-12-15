import test from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker, call } from "./harness.mjs";

const worker = await loadWorker();

function seedStudent(db, code, name, prov) {
  db.seed("usr", code, {
    name,
    role: "student",
    prov,
    sub: true,
    exp: Date.now() + 9e11,
    subEnd: Date.now() + 9e11,
    trialEnd: Date.now() + 9e11,
    locked: false,
  });
}

test("Chapter Boss Raid: إطلاق غارة فصل + ضربات متتالية (Combo) حتى إسقاط الزعيم", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "r1", "مهاجم كركوك", "كركوك");

  // الطالب لا يستطيع إنشاء غارة (403)
  const denied = await call(worker, env, "student", "POST", "/api/raid/create", {
    subject: "الفيزياء",
    chapter: "الفصل الأول",
  }, { code: "r1" });
  assert.equal(denied.status, 403);

  // المدير يطلق غارة بطاقة 300 نقطة
  const cRes = await call(worker, env, "owner", "POST", "/api/raid/create", {
    subject: "الفيزياء",
    chapter: "المتسعات",
    bossMaxHp: 300,
    notify: false,
    qs: [
      { id: "rq1", type: "mcq", t: "س1", opts: ["أ", "ب"], ans: 0 },
      { id: "rq2", type: "tf", t: "س2", ans: 0 },
      { id: "rq3", type: "mcq", t: "س3", opts: ["ج", "د"], ans: 0 },
    ],
  });
  assert.equal(cRes.status, 200);
  const raidId = cRes.json.raid.id;
  assert.equal(cRes.json.raid.bossHp, 300);

  // ضربة أولى صحيحة (-100)
  const a1 = await call(worker, env, "student", "POST", "/api/raid/attack", {
    raidId,
    questionId: "rq1",
    answer: 0,
  }, { code: "r1" });
  assert.equal(a1.status, 200);
  assert.equal(a1.json.correct, true);
  assert.equal(a1.json.damage, 100);
  assert.equal(a1.json.raid.bossHp, 200);

  // ضربة ثانية خاطئة -> تصفير الـ Combo
  const a2 = await call(worker, env, "student", "POST", "/api/raid/attack", {
    raidId,
    questionId: "rq2",
    answer: 1,
  }, { code: "r1" });
  assert.equal(a2.json.correct, false);
  assert.equal(a2.json.combo, 0);

  // ضربتان متتاليتان صحيحتان لإسقاط الزعيم
  await call(worker, env, "student", "POST", "/api/raid/attack", {
    raidId,
    questionId: "rq2",
    answer: 0,
  }, { code: "r1" });
  const a4 = await call(worker, env, "student", "POST", "/api/raid/attack", {
    raidId,
    questionId: "rq3",
    answer: 0,
  }, { code: "r1" });
  assert.equal(a4.json.raid.bossHp, 0);
  assert.equal(a4.json.raid.status, "defeated");
});

test("Ministerial Blitz 100s: بدء 100 ثانية + إضافة 3 ثوانٍ للصح وخصم 5 للخطأ + لوحة الصدارة", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "b1", "نور البصرة", "البصرة");

  const startRes = await call(worker, env, "student", "POST", "/api/blitz/start", {
    subject: "شامل وزاري",
  }, { code: "b1" });
  assert.equal(startRes.status, 200);
  assert.equal(startRes.json.timeLeftMs, 100000);
  assert.ok(startRes.json.question);
  const sid = startRes.json.sessionId;
  const q1 = startRes.json.question;

  // إجابة على السؤال الأول (يتحدث العداد والنتيجة)
  const ansRes = await call(worker, env, "student", "POST", "/api/blitz/answer", {
    sessionId: sid,
    questionId: q1.id,
    answer: q1.type === "written" ? "نسبة الشحنة" : 0,
  }, { code: "b1" });
  assert.equal(ansRes.status, 200);
  assert.ok(ansRes.json.deltaSecs === 3 || ansRes.json.deltaSecs === -5);

  const lbRes = await call(worker, env, "student", "GET", "/api/blitz/leaderboard", null, { code: "b1" });
  assert.equal(lbRes.status, 200);
  assert.ok(lbRes.json.leaderboard.length >= 1);
});

test("Iraq Territory Conquest: إعلان غزو علمي + قتال المهاجم والمدافع + احتلال المحافظة على الخريطة", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "k_att", "مهاجم كركوك", "كركوك");
  seedStudent(db, "b_def", "مدافع بغداد", "بغداد");

  // 1) جلب الخريطة (18 محافظة)
  const mapRes = await call(worker, env, "student", "GET", "/api/conquest/map", null, { code: "k_att" });
  assert.equal(mapRes.status, 200);
  assert.equal(mapRes.json.conquest.territories.length, 18);

  // 2) كركوك تعلن غزواً علمياً على بغداد في الفيزياء
  const launchRes = await call(worker, env, "student", "POST", "/api/conquest/launch", {
    targetProv: "بغداد",
    subject: "الفيزياء",
    notify: false,
  }, { code: "k_att" });
  assert.equal(launchRes.status, 200);
  assert.equal(launchRes.json.launched, true);
  const invId = launchRes.json.invasionId;
  const bgd = launchRes.json.conquest.territories.find((t) => t.prov === "بغداد");
  assert.equal(bgd.status, "under_attack");
  assert.ok(bgd.activeInvasion.questions.length > 0);

  // 3) المهاجم (كركوك) يجيب صح على سؤالين
  const ansA = {};
  for (const q of bgd.activeInvasion.questions) {
    if (q.id === "ry_def_1" || q.id === "ry_def_5") ansA[q.id] = 0;
  }
  const f1 = await call(worker, env, "student", "POST", "/api/conquest/fight", {
    invasionId: invId,
    answers: ansA,
  }, { code: "k_att" });
  assert.equal(f1.status, 200);
  assert.equal(f1.json.side, "attacker");
  assert.ok(f1.json.score >= 100);

  // 4) المدافع (بغداد) يخطئ (0 نقطة)
  const f2 = await call(worker, env, "student", "POST", "/api/conquest/fight", {
    invasionId: invId,
    answers: { ry_def_1: 2 },
  }, { code: "b_def" });
  assert.equal(f2.status, 200);
  assert.equal(f2.json.side, "defender");
  assert.equal(f2.json.score, 0);

  // 5) حسم المعركة -> كركوك تحتل بغداد وتتصدر الخريطة (محافظتان)
  const resRes = await call(worker, env, "owner", "POST", "/api/conquest/resolve", {
    invasionId: invId,
  });
  assert.equal(resRes.status, 200);
  const bgdAfter = resRes.json.conquest.territories.find((t) => t.prov === "بغداد");
  assert.equal(bgdAfter.controllerProv, "كركوك");
  assert.equal(bgdAfter.isOccupied, true);
  assert.equal(resRes.json.conquest.dominanceLeaderboard[0].prov, "كركوك");
  assert.equal(resRes.json.conquest.dominanceLeaderboard[0].controlled, 2);
});

test("الغارة: السؤال نفسه لا يضرب الزعيم مرتين لنفس الطالب", async () => {
  const worker = await loadWorker();
  const { env, db } = makeApp();
  seedStudent(db, "r9", "طالب", "كركوك");
  const c = await call(worker, env, "owner", "POST", "/api/raid/create", { subject: "ف", chapter: "ب", bossMaxHp: 1000, notify: false, qs: [{ id: "a", type: "mcq", t: "س", opts: ["أ", "ب"], ans: 0 }, { id: "b", type: "mcq", t: "س2", opts: ["أ", "ب"], ans: 0 }] });
  const hit = () => call(worker, env, "student", "POST", "/api/raid/attack", { raidId: c.json.raid.id, questionId: "a", answer: 0 }, { code: "r9" });
  assert.ok((await hit()).json.damage > 0);
  const again = await hit();
  assert.equal(again.status, 200);
  assert.equal(again.json.damage, 0);
});

test("الأصدقاء: تخمين أكواد الطلاب محدود بالمحاولات الخاطئة يومياً", async () => {
  const worker = await loadWorker();
  const { env, db } = makeApp();
  seedStudent(db, "e1", "طالب", "كركوك");
  const go = (path, body) => call(worker, env, "student", "POST", path, body, { code: "e1" });
  for (let i = 0; i < 12; i++) assert.equal((await go("/api/friends/add", { code: "none" + i })).status, 404);
  for (let i = 0; i < 8; i++) assert.equal((await go("/api/study-room/create", { friendCodes: ["zz" + i] })).status, 404);
  assert.equal((await go("/api/friends/add", { code: "none99" })).status, 429);
});
