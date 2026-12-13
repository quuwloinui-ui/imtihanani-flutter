// @ts-check
function bgRun(ctx, promise) { try { if (ctx && typeof ctx.waitUntil === 'function') ctx.waitUntil(Promise.resolve(promise).catch(() => {})); } catch (_) { /* non-fatal */ } }
export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const p = url.pathname;
    const ok = !!env.WEBHOOK_SECRET && teq(request.headers.get("x-admin-key") || "", env.WEBHOOK_SECRET);
    if (!ok && (p === "/api/health" || p === "/api/cron" || p === "/api/setup") && !ipRate("akf|" + (request.headers.get("CF-Connecting-IP") || "x"), 10, 600000)) return bad("محاولات كثيرة", 429);
    try {
      if (p === "/api/health") return ok ? J(await health(env)) : bad("forbidden", 403);
      if (p === "/api/cron") { if (!ok) return bad("forbidden", 403); if (request.method !== "POST") return bad("method not allowed", 405); return J(await reminders(env)); }
      if (p === "/api/setup") {
        if (!ok) return bad("forbidden", 403);
        if (request.method !== "POST") return bad("method not allowed", 405);
        const j = await (await tg(env, "setWebhook", { url: url.origin + "/webhook", secret_token: env.WEBHOOK_SECRET, allowed_updates: ["message"] })).json();
        return J({ ok: j.ok, description: j.description, webhook: url.origin + "/webhook" });
      }
      if (p === "/webhook") {
        if (request.method !== "POST") return new Response("Method Not Allowed", { status: 405 });
        if (!env.WEBHOOK_SECRET || !teq(request.headers.get("X-Telegram-Bot-Api-Secret-Token") || "", env.WEBHOOK_SECRET)) return new Response("Forbidden", { status: 403 });
        try { await handle(env, await request.json()); } catch (e) { console.error(String((e && e.message) || e)); if (e && e.retry) return new Response("retry", { status: 500 }); }
        return new Response("ok");
      }
      if (p === "/privacy" && request.method === "GET") {
        const html = `<!DOCTYPE html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>سياسة الخصوصية — امتحاناني</title><style>body{font-family:system-ui,-apple-system,sans-serif;max-width:760px;margin:32px auto;padding:0 16px;line-height:1.8;color:#1e293b}h1{color:#0b132b}h2{margin-top:24px;color:#1e40af}</style></head><body><h1>سياسة الخصوصية — منصة امتحاناني</h1><p>تحترم منصة <strong>امتحاناني</strong> خصوصية الطلاب والكادر التعليمي. تُستخدم البيانات المدخلة (الاسم، كود الدخول، المحافظة، وأوراق الإجابة) حصراً لإدارة الامتحانات، التصحيح، عرض النتائج، والتواصل التعليمي داخل المنصة.</p><h2>الأذونات المستخدمة</h2><ul><li><strong>الكاميرا والصور:</strong> لتصوير أو اختيار صفحات الإجابة ورفعها للامتحان.</li><li><strong>الميكروفون والتعرف على الكلام:</strong> للإملاء الصوتي في ملاحظات المصحح والاختبار الذاتي.</li><li><strong>الإشعارات:</strong> للتنبيه بمواعيد الامتحانات وصدور النتائج.</li></ul><h2>أمان البيانات وحذفها</h2><p>تُحفظ الجلسات عبر اتصال HTTPS مشفر ولا تُباع أو تُشارك البيانات مع أي أطراف إعلانية. لطلب حذف الحساب أو البيانات، تواصل مع إدارة المنصة عبر القنوات الرسمية داخل التطبيق.</p></body></html>`;
        return new Response(html, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=3600", "x-content-type-options": "nosniff", "x-frame-options": "DENY", "referrer-policy": "strict-origin-when-cross-origin" } });
      }
      if (p.startsWith("/api/")) {
        const reqId = (crypto.randomUUID ? crypto.randomUUID().slice(0, 12) : genCode(12));
        const t0 = Date.now();
        const res = await withIdempotency(request, () => api(env, request, url));
        const dur = Date.now() - t0;
        const out = new Response(res.body, res);
        out.headers.set("x-request-id", reqId);
        out.headers.set("server-timing", "total;dur=" + dur);
        if (res.status >= 500 || dur > 1500) {
          bgRun(ctx, Promise.resolve().then(() => console.log(JSON.stringify({ level: res.status >= 500 ? "error" : "warn", type: "http_obs", reqId, method: request.method, path: p, status: res.status, durationMs: dur }))));
        }
        return out;
      }
    } catch (e) {
      const msg = String((e && e.message) || e);
      console.error(msg);
      if (/ 429( |$)|RESOURCE_EXHAUSTED|Quota exceeded/i.test(msg)) return bad("تم استنفاد حصة قاعدة البيانات مؤقتاً. حاول بعد قليل.", 503);
      return bad("خطأ في الخادم", 500);
    }
    if (/^\/(src|tests|lib|android|ios|docs|backend_addon|_worker\.js|wrangler\.toml|package(-lock)?\.json|tsconfig\.json|build\.mjs|worker_ai_quiz_routes\.js|firebase\.json|firestore\.(rules|indexes\.json)|pubspec\.(yaml|lock)|analysis_options\.yaml|\.firebaserc|\.metadata|[^/]+\.md)(\/|$)/i.test(p)) {
      return new Response("Not Found", { status: 404 });
    }
    const assetRes = await env.ASSETS.fetch(request);
    const secRes = new Response(assetRes.body, assetRes);
    secRes.headers.set("x-content-type-options", "nosniff");
    secRes.headers.set("x-frame-options", "DENY");
    secRes.headers.set("referrer-policy", "strict-origin-when-cross-origin");
    return secRes;
  },
};
