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

test("FCM: /api/health يتحقق من جاهزية FCM و400 INVALID_ARGUMENT يحذف الرمز الميت", async () => {
  const { db, env } = makeApp();
  const res = await worker.fetch(
    new Request("https://app.test/api/health", { headers: { "x-admin-key": env.WEBHOOK_SECRET } }),
    env
  );
  assert.equal(res.status, 200);
  const h = await res.json();
  assert.equal(h.fcm, "ok");

  // عند غياب FIREBASE_KEY يظهر خطأ واضح في health.fcm
  const resNoKey = await worker.fetch(
    new Request("https://app.test/api/health", { headers: { "x-admin-key": env.WEBHOOK_SECRET } }),
    { ...env, FIREBASE_KEY: "" }
  );
  const h2 = await resNoKey.json();
  assert.ok(String(h2.fcm).startsWith("error:"));

  // 400 INVALID_ARGUMENT يحذف الرمز المشوه من الحساب
  await call(worker, env, "owner", "POST", "/api/group", { id: "g1", name: "شعبة أ", graders: ["grader1"] });
  db.seed("usr", "student1", {
    code: "student1",
    name: "علي",
    role: "student",
    locked: false,
    gids: ["g1"],
    grd: "grader1",
    exp: Date.now() + 86400000,
    fcmTokens: ["bad_malformed_token_1234567890"],
  });
  await call(worker, env, "owner", "POST", "/api/exam", { id: "e2", title: "امتحان الفيزياء", gids: ["g1"], start: Date.now() - 3600000, mins: 60, qs: [{ max: 10 }] });
  db.seed("sub", "e2__student1", { exam: "e2", code: "student1", name: "علي", done: true, pages: ["f/p1"] });

  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init = {}) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("fcm.googleapis.com")) {
      return new Response(JSON.stringify({ error: { status: "INVALID_ARGUMENT", message: "The registration token is not a valid FCM registration token" } }), { status: 400 });
    }
    return origFetch(input, init);
  };
  try {
    const gr = await call(worker, env, "grader", "POST", "/api/grade", { exam: "e2", code: "student1", scores: [8], comment: "" });
    assert.equal(gr.status, 200);
    assert.deepEqual(db.store.get("usr/student1").fcmTokens, []);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("FCM: ملكية الرمز — تسجيل نفس الرمز لحساب ثانٍ يزيله من الحساب الأول", async () => {
  const { db, env } = makeApp();
  const sharedToken = "shared_device_fcm_token_999999999";
  const r1 = await call(worker, env, "student", "POST", "/api/push/register", { token: sharedToken }, { code: "student1" });
  assert.equal(r1.status, 200);
  assert.ok(db.store.get("usr/student1").fcmTokens.includes(sharedToken));

  const r2 = await call(worker, env, "student", "POST", "/api/push/register", { token: sharedToken }, { code: "student2" });
  assert.equal(r2.status, 200);
  assert.ok(!db.store.get("usr/student1").fcmTokens.includes(sharedToken));
  assert.ok(db.store.get("usr/student2").fcmTokens.includes(sharedToken));
});

test("FCM: خصوصية مواضيع المجموعات — إشعار دردشة المجموعة لا يسرّب نص الرسالة أو اسم المرسل", async () => {
  const { env } = makeApp();
  await call(worker, env, "owner", "POST", "/api/group", { id: "g9", name: "شعبة الخصوصية" });

  const fcmRequests = [];
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init = {}) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("fcm.googleapis.com")) {
      fcmRequests.push(JSON.parse(init.body));
      return new Response(JSON.stringify({ name: "projects/test-proj/messages/m3" }), { status: 200 });
    }
    return origFetch(input, init);
  };
  try {
    const secretText = "درجاتكم السرية لهذا اليوم هي 99";
    const r = await call(worker, env, "owner", "POST", "/api/chat/send", { room: "g_g9", t: secretText });
    assert.equal(r.status, 200);
    assert.equal(fcmRequests.length, 1);
    const msg = fcmRequests[0].message;
    assert.equal(msg.topic, "group_g9");
    assert.equal(msg.data.type, "chat");
    assert.equal(msg.data.room, "g_g9");
    assert.ok(!msg.notification.title.includes("owner"));
    assert.ok(!msg.notification.body.includes(secretText));
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("FCM: sendPushToStaff يرسل إشعاراً للمالك عند رسالة الطالب في المحادثة الخاصة", async () => {
  const { env } = makeApp();
  const staffToken = "staff_owner_fcm_token_1234567890";
  const reg = await call(worker, env, "owner", "POST", "/api/push/register", { token: staffToken });
  assert.equal(reg.status, 200);

  const fcmRequests = [];
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init = {}) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("fcm.googleapis.com")) {
      fcmRequests.push(JSON.parse(init.body));
      return new Response(JSON.stringify({ name: "projects/test-proj/messages/m4" }), { status: 200 });
    }
    return origFetch(input, init);
  };
  try {
    const r = await call(worker, env, "student", "POST", "/api/chat/send", { room: "d_student1", t: "أستاذ عندي سؤال" });
    assert.equal(r.status, 200);
    assert.equal(fcmRequests.length, 1);
    assert.equal(fcmRequests[0].message.token, staffToken);
    assert.equal(fcmRequests[0].message.data.type, "chat");
    assert.equal(fcmRequests[0].message.data.room, "d_student1");
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("FCM: إعادة التصحيح لا ترسل إشعار درجة مكرراً للطالب", async () => {
  const { env, db } = makeApp();
  await call(worker, env, "owner", "POST", "/api/group", { id: "g1", name: "شعبة أ", graders: ["grader1"] });
  db.seed("usr", "student1", { code: "student1", name: "علي", role: "student", locked: false, gids: ["g1"], grd: "grader1", exp: Date.now() + 86400000, fcmTokens: [] });
  const validToken = "student_regrade_token_1234567890";
  await call(worker, env, "student", "POST", "/api/push/register", { token: validToken });
  await call(worker, env, "owner", "POST", "/api/exam", { id: "ex_regrade", title: "كيمياء إعادة التصحيح", gids: ["g1"], grd: "grader1", start: Date.now() - 3600000, mins: 60, qs: [{ max: 10 }] });
  db.seed("sub", "ex_regrade__student1", { exam: "ex_regrade", code: "student1", name: "علي", done: true, pages: ["f/p1"] });

  const fcmRequests = [];
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init = {}) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("fcm.googleapis.com")) {
      fcmRequests.push(JSON.parse(init.body));
      return new Response(JSON.stringify({ name: "projects/test-proj/messages/m5" }), { status: 200 });
    }
    return origFetch(input, init);
  };
  try {
    const g1 = await call(worker, env, "grader", "POST", "/api/grade", { exam: "ex_regrade", code: "student1", scores: [8], comment: "جيد" });
    assert.equal(g1.status, 200);
    assert.equal(fcmRequests.length, 1);

    const g2 = await call(worker, env, "grader", "POST", "/api/grade", { exam: "ex_regrade", code: "student1", scores: [9], comment: "ممتاز" });
    assert.equal(g2.status, 200);
    assert.equal(fcmRequests.length, 1);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("FCM: تهدئة إشعارات الموظفين تمنع الإزعاج عند رسائل الطالب المتتالية", async () => {
  const { env } = makeApp();
  const staffToken = "staff_cooldown_token_1234567890";
  await call(worker, env, "owner", "POST", "/api/push/register", { token: staffToken });

  const fcmRequests = [];
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init = {}) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("fcm.googleapis.com")) {
      fcmRequests.push(JSON.parse(init.body));
      return new Response(JSON.stringify({ name: "projects/test-proj/messages/m6" }), { status: 200 });
    }
    return origFetch(input, init);
  };
  try {
    await call(worker, env, "student", "POST", "/api/chat/send", { room: "d_student2", t: "رسالة 1" }, { code: "student2" });
    await call(worker, env, "student", "POST", "/api/chat/send", { room: "d_student2", t: "رسالة 2" }, { code: "student2" });
    assert.equal(fcmRequests.length, 1);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("FCM: اعتراضان من طالبين مختلفين على نفس الامتحان خلال دقيقتين يرسلان إشعارين للموظفين", async () => {
  const { env, db } = makeApp();
  const staffToken = "staff_obj_token_123456789012345";
  await call(worker, env, "owner", "POST", "/api/push/register", { token: staffToken });
  await call(worker, env, "owner", "POST", "/api/group", { id: "g1", name: "شعبة أ" });
  await call(worker, env, "owner", "POST", "/api/exam", { id: "ex_obj", title: "امتحان الاعتراض", gids: ["g1"], start: Date.now() - 3600000, mins: 60, qs: [{ max: 10 }] });
  db.seed("usr", "student1", { code: "student1", name: "طالب 1", role: "student", locked: false, gids: ["g1"], exp: Date.now() + 86400000 });
  db.seed("usr", "student2", { code: "student2", name: "طالب 2", role: "student", locked: false, gids: ["g1"], exp: Date.now() + 86400000 });
  db.seed("sub", "ex_obj__student1", { exam: "ex_obj", code: "student1", name: "طالب 1", done: true, graded: true, total: 7 });
  db.seed("sub", "ex_obj__student2", { exam: "ex_obj", code: "student2", name: "طالب 2", done: true, graded: true, total: 6 });

  const fcmRequests = [];
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init = {}) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("fcm.googleapis.com")) {
      fcmRequests.push(JSON.parse(init.body));
      return new Response(JSON.stringify({ name: "projects/test-proj/messages/m7" }), { status: 200 });
    }
    return origFetch(input, init);
  };
  try {
    const o1 = await call(worker, env, "student", "POST", "/api/obj", { exam: "ex_obj", q: 1, text: "أرجو مراجعة السؤال 1" }, { code: "student1" });
    const o2 = await call(worker, env, "student", "POST", "/api/obj", { exam: "ex_obj", q: 1, text: "أرجو مراجعة السؤال 1 أيضاً" }, { code: "student2" });
    assert.equal(o1.status, 200);
    assert.equal(o2.status, 200);
    assert.equal(fcmRequests.length, 2);
  } finally {
    globalThis.fetch = origFetch;
  }
});
