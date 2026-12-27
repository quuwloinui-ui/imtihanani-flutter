// @ts-check
async function api(env, req, url) {
  const p = url.pathname;
  if (p === "/api/client-log") {
    // تقارير أعطال التطبيق: بدون جلسة (قد يقع العطل قبل الدخول)، لذلك محدودة بالمعدل والحجم ولا تُخزَّن في قاعدة البيانات؛ تظهر في سجلات Workers.
    if (req.method !== "POST") return bad("طريقة الطلب غير مسموحة", 405);
    if (!ipRate("clog|" + (req.headers.get("CF-Connecting-IP") || "x"), 20, 600000)) return bad("طلبات كثيرة", 429);
    const rawLog = await req.text().catch(() => "");
    if (rawLog.length > 8192) return bad("الطلب كبير", 413);
    let cb = {};
    try { const parsed = JSON.parse(rawLog || "{}"); if (bodyShapeOk(parsed)) cb = parsed; } catch (_) {}
    const platform = ["android","iOS","web","macOS","linux","windows"].includes(cb.platform) ? cb.platform : "other";
    const kind = ["flutter","platform","notifications.init"].includes(cb.where) ? cb.where : "app";
    console.error("client-error " + JSON.stringify({ platform, kind }));
    return J({ ok: true });
  }
  if (p === "/api/login" && req.method === "POST") { const lb = await req.json().catch(() => null); return login(env, req, bodyShapeOk(lb) ? lb : {}); }
  if (p === "/api/login/google" && req.method === "POST") {
    const ip = req.headers.get("CF-Connecting-IP") || "x";
    if (!ipRate("login|" + ip, 2500, 60000)) return bad("طلبات كثيرة، حاول بعد قليل", 429);
    const rawBody = await req.json().catch(() => null);
    const body = bodyShapeOk(rawBody) ? rawBody : {};
    const idToken = String(body.idToken || "").trim();
    const accessToken = String(body.accessToken || "").trim();
    if (idToken.length>8192 || accessToken.length>8192) return bad("طلب غير صالح",413);
    if (!idToken && !accessToken) return bad("رمز Google مفقود");
    let gj = {};
    let ok = false;
    // معرّفات عملاء Google المسموحة (مفصولة بفواصل). بدونها نرفض الدخول (نفشل بأمان).
    const allowedAud = String(env.GOOGLE_SERVER_CLIENT_ID || env.GOOGLE_CLIENT_IDS || "").split(",").map((x) => x.trim()).filter(Boolean);
    if (!allowedAud.length) { console.error("login/google: GOOGLE_SERVER_CLIENT_ID غير مضبوط"); return bad("تسجيل Google غير مفعّل على الخادم", 503); }
    if (idToken) {
      const gr = await fetchWithTimeout("https://oauth2.googleapis.com/tokeninfo?id_token=" + encodeURIComponent(idToken), {}, 10000);
      gj = await gr.json().catch(() => ({}));
      const issOk = !gj.iss || gj.iss === "https://accounts.google.com" || gj.iss === "accounts.google.com";
      ok = gr.ok && issOk && Boolean(gj.sub) && [true,"true"].includes(gj.email_verified) && allowedAud.includes(String(gj.aud || ""));
    } else if (accessToken) {
      // رمز الوصول: نتحقق من الجمهور (aud/azp) عبر tokeninfo قبل قبوله
      const tr = await fetchWithTimeout("https://oauth2.googleapis.com/tokeninfo?access_token=" + encodeURIComponent(accessToken), {}, 10000);
      const tj = await tr.json().catch(() => ({}));
      const audOk = tr.ok && (allowedAud.includes(String(tj.aud || "")) || allowedAud.includes(String(tj.azp || "")));
      if (audOk) {
        const gr = await fetchWithTimeout("https://www.googleapis.com/oauth2/v3/userinfo", { headers: { Authorization: "Bearer " + accessToken } }, 10000);
        gj = await gr.json().catch(() => ({}));
        const tokenSub = String(tj.sub || tj.user_id || "");
        ok = gr.ok && Boolean(gj.sub) && Boolean(tokenSub) && [true,"true"].includes(gj.email_verified) && String(gj.sub) === tokenSub;
      }
    }
    if (!ok || !/^[a-zA-Z0-9_-]{1,128}$/.test(String(gj.sub))) return bad("فشل التحقق من حساب Google", 401);
    const fullSub = String(gj.sub);
    let code = "g_" + fullSub.slice(-10).toLowerCase();
    let u = await fget(env, "usr", code);
    if (u && (u.role !== "student" || String(u.gsub || "") !== fullSub)) {
      // تصادم نادر في آخر 10 خانات من sub: معرّف طويل بديل بدل حجب المستخدم نهائياً.
      code = "gx_" + lc(fullSub).slice(0, 60);
      u = await fget(env, "usr", code);
      if (u && (u.role !== "student" || String(u.gsub || "") !== fullSub)) return bad("تعارض في معرّف حساب Google", 403);
    }
    if (!u) {
      const now = Date.now();
      const gh = await googleSubHash(fullSub);
      const guard = await fget(env, "trial_guard", gh);
      const trialEnd = guard ? Number(guard.trialEnd || 0) : now + TRIAL_MS;
      const subEnd = guard ? Number(guard.subEnd || 0) : 0;
      const locked = guard ? Boolean(guard.locked) : false;
      const exp = Math.max(trialEnd, subEnd);
      u = {
        id: code, code, sessionGeneration: crypto.randomUUID(), gsub: fullSub, name: String(gj.name || gj.email || "طالب Google").slice(0, 60),
        email: String(gj.email || ""), role: "student", gids: [], locked,
        prov: String(body.prov || "").slice(0, 40),
        trialEnd, subEnd, exp, at: now,
      };
      if (!await fcreate(env, "usr", code, u)) {
        u = await fget(env,"usr",code);
        if (!u || u.role!=="student" || u.gsub!==fullSub) return bad("أعد محاولة تسجيل الدخول",409);
      }
      bust("stu");
    } else if (body.prov && !u.prov) {
      const upd = {};

      if (body.prov && !u.prov) { u.prov = String(body.prov || "").slice(0, 40); upd.prov = u.prov; }
      if (Object.keys(upd).length) await fupd(env, "usr", code, upd);
    }
    if (isLocked(u)) return bad("الحساب موقوف مؤقتاً", 403);
    const tok = await mkToken(env, { r: "student", n: u.name, c: code, generation:u.sessionGeneration, e: Date.now() + SESSION_MS });
    return sessionResponse({ user: pub(u), now: Date.now(), bot: env.BOT_USERNAME || "" }, tok);
  }
  if (p === "/api/login/guest" && req.method === "POST") {
    const ip = req.headers.get("CF-Connecting-IP") || "x";
    if (!ipRate("login|" + ip, 2500, 60000)) return bad("طلبات كثيرة، حاول بعد قليل", 429);
    if (!ipRate("guest_new|" + ip, 5, 600000)) return bad("طلبات كثيرة، حاول بعد قليل", 429); // منع توليد ضيوف بلا حد
    const guestCode = "guest_" + genCode(6).toLowerCase();
    const guestUser = { code: guestCode, name: "طالب تجريبي", role: "guest", gids: [], tg: false, locked: false };
    const tok = await mkToken(env, { r: "guest", n: guestUser.name, c: guestCode, e: Date.now() + 86400000 });
    return sessionResponse({ user: guestUser, now: Date.now(), bot: "" }, tok);
  }
  if (p === "/api/logout" && req.method === "POST") return clearSessionResponse();
  // تحميل الملفات المصدّرة (PDF): رابط عادي بمعرّف عشوائي غير قابل للتخمين وصالح ساعة واحدة،
  // لأن روابط blob: لا تعمل داخل التطبيقات المحوّلة (WebView). الرفع يتطلب جلسة موظف.
  if (p === "/api/dl" && req.method === "GET") {
    const id = String(url.searchParams.get("id") || "");
    if (!/^[a-z0-9]{20}$/.test(id)) return new Response("not found", { status: 404 });
    let body = null, nm = "file.pdf", at = 0;
    if (env.R2) { const o = await env.R2.get("dl/" + id).catch(() => null); if (o) { body = o.body; at = Number((o.customMetadata || {}).at || 0); nm = String((o.customMetadata || {}).name || nm); } }
    if (!body) { // بديل بدون R2: أجزاء في Firestore
      const m = await fget(env, "dlm", id).catch(() => null);
      if (m && m.n) {
        const ch = await Promise.all(Array.from({ length: m.n }, (_, i) => fget(env, "dlc", id + "_" + i)));
        if (ch.every((c) => c && c.d)) { body = new Blob(ch.map((c) => b64bytes(c.d))); at = Number(m.at || 0); nm = String(m.name || nm); }
      }
    }
    if (!body || Date.now() - at > 3600000) return new Response("expired", { status: 404 });
    return new Response(body, { headers: { "content-type": "application/pdf", "content-disposition": "attachment; filename=\"results.pdf\"; filename*=UTF-8''" + encodeURIComponent(nm), "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer" } });
  }
