import test from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker, mkToken } from "./harness.mjs";

test("Observability: /api/* responses include x-request-id and server-timing headers", async () => {
  const { env } = makeApp();
  const worker = await loadWorker();
  const r = await worker.fetch(
    new Request("https://app.test/api/login", {
      method: "POST",
      headers: { "content-type": "application/json", "CF-Connecting-IP": "1.1.1.1" },
      body: "{}",
    }),
    env
  );
  assert.ok(r.headers.get("x-request-id"), "x-request-id header must be present");
  assert.match(r.headers.get("server-timing") || "", /^total;dur=\d+$/);
});

test("Idempotency-Key: duplicate POST returns cached response with x-idempotent-replay", async () => {
  const { env } = makeApp();
  const worker = await loadWorker();
  const key = "idem-test-key-12345678";
  const cookie = "__Host-session="+mkToken({r:"student",c:"student1",e:Date.now()+60000});
  const mkReq = () =>
    new Request("https://app.test/api/prefs", {
      method: "POST",
      headers: {
        "content-type": "application/json",
        "CF-Connecting-IP": "1.1.1.1",
        cookie, "idempotency-key": key,
      },
      body: "{}",
    });

  const r1 = await worker.fetch(mkReq(), env);
  assert.equal(r1.status, 200);
  const d1 = await r1.json();
  assert.equal(r1.headers.get("x-idempotent-replay"), null);

  const r2 = await worker.fetch(mkReq(), env);
  assert.equal(r2.status, 200);
  assert.equal(r2.headers.get("x-idempotent-replay"), "true");
  const d2 = await r2.json();
  assert.deepEqual(d2,d1);
  assert.equal(d2.ok,true);
});

test("Observability: /api/health returns latency, cache stats, and circuit breaker snapshot", async () => {
  const { env } = makeApp();
  const worker = await loadWorker();
  const r = await worker.fetch(
    new Request("https://app.test/api/health", {
      method: "GET",
      headers: { "x-admin-key": env.WEBHOOK_SECRET },
    }),
    env
  );
  assert.equal(r.status, 200);
  const body = await r.json();
  assert.equal(typeof body.firestoreMs, "number");
  assert.equal(typeof body.telegramMs, "number");
  assert.ok(body.cache && typeof body.cache.memSize === "number");
  assert.ok(body.circuits && typeof body.circuits === "object");
});

test("Chat: student-teacher chat (/api/chat/send) has no rate limit for >20 messages", async () => {
  const { env } = makeApp();
  const worker = await loadWorker();
  const { call } = await import("./harness.mjs");
  for (let i = 0; i < 25; i++) {
    const res = await call(worker, env, "student", "POST", "/api/chat/send", {
      room: "d_student1",
      t: "رسالة رقم " + i,
    });
    assert.equal(res.status, 200);
  }
});
