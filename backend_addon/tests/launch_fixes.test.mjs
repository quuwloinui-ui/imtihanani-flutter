import test from "node:test";
import assert from "node:assert/strict";
import worker from "../_worker.js";
import { makeApp, call } from "./harness.mjs";

test("Launch: /api/health يعرض storage=r2 عند ربط R2", async () => {
  const { env } = makeApp();
  env.R2 = {
    get: async () => null,
    put: async () => {},
    delete: async () => {},
    list: async () => ({ objects: [], truncated: false }),
  };
  const res = await worker.fetch(
    new Request("https://app.test/api/health", {
      headers: { "x-admin-key": env.WEBHOOK_SECRET },
    }),
    env,
    {},
  );
  assert.equal(res.status, 200);
  const json = await res.json();
  assert.equal(json.storage, "r2");
});

test("Launch: حذف الحساب ثم إعادة الدخول بـ Google لا يمنح تجربة جديدة ويحفظ الاشتراك والإيقاف", async () => {
  const { db, env } = makeApp();
  env.GOOGLE_SERVER_CLIENT_ID = "web-client-123";
  const sub = "109876543210987654321";
  const pastTrial = Date.now() - 10000;
  const futureSub = Date.now() + 86400000;

  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("oauth2.googleapis.com/tokeninfo")) {
      return new Response(
        JSON.stringify({
          iss: "https://accounts.google.com",
          sub,
          aud: "web-client-123",
          email: "student@example.com",
          email_verified: true,
          name: "طالب تجريبي",
        }),
        { status: 200 },
      );
    }
    return origFetch(input, init);
  };

  try {
    // 1. تسجيل الدخول الأول: يمنح 3 ساعات تجربة
    const r1 = await call(worker, env, null, "POST", "/api/login/google", { idToken: "tok1" });
    assert.equal(r1.status, 200);
    const code = r1.json.user.code;
    assert.ok(r1.json.user.exp > Date.now());

    // محاكاة انتهاء التجربة ووجود اشتراك مدفوع
    const uDoc = db.store.get("usr/" + code);
    uDoc.trialEnd = pastTrial;
    uDoc.subEnd = futureSub;
    uDoc.exp = futureSub;

    // 2. حذف الحساب
    const delRes = await call(worker, env, "student", "POST", "/api/account/delete", {}, { code, generation:uDoc.sessionGeneration, name: "طالب تجريبي" });
    assert.equal(delRes.status, 200);
    assert.equal(db.store.get("usr/" + code), undefined);

    // 3. إعادة التسجيل بنفس حساب Google: لا تجربة جديدة ويحتفظ بـ subEnd
    const r2 = await call(worker, env, null, "POST", "/api/login/google", { idToken: "tok2" });
    assert.equal(r2.status, 200);
    assert.equal(r2.json.user.trialEnd, pastTrial);
    assert.equal(r2.json.user.subEnd, futureSub);
    assert.equal(r2.json.user.exp, futureSub);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("Launch: /api/account/delete يمسح التسليمات وصور R2 وpgi والرسائل والاعتراضات والمسابقات والطلبات والأكواد والعضويات ويعالج الأسماء", async () => {
  const { db, env } = makeApp();
  const deletedR2Keys = [];
  env.R2 = {
    get: async () => null,
    put: async () => {},
    delete: async (k) => {
      deletedR2Keys.push(k);
    },
    list: async () => ({ objects: [], truncated: false }),
  };

  const c = "student_del";
  const token = "fcm_token_for_deleted_student_123456";
  db.seed("usr", c, { code: c, name: "أحمد", role: "student", locked: false, gids: ["g1"], fcmTokens: [], exp: Date.now() + 86400000 });
  await call(worker, env, "student", "POST", "/api/push/register", { token }, { code: c });
  db.seed("sub", "ex1__" + c, { exam: "ex1", code: c, pages: ["p/ex1/" + c + "/0.jpg", "f/pg1|1700000000|1"] });
  db.seed("pgi", "pg1", { d: "abc" });
  db.seed("msg", "m1", { room: "g_g1", c, n: "أحمد", t: "مرحبا", img: "cimg1" });
  db.seed("cimg", "cimg1", { d: "xyz" });
  db.seed("obj", "ex1__" + c, { exam: "ex1", code: c, text: "اعتراض" });
  db.seed("qzs", "q1__" + c, { quiz: "q1", code: c, score: 5 });
  db.seed("subreq", "sr1", { code: c, status: "pending" });
  db.seed("frndreq", "fr1", { fromCode: c, toCode: "student2" });
  db.seed("actcode", "CODE1234", { code: "CODE1234", targetUser: c, used: false });
  db.seed("mem", c + "__g1", { student: c, group: "g1" });
  const extraFriends = Array.from({ length: 40 }, (_, idx) => ({ code: "fr_" + idx, name: "صديق " + idx }));
  extraFriends.forEach((f) => db.seed("frnd", f.code, { list: [{ code: c, name: "أحمد" }] }));
  db.seed("frnd", c, { list: [{ code: "student2", name: "سارة" }, ...extraFriends] });
  db.seed("frnd", "student2", { list: [{ code: c, name: "أحمد" }, { code: "student3", name: "علي" }] });
  db.seed("chl", "ch1", { fromCode: c, fromName: "أحمد", toCode: "student2", toName: "سارة" });
  db.seed("srm", "srm1", { hostCode: c, hostName: "أحمد", members: [{ code: c, name: "أحمد" }, { code: "student2", name: "سارة" }], pending: [{ code: c, name: "أحمد" }] });

  const res = await call(worker, env, "student", "POST", "/api/account/delete", {}, { code: c, name: "أحمد" });
  assert.equal(res.status, 200);
  assert.deepEqual(deletedR2Keys, ["p/ex1/" + c + "/0.jpg"]);
  assert.equal(db.store.get("pgi/pg1"), undefined);
  assert.equal(db.store.get("sub/ex1__" + c), undefined);
  assert.equal(db.store.get("msg/m1"), undefined);
  assert.equal(db.store.get("cimg/cimg1"), undefined);
  assert.equal(db.store.get("obj/ex1__" + c), undefined);
  assert.equal(db.store.get("qzs/q1__" + c), undefined);
  assert.equal(db.store.get("subreq/sr1"), undefined);
  assert.equal(db.store.get("frndreq/fr1"), undefined);
  assert.equal(db.store.get("actcode/CODE1234"), undefined);
  assert.equal(db.store.get("mem/" + c + "__g1"), undefined);
  assert.equal(db.store.get("frnd/" + c), undefined);
  assert.deepEqual(db.store.get("frnd/student2").list, [{ code: "student3", name: "علي" }]);
  assert.deepEqual(db.store.get("frnd/fr_39").list, []);
  assert.equal(db.store.get("usr/" + c), undefined);
  assert.equal(db.store.get("chl/ch1").fromName, "حساب محذوف");
  assert.equal(db.store.get("srm/srm1").hostName, "حساب محذوف");
  assert.equal(db.store.get("srm/srm1").members[0].name, "حساب محذوف");
  assert.equal(db.store.get("srm/srm1").pending.length, 0);
});

test("Launch: صفحة /privacy موحّدة وتذكر البريد وGemini والأعطال والإشعارات والحذف", async () => {
  const { env } = makeApp();
  const res = await worker.fetch(new Request("https://example.com/privacy"), env, {});
  assert.equal(res.status, 200);
  const html = await res.text();
  assert.ok(html.includes("البريد الإلكتروني"));
  assert.ok(html.includes("Gemini API"));
  assert.ok(html.includes("تقارير الأعطال"));
  assert.ok(html.includes("FCM Push Token"));
  assert.ok(html.includes("حسابي ← حذف الحساب"));
  assert.ok(html.includes("SHA-256"));
});

test("Launch: رسالة انتهاء التجربة لنسخة Google Play محايدة بدون ذكر الاشتراك الشهري", async () => {
  const { db, env } = makeApp();
  env.GOOGLE_SERVER_CLIENT_ID = "web-client-123";
  const sub = "999888777666";
  const origFetch = globalThis.fetch;
  globalThis.fetch = async (input, init) => {
    const url = typeof input === "string" ? input : input.url;
    if (url.includes("oauth2.googleapis.com/tokeninfo")) {
      return new Response(
        JSON.stringify({ iss: "https://accounts.google.com", sub, aud: "web-client-123", email: "e@x.com", email_verified: true, name: "طالب" }),
        { status: 200 },
      );
    }
    return origFetch(input, init);
  };
  try {
    const loginRes = await worker.fetch(
      new Request("https://app.test/api/login/google", {
        method: "POST",
        headers: { "content-type": "application/json", "CF-Connecting-IP": "1.1.1.1" },
        body: JSON.stringify({ idToken: "tok_exp" }),
      }),
      env,
    );
    const setCookie = loginRes.headers.get("set-cookie") || "";
    const cookieVal = setCookie.split(";")[0];
    const loginJson = await loginRes.json();
    const uDoc = db.store.get("usr/" + loginJson.user.code);
    uDoc.trialEnd = Date.now() - 5000;
    uDoc.subEnd = 0;
    uDoc.exp = Date.now() - 5000;

    const r = await worker.fetch(
      new Request("https://app.test/api/exams", {
        headers: { cookie: cookieVal, "X-Play-Build": "1" },
      }),
      env,
    );
    assert.equal(r.status, 403);
    const j = await r.json();
    assert.equal(j.code, "SUBSCRIPTION_REQUIRED");
    assert.ok(!j.error.includes("الاشتراك الشهري"));
  } finally {
    globalThis.fetch = origFetch;
  }
});
