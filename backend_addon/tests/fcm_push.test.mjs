import test from "node:test";
import assert from "node:assert/strict";
import { loadWorker, makeApp, call } from "./harness.mjs";

const worker = await loadWorker();

test("FCM: تسجيل وإلغاء تسجيل رمز الإشعارات للطالب وحظر الضيف والرمز غير الصالح", async () => {
  const { db, env } = makeApp();

  // ضيف مرفوض
  const guestRes = await call(worker, env, "guest", "POST", "/api/push/register", { token: "fcm_token_valid_1234567890" });
  assert.equal(guestRes.status, 403);

  // رمز قصير مرفوض
  const badRes = await call(worker, env, "student", "POST", "/api/push/register", { token: "short" });
  assert.equal(badRes.status, 400);

  // تسجيل 6 رموز: يُحفظ أحدث 5 دون تكرار
  for (let i = 1; i <= 6; i++) {
    const r = await call(worker, env, "student", "POST", "/api/push/register", { token: `fcm_device_token_number_${i}_0000000` });
    assert.equal(r.status, 200);
  }
  await call(worker, env, "student", "POST", "/api/push/register", { token: "fcm_device_token_number_6_0000000" });

  const u1 = db.store.get("usr/student1");
  assert.equal(u1.fcmTokens.length, 5);
  assert.equal(u1.fcmTokens[0], "fcm_device_token_number_6_0000000");
  assert.ok(!u1.fcmTokens.includes("fcm_device_token_number_1_0000000"));

  // إلغاء تسجيل رمز
  const unreg = await call(worker, env, "student", "POST", "/api/push/unregister", { token: "fcm_device_token_number_6_0000000" });
  assert.equal(unreg.status, 200);
  const u2 = db.store.get("usr/student1");
  assert.equal(u2.fcmTokens.length, 4);
  assert.ok(!u2.fcmTokens.includes("fcm_device_token_number_6_0000000"));
});

test("FCM: إرسال إشعار فوري عند تصحيح الدرجة وحذف الرمز المنتهي تلقائياً", async () => {
  const { db, env } = makeApp();
  await call(worker, env, "owner", "POST", "/api/group", { id: "g1", name: "شعبة أ", graders: ["grader1"] });
  db.seed("usr", "student1", {
    code: "student1",
    name: "علي",
    role: "student",
    locked: false,
    gids: ["g1"], grd: "grader1",
    exp: Date.now() + 86400000,
    fcmTokens: ["valid_fcm_token_aaaaaaaaaaaaaaaa", "dead_fcm_token_bbbbbbbbbbbbbbbb"],
  });
  db.seed("exm", "e1", { id: "e1", title: "امتحان الكيمياء", gids: ["g1"], grd: "grader1", start: Date.now() - 3600000, mins: 60, qs: [{ max: 10 }], by: "owner" });
  db.seed("sub", "e1__student1", { exam: "e1", code: "student1", name: "علي", done: true, pages: ["f/p1"] });

  const fcmRequests = [];
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init = {}) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("fcm.googleapis.com")) {
      const body = JSON.parse(init.body);
      fcmRequests.push(body);
      if (body.message.token === "dead_fcm_token_bbbbbbbbbbbbbbbb") {
        return new Response(JSON.stringify({ error: { status: "NOT_FOUND", details: [{ errorCode: "UNREGISTERED" }] } }), { status: 404 });
      }
      return new Response(JSON.stringify({ name: "projects/test-proj/messages/m1" }), { status: 200 });
    }
    return origFetch(input, init);
  };

  try {
    const r = await call(worker, env, "grader", "POST", "/api/grade", {
      exam: "e1",
      code: "student1",
      scores: [9.5],
      comment: "ممتاز",
    });
    assert.equal(r.status, 200);
    assert.equal(fcmRequests.length, 2);
    assert.ok(fcmRequests[0].message.notification.title.includes("امتحان الكيمياء"));
    assert.equal(fcmRequests[0].message.data.type, "grade");
    // الرمز الميت تم حذفه تلقائياً وبقي الرمز الصالح فقط
    const updatedUser = db.store.get("usr/student1");
    assert.deepEqual(updatedUser.fcmTokens, ["valid_fcm_token_aaaaaaaaaaaaaaaa"]);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("FCM: إرسال إشعار لموضوع students عند نشر تبليغ جديد", async () => {
  const { env } = makeApp();
  const fcmRequests = [];
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init = {}) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("fcm.googleapis.com")) {
      fcmRequests.push(JSON.parse(init.body));
      return new Response(JSON.stringify({ name: "projects/test-proj/messages/m2" }), { status: 200 });
    }
    return origFetch(input, init);
  };

  try {
    const r = await call(worker, env, "owner", "POST", "/api/news/add", {
      t: "تم تأجيل الامتحان إلى غداً الساعة 8 مساءً",
    });
    assert.equal(r.status, 200);
    assert.equal(fcmRequests.length, 1);
    assert.equal(fcmRequests[0].message.topic, "students");
    assert.equal(fcmRequests[0].message.data.type, "news");
  } finally {
    globalThis.fetch = origFetch;
  }
});
