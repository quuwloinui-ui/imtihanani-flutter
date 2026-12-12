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
