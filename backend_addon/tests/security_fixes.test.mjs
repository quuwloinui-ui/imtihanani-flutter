import test from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker } from "./harness.mjs";

const post = (worker, env, path, body, ip) =>
  worker.fetch(new Request("https://app.test" + path, {
    method: "POST",
    headers: { "content-type": "application/json", "CF-Connecting-IP": ip },
    body: JSON.stringify(body),
  }), env);

function withGoogle(aud) {
  const base = globalThis.fetch;
  globalThis.fetch = async (input, init) => {
    const u = String(typeof input === "string" ? input : input.url);
    if (u.startsWith("https://oauth2.googleapis.com/tokeninfo?id_token="))
      return new Response(JSON.stringify({ sub: "1234567890123", aud, email: "a@b.c", email_verified: "true", name: "T" }), { status: 200 });
    return base(input, init);
  };
}

test("Google login: يفشل بأمان إن لم يُضبط معرّف العميل", async () => {
  const { env } = makeApp(); const w = await loadWorker();
  withGoogle("client-1");
  const r = await post(w, env, "/api/login/google", { idToken: "x" }, "2.2.2.1");
  assert.equal(r.status, 503);
});

test("Google login: يرفض رمزاً صادراً لتطبيق آخر (aud مختلف)", async () => {
  const { env } = makeApp(); env.GOOGLE_SERVER_CLIENT_ID = "client-1"; const w = await loadWorker();
  withGoogle("other-app");
  const r = await post(w, env, "/api/login/google", { idToken: "x" }, "2.2.2.2");
  assert.equal(r.status, 401);
});

test("Google login: يقبل الرمز عند تطابق aud", async () => {
  const { env } = makeApp(); env.GOOGLE_SERVER_CLIENT_ID = "client-1"; const w = await loadWorker();
  withGoogle("client-1");
  const r = await post(w, env, "/api/login/google", { idToken: "x" }, "2.2.2.3");
  assert.equal(r.status, 200);
});

test("المالك لا يُقفل بمحاولات خاطئة من عناوين أخرى", async () => {
  const { env } = makeApp(); const w = await loadWorker();
  for (let i = 0; i < 8; i++) await post(w, env, "/api/login", { c: "owner", n: "wrong" }, "3.3.3." + i);
  const ok = await post(w, env, "/api/login", { c: "owner", n: env.OWNER_PASS }, "3.3.3.99");
  assert.equal(ok.status, 200);
});

test("المصحح بلا كلمة مرور يدخل بالوضع الاعتيادي بالاسم", async () => {
  const { db, env } = makeApp(); const w = await loadWorker();
  db.seed("usr", "gr_legacy", { name: "علي حسن", role: "grader", locked: false, gids: [] });
  assert.equal((await post(w, env, "/api/login", { c: "gr_legacy", n: "علي حسن" }, "4.4.4.6")).status, 401); // الدخول بالاسم معطّل افتراضياً
  env.LEGACY_GRADER_NAME_LOGIN = "1";
  const ok = await post(w, env, "/api/login", { c: "gr_legacy", n: "علي حسن" }, "4.4.4.4");
  assert.equal(ok.status, 200);
  const badRes = await post(w, env, "/api/login", { c: "gr_legacy", n: "اسم خطأ" }, "4.4.4.5");
  assert.equal(badRes.status, 401);
});

test("إنشاء الضيوف محدود لكل IP", async () => {
  const { env } = makeApp(); const w = await loadWorker();
  const codes = [];
  for (let i = 0; i < 7; i++) codes.push((await post(w, env, "/api/login/guest", {}, "5.5.5.5")).status);
  assert.equal(codes.filter((c) => c === 200).length, 5);
  assert.equal(codes[6], 429);
});

test("GET /api/bank/qa لا يسرب الإجابات للطلاب حتى بدون paged=1", async () => {
  const { db, env } = makeApp(); const w = await loadWorker();
  db.seed("qbk", "q_secret_1", { id: "q_secret_1", subject: "الكيمياء", chapter: "الأول", type: "mcq", t: "سؤال؟", opts: ["أ", "ب"], ans: 1, modelAnswer: "ب لأن...", pts: 10 });
  withGoogle("client-1");
  env.GOOGLE_SERVER_CLIENT_ID = "client-1";
  const gr = await post(w, env, "/api/login/google", { idToken: "x" }, "6.6.6.1");
  const cookie = (gr.headers.get("set-cookie") || "").split(";")[0];
  assert.ok(cookie);
  const res = await w.fetch(new Request("https://app.test/api/bank/qa?subject=" + encodeURIComponent("الكيمياء"), {
    headers: { cookie },
  }), env);
  assert.equal(res.status, 200);
  const data = await res.json();
  assert.equal(data.questions.length, 1);
  assert.equal(data.questions[0].ans, undefined);
  assert.equal(data.questions[0].modelAnswer, undefined);
});

test("المصحح لا يستطيع مسح غرفة الدردشة عبر /api/chat/clear", async () => {
  const { db, env } = makeApp(); const w = await loadWorker();
  db.seed("usr", "gr_chat_1", { name: "مصحح دردشة", role: "grader", locked: false, gids: ["g1"] });
  env.LEGACY_GRADER_NAME_LOGIN = "1";
  const lr = await post(w, env, "/api/login", { c: "gr_chat_1", n: "مصحح دردشة" }, "6.6.6.2");
  assert.equal(lr.status, 200);
  const cookie = (lr.headers.get("set-cookie") || "").split(";")[0];
  const res = await w.fetch(new Request("https://app.test/api/chat/clear", {
    method: "POST",
    headers: { "content-type": "application/json", cookie },
    body: JSON.stringify({ room: "g_g1" }),
  }), env);
  assert.equal(res.status, 403);
});

