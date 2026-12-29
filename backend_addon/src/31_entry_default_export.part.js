// @ts-check
function bgRun(ctx, promise) { try { if (ctx && typeof ctx.waitUntil === 'function') ctx.waitUntil(Promise.resolve(promise).catch(() => {})); } catch (_) { /* non-fatal */ } }
// Count actual bytes even for streamed requests without Content-Length.
async function boundedPost(req, path) {
  const max = path === "/api/dl" ? 12000000 :
    path === "/api/quiz/generate-from-booklet" ? 6100000 :
    path === "/api/client-log" ? 8192 : path.startsWith("/api/login") ? 20000 :
    ["/api/upload","/api/replace"].includes(path) ? MAXB :
    path === "/api/ai/ask" ? 1100000 : 2100000;
  if (Number(req.headers.get("content-length")) > max) return null;
  const reader = req.body?.getReader();
  if (!reader) return req;
  let size=0;
  const chunks=[];
  for (;;) {
    const {done,value}=await reader.read();
    if (done) break;
    size+=value.byteLength;
    if (size>max) { await reader.cancel(); return null; }
    chunks.push(value);
  }
  return new Request(req.url,{method:"POST",headers:req.headers,body:new Blob(chunks)});
}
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
        return J({ ok: false, disabled: true, message: "تم إيقاف بوت التليكرام والاعتماد على إشعارات التطبيق (FCM)" });
      }
      if (p === "/webhook") {
        if (request.method !== "POST") return new Response("Method Not Allowed", { status: 405 });
        if (!env.WEBHOOK_SECRET || !teq(request.headers.get("X-Telegram-Bot-Api-Secret-Token") || "", env.WEBHOOK_SECRET)) return new Response("Forbidden", { status: 403 });
        return new Response("disabled", { status: 410 });
      }
      if (p === "/privacy" && request.method === "GET") {
        const html = `<!DOCTYPE html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>سياسة الخصوصية — امتحاناتي</title><style>body{font-family:system-ui,-apple-system,sans-serif;max-width:780px;margin:32px auto;padding:0 16px;line-height:1.8;color:#1e293b}h1{color:#0b132b}h2{margin-top:24px;color:#1e40af}</style></head><body><h1>سياسة الخصوصية — تطبيق امتحاناتي (Imtihanani)</h1><p>آخر تحديث: ديسمبر 2026 — يحترم تطبيق <strong>امتحاناتي</strong> خصوصية المستخدمين ويلتزم بحماية بياناتهم وفق معايير Google Play.</p><h2>1. البيانات التي نجمعها</h2><ul><li><strong>الاسم الكامل وعنوان البريد الإلكتروني (Google Sign-In):</strong> يُستخدم لإنشاء حساب الطالب والتحقق من الهوية وإدارة فترة التجربة والاشتراك.</li><li><strong>صور أوراق الإجابات والأسئلة:</strong> يرفعها الطالب طوعاً لتسليم الامتحانات أو لاستخدام المساعد الذكي.</li><li><strong>معرّف الإشعارات (FCM Push Token):</strong> يُستخدم حصراً لإرسال تنبيهات الامتحانات والنتائج والدردشة والتحديات.</li><li><strong>المحافظة ونتائج المسابقات:</strong> لتحديد الترتيب في لوحة المتصدرين والمطابقة في التحديات.</li><li><strong>تقارير الأعطال غير الشخصية:</strong> تُرسل عند حدوث عطل تقني في وضع الإصدار دون بيانات شخصية للمساعدة في استقرار التطبيق.</li></ul><h2>2. استخدام البيانات ومشاركتها</h2><ul><li>لا نبيع أو نؤجر بيانات المستخدمين لأي جهة خارجية ولا نعرض إعلانات مخصصة.</li><li>تُرسل الصور أو النصوص المقدَّمة إلى المساعد الذكي إلى واجهة <strong>Gemini API</strong> للمعالجة التعليمية فقط.</li><li>تُحفظ البيانات في خوادم مؤمنة (Cloudflare Workers وGoogle Cloud Firestore وR2) مع تشفير النقل عبر HTTPS.</li></ul><h2>3. الاحتفاظ بالبيانات وحذف الحساب</h2><ul><li>يُحتفظ ببيانات الحساب طوال فترة استخدام الطالب للتطبيق، ويُحذف رمز الإشعارات (FCM Token) فوراً عند تسجيل الخروج أو حذف الحساب أو انتهاء صلاحيته.</li><li><strong>حق الحذف الفوري:</strong> يمكن للطالب حذف حسابه وبياناته (التسليمات وصورها، الرسائل، الاعتراضات، نتائج المسابقات، وطلبات الاشتراك والصداقة) نهائياً من داخل التطبيق عبر: <strong>حسابي ← حذف الحساب</strong>.</li><li><strong>ما يُحتفظ به بعد الحذف:</strong> يُحتفظ فقط بتجزئة تشفيرية غير قابلة للعكس (SHA-256) لمعرّف Google مع حالة التجربة والاشتراك لمنع تكرار التجربة المجانية أو استغلال الحذف.</li></ul><h2>4. التواصل</h2><p>للاستفسارات أو طلبات الخصوصية وحذف البيانات: تيليجرام الإدارة <code>@Mostfai0</code>.</p></body></html>`;
        return new Response(html, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=3600", "x-content-type-options": "nosniff", "x-frame-options": "DENY", "referrer-policy": "strict-origin-when-cross-origin", "content-security-policy": "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; frame-ancestors 'none'" } });
      }
      if (p === "/terms" && request.method === "GET") {
        const html = `<!DOCTYPE html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>شروط الاستخدام — امتحاناتي</title><style>body{font-family:system-ui,-apple-system,sans-serif;max-width:780px;margin:32px auto;padding:0 16px;line-height:1.8;color:#1e293b}h1{color:#0b132b}h2{margin-top:24px;color:#1e40af}</style></head><body><h1>شروط الاستخدام — تطبيق امتحاناتي (Imtihanani)</h1><p>آخر تحديث: ديسمبر 2026 — بتسجيلك الدخول أو إنشاء حساب في تطبيق <strong>امتحاناتي</strong>، فإنك توافق على الالتزام بشروط الاستخدام هذه وسياسة الخصوصية.</p><h2>1. نطاق الخدمة والأهلية</h2><ul><li>المنصة مخصصة للأغراض التعليمية لطلبة السادس الإعدادي في العراق والكادر التعليمي المعتمد.</li></ul><h2>2. حساب الطالب والتجربة المجانية</h2><ul><li>يرتبط كل حساب طالب ببريد Google واحد فقط، ويُمنح الحساب الجديد فترة تجربة مجانية لمدة 3 ساعات للاستخدام التقييمي.</li><li>يُحظر إنشاء حسابات متعددة أو حذف الحساب وإعادة التسجيل بغرض تكرار التجربة المجانية أو التحايل على نظام النقاط والتحديات.</li><li>المستخدم مسؤول عن الحفاظ على سرية حسابه وعدم مشاركته أو بيعه لطرف ثالث.</li></ul><h2>3. الاستخدام العادل والسلوك المقبول</h2><ul><li>يُمنع استخدام أي أدوات آلية أو برمجيات خارجية أو محاولة استغلال ثغرات المنصة أو التلاعب بنتائج المسابقات والامتحانات.</li><li>يلتزم الطالب برفع صور إجابات وأسئلة تعليمية فقط، ويُمنع إرسال أي محتوى مسيء أو خارج الإطار الدراسي في غرف الدراسة أو المساعد الذكي.</li></ul><h2>4. الملكية الفكرية والمساعد الذكي</h2><ul><li>جميع بنوك الأسئلة والملازم والتصاميم مملوكة لمنصة امتحاناتي ولا يجوز إعادة نشرها أو بيعها دون إذن خطي مسبق.</li><li>المساعد الذكي (Gemini) وسيلة مساعدة للمراجعة والتصحيح الأولي ولا يُعد بديلاً عن التقييم الرسمي أو المدرس.</li></ul><h2>5. تعليق الحساب وحذفه</h2><ul><li>تحتفظ الإدارة بحق تقييد أو إيقاف أي حساب يخالف هذه الشروط، كما يحق للطالب حذف حسابه نهائياً من داخل التطبيق عبر: <strong>حسابي ← حذف الحساب</strong>.</li><li>للاستفسارات والدعم: تيليجرام الإدارة <code>@Mostfai0</code>.</li></ul></body></html>`;
        return new Response(html, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=3600", "x-content-type-options": "nosniff", "x-frame-options": "DENY", "referrer-policy": "strict-origin-when-cross-origin", "content-security-policy": "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; frame-ancestors 'none'" } });
      }
      if (p.startsWith("/api/")) {
        const reqId = (crypto.randomUUID ? crypto.randomUUID().slice(0, 12) : genCode(12));
        const t0 = Date.now();
        if (!env.SESSION_SECRET && p!=="/api/client-log") return bad("الخدمة غير مهيّأة",503);
        if (!["GET","POST"].includes(request.method)) return bad("طريقة الطلب غير مسموحة",405);
        if (request.method==="POST") {
          const origin=request.headers.get("origin");
          if (origin && origin!==url.origin) return bad("غير مسموح",403);
          request=await boundedPost(request,p);
          if (!request) return bad("الطلب كبير",413);
        }
        const res = await api(env, request, url);
        const dur = Date.now() - t0;
        const out = new Response(res.body, res);
        out.headers.set("x-request-id", reqId);
        out.headers.set("server-timing", "total;dur=" + dur);
        if (res.status >= 500 || dur > 1500) {
          bgRun(ctx, Promise.resolve().then(() => console.log(JSON.stringify({ level: res.status >= 500 ? "error" : "warn", type: "http_obs", reqId, method: request.method, status: res.status, durationMs: dur }))));
        }
        return out;
      }
    } catch (e) {
      const msg = String((e && e.message) || e);
      if (msg==="invalid doc id") return bad("معرّف غير صالح",400);
      console.error("worker request failed");
      if (/ 429( |$)|RESOURCE_EXHAUSTED|Quota exceeded/i.test(msg)) return bad("تم استنفاد حصة قاعدة البيانات مؤقتاً. حاول بعد قليل.", 503);
      return bad("خطأ في الخادم", 500);
    }
    if (/^\/(src|tests|lib|android|ios|docs|backend_addon|_worker\.js|wrangler\.toml|package(-lock)?\.json|tsconfig\.json|build\.mjs|firebase\.json|firestore\.(rules|indexes\.json)|pubspec\.(yaml|lock)|analysis_options\.yaml|\.firebaserc|\.metadata|[^/]+\.md)(\/|$)/i.test(p)) {
      return new Response("Not Found", { status: 404 });
    }
    const assetRes = await env.ASSETS.fetch(request);
    const secRes = new Response(assetRes.body, assetRes);
    secRes.headers.set("x-content-type-options", "nosniff");
    secRes.headers.set("x-frame-options", "DENY");
    secRes.headers.set("referrer-policy", "strict-origin-when-cross-origin");
    secRes.headers.set("content-security-policy", "default-src 'self'; script-src 'self' 'wasm-unsafe-eval' https://accounts.google.com/gsi/client; style-src 'self' 'unsafe-inline' https://accounts.google.com/gsi/style https://fonts.googleapis.com; font-src 'self' data: https://fonts.gstatic.com; img-src 'self' data: blob: https://lh3.googleusercontent.com; connect-src 'self' blob: https://chem-exam.pages.dev https://accounts.google.com https://oauth2.googleapis.com https://people.googleapis.com https://www.googleapis.com https://content-people.googleapis.com https://fonts.gstatic.com https://fonts.googleapis.com; frame-src https://accounts.google.com; worker-src 'self' blob:; frame-ancestors 'none'; object-src 'none'; base-uri 'self'");
    return secRes;
  },
};
