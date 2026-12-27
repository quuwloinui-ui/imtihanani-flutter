// @ts-check

// 11) إرسال إشعارات فورية مجانية بالكامل عبر Firebase Cloud Messaging (FCM HTTP v1) باستخدام FIREBASE_KEY
function fcmData(data) {
  const out = {};
  if (data && typeof data === "object") {
    for (const [k, v] of Object.entries(data)) {
      if (v !== undefined && v !== null) out[String(k)] = String(v);
    }
  }
  return out;
}
async function fcmSend(env, target, title, message, data = {}) {
  if (!env.FIREBASE_KEY) return { ok: false, dead: false };
  try {
    const t = await getToken(env);
    const payload = {
      message: {
        ...target,
        notification: { title: String(title || ""), body: String(message || "") },
        data: fcmData(data),
        android: {
          priority: "high",
          notification: { channel_id: "imtihanani_exams_high", sound: "default" },
        },
        apns: { payload: { aps: { sound: "default" } } },
      },
    };
    const r = await fetchWithTimeout(
      "https://fcm.googleapis.com/v1/projects/" + t.project + "/messages:send",
      {
        method: "POST",
        headers: { authorization: "Bearer " + t.token, "content-type": "application/json" },
        body: JSON.stringify(payload),
      },
      8000
    );
    if (r.ok) return { ok: true, dead: false };
    const txt = await r.text().catch(() => "");
    const dead = r.status === 404 || /UNREGISTERED|registration-token-not-registered/i.test(txt) || (r.status === 400 && /INVALID_ARGUMENT/i.test(txt));
    console.error(JSON.stringify({ level: "error", type: "fcm-error", status: r.status, dead }));
    return { ok: false, dead };
  } catch (e) {
    console.error(JSON.stringify({ level: "error", type: "fcm-error", status: 0 }));
    return { ok: false, dead: false };
  }
}
async function googleSubHash(sub) {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("google:" + String(sub || "")));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 40);
}
async function fcmTokenHash(token) {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(String(token || "")));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 40);
}
async function pruneDeadTokens(env,col,id,field,dead) {
  try {
    const current = await versionedDoc(env,col,id);
    if (!Array.isArray(current.value?.[field])) return;
    const tokens = current.value[field].filter(t=>!dead.includes(t));
    await fcommit(env,[root=>({...wSet(col,id,{[field]:tokens})(root),updateMask:{fieldPaths:[field]},currentDocument:current.condition})]);
  } catch (_) { /* concurrent registration wins */ }
}
async function sendPushToStaff(env, title, message, data = {}) {
  if (!env.FIREBASE_KEY) return;
  const targetKey = data ? [data.examId, data.student, data.room].filter(Boolean).join(":") : "";
  if (targetKey && data && data.type) {
    const ck = "staff_push:" + data.type + ":" + targetKey;
    const hit = MEM.get(ck);
    if (hit && hit.e > Date.now()) return;
    cacheEntry(ck,1,120000);
  }
  // Preserve routing only for the two administrators; no message or grade preview.
  data = data.type==="chat" ? {type:"chat",room:data.room} : {type:data.type};
  const docs = await fq(env, "fcm_staff", null, 20, false, ["tokens","role"]).catch(() => []);
  await Promise.all(
    docs.filter(doc=>FULL.includes(doc.role || doc.id)).map(async (doc) => {
      const tokens = Array.isArray(doc && doc.tokens) ? doc.tokens.filter((x) => typeof x === "string" && x.length >= 20) : [];
      if (!tokens.length) return;
      const deadTokens = [];
      await Promise.all(
        tokens.slice(0, 5).map(async (token) => {
          const res = await fcmSend(env, { token }, title, message, data);
          if (res.dead) deadTokens.push(token);
        })
      );
      if (deadTokens.length) {

        await pruneDeadTokens(env,"fcm_staff",doc.id,"tokens",deadTokens);
      }
    })
  );
}
async function sendPushToStudent(env, studentCode, title, message, data = {}, userDoc = null) {
  if (!env.FIREBASE_KEY || !studentCode) return;
  const code = lc(studentCode);
  const u = userDoc || (await fget(env, "usr", code, ["fcmTokens"]).catch(() => null));
  const tokens = Array.isArray(u && u.fcmTokens) ? u.fcmTokens.filter((x) => typeof x === "string" && x.length >= 20) : [];
  if (!tokens.length) return;
  const deadTokens = [];
  await Promise.all(
    tokens.slice(0, 5).map(async (token) => {
      const res = await fcmSend(env, { token }, title, message, data);
      if (res.dead) deadTokens.push(token);
    })
  );
  if (deadTokens.length) {

    await pruneDeadTokens(env,"usr",code,"fcmTokens",deadTokens);
  }
}
async function sendPushToTopic(env, topic, title, message, data = {}) {
  if (!env.FIREBASE_KEY) return;
  const cleanTopic = String(topic || "").replace(/[^a-zA-Z0-9_.~%-]/g, "_");
  if (!cleanTopic) return;
  await fcmSend(env, { topic: cleanTopic }, title, message, data);
}

// ---------- Telegram bot ----------
const MAXP = 40;
async function handle(_env, _update) {
  return; // Telegram remains disabled.
}

// ---------- health / setup ----------
async function health(env) {
  const r = { time: new Date().toISOString(), secrets: {} };
  for (const k of ["BOT_TOKEN", "WEBHOOK_SECRET", "FIREBASE_KEY", "SESSION_SECRET", "OWNER_PASS", "ADMIN_PASS", "ASSIST_PASS"]) r.secrets[k] = !!env[k];
  r.storage = env.R2 ? "r2" : "firestore (للتجارب فقط — اربط R2 للاستخدام الفعلي)";
  const tFs = Date.now();
  try { await fset(env, "_test", "ping", { t: new Date().toISOString() }); r.firestore = "ok"; } catch (e) { r.firestore = "error: " + String(e.message).slice(0, 120); }
  r.firestoreMs = Date.now() - tFs;
  if (!env.FIREBASE_KEY) { r.fcm = "error: missing FIREBASE_KEY"; } else { try { await getToken(env); r.fcm = "ok"; } catch (e) { r.fcm = "error: " + String((e && e.message) || e).slice(0, 120); } }
  r.telegram = "disabled (FCM active)";
  r.telegramMs = 0;
  r.webhook = "disabled";
  r.cache = { memSize: MEM.size, infSize: INF.size, erruSize: ERRU.size, idempSize: IDEMP.size };
  r.circuits = cbSnapshot();
  return r;
}

