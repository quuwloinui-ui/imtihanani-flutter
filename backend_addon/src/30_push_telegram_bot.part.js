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
    const dead = r.status === 404 || /UNREGISTERED|registration-token-not-registered/i.test(txt);
    return { ok: false, dead };
  } catch (_) {
    return { ok: false, dead: false };
  }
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
    const alive = tokens.filter((t) => !deadTokens.includes(t));
    await fupd(env, "usr", code, { fcmTokens: alive }).catch(() => {});
  }
}
async function sendPushToTopic(env, topic, title, message, data = {}) {
  if (!env.FIREBASE_KEY) return;
  const cleanTopic = String(topic || "").replace(/[^a-zA-Z0-9_.~%-]/g, "_");
  if (!cleanTopic) return;
  await fcmSend(env, { topic: cleanTopic }, title, message, data);
}

// ---------- Telegram bot ----------
async function once(env, key) { return fcreate(env, "grp", key, { t: Date.now() }); }
const MAXP = 40;                     // أقصى عدد صفحات للطالب في الامتحان
const TGU = new Map(), SUBM = new Map(), ONCEM = new Map();
async function onceFast(env, key) {  // يمنع تكرار نفس الرسالة دون قراءة/كتابة في Firestore داخل نفس النسخة
  if (ONCEM.has(key)) return false;
  ONCEM.set(key, 1); if (ONCEM.size > 20000) for (const k of [...ONCEM.keys()].slice(0, 10000)) ONCEM.delete(k);
  return once(env, key);
}
const TGP = new Map(), SUBP = new Map();
async function tgUser(env, uid) {    // ربط تليكرام ← الطالب (مخزّن 60 ثانية، والطلبات المتزامنة تشارك قراءة واحدة)
  const c = TGU.get(uid); if (c && c.t > Date.now()) return c.u;
  if (TGP.has(uid)) return TGP.get(uid);
  const p = (async () => {
    const link = await fget(env, "tgu", uid);
    let u = link ? await fget(env, "usr", link.code) : null;
    if (u && u.tgid !== uid) u = null;
    if (u) { TGU.set(uid, { u, t: Date.now() + 300000 }); if (TGU.size > 5000) TGU.delete(TGU.keys().next().value); }
    return u;
  })();
  TGP.set(uid, p);
  try { return await p; } finally { TGP.delete(uid); }
}
async function subState(env, id) {   // حالة ورقة الطالب: منتهية؟ وما الصور المستلمة؟ (20 ثانية)
  const c = SUBM.get(id); if (c && c.t > Date.now()) return c;
  if (SUBP.has(id)) return SUBP.get(id);
  const p = (async () => {
    const s = await fget(env, "sub", id, ["pages", "done"]);
    const st = { done: !!(s && s.done), uq: new Set(((s && s.pages) || []).map((x) => { const a = String(x).split("|"); return a[3] || a[0]; })), t: Date.now() + 20000 };
    SUBM.set(id, st); if (SUBM.size > 6000) SUBM.delete(SUBM.keys().next().value);
    return st;
  })();
  SUBP.set(id, p);
  try { return await p; } finally { SUBP.delete(id); }
}
async function handle(env, update) {
  const msg = update.message;
  if (!msg || !msg.from || !msg.chat) return;
  const uid = String(msg.from.id);
  const say = (t) => tg(env, "sendMessage", { chat_id: msg.chat.id, text: t });
  const user = await tgUser(env, uid);
  if (user && isLocked(user)) { await say("🔒 حسابك موقوف مؤقتاً. راجع الأستاذ."); return; }
  if (msg.photo || msg.document) { // تسليم الإجابات صار من داخل المنصة فقط
    const key = "x" + (msg.media_group_id ? "g" + msg.media_group_id : "u" + uid + "_" + Math.floor(msg.date / 60));
    if (await onceFast(env, key)) await say("📲 تسليم الإجابات صار من داخل المنصة فقط.\nافتح المنصة ← امتحاناتي ← الامتحان ← «إضافة صور».");
    return;
  }
  if (user) { await say("أنت مرتبط باسم: " + user.name + "\nستصلك هنا تذكيرات الامتحانات والدرجات. التسليم يتم من داخل المنصة."); return; }
  const m = (msg.text || "").trim().match(/^(?:\/start\s+)?([A-Za-z0-9_-]{2,20})$/);
  if (!m) { await say("أهلاً! أرسل كودك لربط حسابك."); return; }
  if (!ipRate("tgc|" + uid, 8, 600000)) { await say("محاولات كثيرة، حاول بعد 10 دقائق."); return; }
  const c = lc(m[1]);
  const u = await fget(env, "usr", c);
  if (!u || u.role !== "student") { await say("الكود غير صحيح."); return; }
  if (isLocked(u)) { await say("🔒 هذا الكود موقوف مؤقتاً. راجع الأستاذ."); return; }
  if (u.tgid && u.tgid !== uid) { await say("هذا الكود مرتبط بحساب آخر. راجع الأستاذ."); return; }
  await fupd(env, "usr", c, { tgid: uid });
  await fset(env, "tgu", uid, { code: c }); TGU.delete(uid);
  bust("stu");
  await say("✅ تم الربط بنجاح (" + String(u.name || "").trim().split(/\s+/).map((w) => w.slice(0, 2) + "…").join(" ") + ").\n" + "\nستصلك هنا تذكيرات الامتحانات والدرجات. التسليم يتم من داخل المنصة.");
}

// ---------- health / setup ----------
async function health(env) {
  const r = { time: new Date().toISOString(), secrets: {} };
  for (const k of ["BOT_TOKEN", "WEBHOOK_SECRET", "FIREBASE_KEY", "SESSION_SECRET", "OWNER_PASS", "ADMIN_PASS", "ASSIST_PASS"]) r.secrets[k] = !!env[k];
  r.storage = env.R2 ? "r2" : "firestore (للتجارب فقط — اربط R2 للاستخدام الفعلي)";
  const tFs = Date.now();
  try { await fset(env, "_test", "ping", { t: new Date().toISOString() }); r.firestore = "ok"; } catch (e) { r.firestore = "error: " + String(e.message).slice(0, 120); }
  r.firestoreMs = Date.now() - tFs;
  const tTg = Date.now();
  try { const x = await (await tg(env, "getMe")).json(); r.telegram = x.ok ? "ok" : "error: " + String(x.description).slice(0, 80); } catch (e) { r.telegram = "error"; }
  r.telegramMs = Date.now() - tTg;
  try { const x = await (await tg(env, "getWebhookInfo")).json(); r.webhook = x.ok ? x.result.url || "(none)" : "error"; } catch (e) { r.webhook = "error"; }
  r.cache = { memSize: MEM.size, infSize: INF.size, erruSize: ERRU.size, idempSize: IDEMP.size };
  r.circuits = cbSnapshot();
  return r;
}