test("الملفات الداخلية للباك اند محجوبة عبر ASSETS (404)", async () => {
  const { env } = makeApp(); const w = await loadWorker();
  const r1 = await w.fetch(new Request("https://app.test/src/01_core_helpers.part.js"), env);
  const r2 = await w.fetch(new Request("https://app.test/wrangler.toml"), env);
  assert.equal(r1.status, 404);
  assert.equal(r2.status, 404);
});

test("توليد كود التفعيل وتفعيله متطابقان في حالة الأحرف ويُعلَّم actcode كمستخدم", async () => {
  const origFetch = globalThis.fetch;
  try {
    const { db, env } = makeApp(); const w = await loadWorker();
    withGoogle("client-1");
    env.GOOGLE_SERVER_CLIENT_ID = "client-1";
    const gr = await post(w, env, "/api/login/google", { idToken: "x" }, "7.7.7.1");
    assert.equal(gr.status, 200);
    const stCookie = (gr.headers.get("set-cookie") || "").split(";")[0];
    const stUser = (await gr.json()).user;

    const adm = await post(w, env, "/api/login", { c: "admin", n: env.ADMIN_PASS }, "7.7.7.10");
    assert.equal(adm.status, 200);
    const admCookie = (adm.headers.get("set-cookie") || "").split(";")[0];

    const genRes = await w.fetch(new Request("https://app.test/api/subscription/generate-code", {
      method: "POST",
      headers: { "content-type": "application/json", cookie: admCookie },
      body: JSON.stringify({ code: stUser.code }),
    }), env);
    assert.equal(genRes.status, 200);
    const genData = await genRes.json();
    assert.equal(genData.monthlyCode, genData.monthlyCode.toUpperCase());

    const redRes = await w.fetch(new Request("https://app.test/api/subscription/redeem", {
      method: "POST",
      headers: { "content-type": "application/json", cookie: stCookie },
      body: JSON.stringify({ code: genData.monthlyCode.toLowerCase() }),
    }), env);
    assert.equal(redRes.status, 200);
    const redRes2 = await w.fetch(new Request("https://app.test/api/subscription/redeem", {
      method: "POST",
      headers: { "content-type": "application/json", cookie: stCookie },
      body: JSON.stringify({ code: genData.monthlyCode.toLowerCase() }),
    }), env);
    assert.equal(redRes2.status, 400);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("الضيف مقيّد بالتصحيح الكتابي عبر /api/bank/check ولا يكرر استهلاك الذكاء الاصطناعي", async () => {
  const { db, env } = makeApp(); const w = await loadWorker();
  db.seed("qbk", "q_wr_1", { id: "q_wr_1", subject: "الكيمياء", type: "written", t: "عرف طاقة كبس", opts: [], ans: 0, modelAnswer: "دالة حالة ثرموداينمكية", pts: 10 });
  const gRes = await post(w, env, "/api/login/guest", {}, "7.7.7.2");
  assert.equal(gRes.status, 200);
  const gCookie = (gRes.headers.get("set-cookie") || "").split(";")[0];

  const r1 = await w.fetch(new Request("https://app.test/api/bank/check", {
    method: "POST",
    headers: { "content-type": "application/json", cookie: gCookie, "cf-connecting-ip": "7.7.7.2" },
    body: JSON.stringify({ id: "q_wr_1", answer: "دالة حالة" }),
  }), env);
  assert.equal(r1.status, 200);

  const r2 = await w.fetch(new Request("https://app.test/api/bank/check", {
    method: "POST",
    headers: { "content-type": "application/json", cookie: gCookie, "cf-connecting-ip": "7.7.7.2" },
    body: JSON.stringify({ id: "q_wr_1", answer: "دالة حالة أخرى" }),
  }), env);
  assert.equal(r2.status, 429);
});

test("غرفة الدراسة ترفض دعوة غير الطلاب أو الحسابات المقفلة", async () => {
  const origFetch = globalThis.fetch;
  try {
    const { db, env } = makeApp(); const w = await loadWorker();
    withGoogle("client-1");
    env.GOOGLE_SERVER_CLIENT_ID = "client-1";
    db.seed("usr", "gr_sr_1", { code: "gr_sr_1", name: "مصحح 1", role: "grader", locked: false });
    const gr = await post(w, env, "/api/login/google", { idToken: "x" }, "7.7.7.3");
    assert.equal(gr.status, 200);
    const stCookie = (gr.headers.get("set-cookie") || "").split(";")[0];
    const res = await w.fetch(new Request("https://app.test/api/study-room/create", {
      method: "POST",
      headers: { "content-type": "application/json", cookie: stCookie },
      body: JSON.stringify({ title: "مذاكرة", friendCodes: ["gr_sr_1"] }),
    }), env);
    assert.equal(res.status, 404);
  } finally {
    globalThis.fetch = origFetch;
  }
});

test("حجب ملفات المشروع الحساسة (_worker.js و firestore.rules و lib/) عبر ASSETS", async () => {
  const { env } = makeApp(); const w = await loadWorker();
  for (const path of ["/_worker.js", "/firestore.rules", "/firebase.json", "/lib/main.dart", "/FINAL_REPORT.md"]) {
    const r = await w.fetch(new Request("https://app.test" + path), env);
    assert.equal(r.status, 404, "Expected 404 for " + path);
  }
});
