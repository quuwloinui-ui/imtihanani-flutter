// @ts-check
// ===== chem-exam: Pages worker (stage 1) =====
const GRACE = 120000; // 2 minutes after the exam ends
const ALPHA = "abcdefghjkmnpqrstuvwxyz23456789";

// ---------- helpers ----------
const J = (o, s) => new Response(JSON.stringify(o), { status: s || 200, headers: { "content-type": "application/json", "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer" } });
const bad = (m, s) => J({ error: m }, s || 400);
const MEM = new Map();
const INF = new Map(); // طلبات قيد التنفيذ: الطلبات المتزامنة تشارك نفس القراءة
const ERRU = new Map(); // k -> { until, msg } : بعد فشل القراءة (مثل 429) لا نعيد المحاولة فوراً
const SH = (k) => new Request("https://cache.internal/m/" + encodeURIComponent(k));
async function shGet(k) { try { const r = await /** @type {any} */ (caches).default.match(SH(k)); return r ? await r.json() : null; } catch (e) { return null; } }
async function shPut(k, v, ttl) { try { await /** @type {any} */ (caches).default.put(SH(k), new Response(JSON.stringify(v), { headers: { "cache-control": "public, max-age=" + Math.max(1, Math.ceil(ttl / 1000)) } })); } catch (e) { /* الكاش المشترك اختياري */ } }
async function memo(k, ttl, fn, shared) {
  const m = MEM.get(k);
  if (m && m.e > Date.now()) return m.v;
  const er = ERRU.get(k);
  if (er && er.until > Date.now()) { if (m) return m.v; throw new Error(er.msg); }
  if (INF.has(k)) return INF.get(k);
  const pr = (async () => {
    try {
      if (shared) { const s = await shGet(k); if (s && s.v !== undefined) { MEM.set(k, { v: s.v, e: Date.now() + ttl }); return s.v; } }
      const v = await fn();
      MEM.set(k, { v, e: Date.now() + ttl });
      ERRU.delete(k);
      if (shared) await shPut(k, { v }, ttl);
      if (MEM.size > 4000) for (const [x, y] of MEM) if (y.e < Date.now()) MEM.delete(x);
      return v;
    } catch (e) {
      ERRU.set(k, { until: Date.now() + 15000, msg: String(e && e.message || e) });
      if (m) { console.error("memo: serving stale", k, String(e.message).slice(0, 80)); return m.v; }
      throw e;
    } finally { INF.delete(k); }
  })();
  INF.set(k, pr);
  return pr;
}
const PIC = new Map(); // id -> { exam, kind, bytes, at } (حد أقصى 24 صورة)
function bust(p) {
  const ks = new Set([...MEM.keys(), "stu", "gps", "usr:student", "usr:grader", "usr:assistant"]);
  for (const k of ks) if (k.startsWith(p)) { MEM.delete(k); ERRU.delete(k); try { /** @type {any} */ (caches).default.delete(SH(k)).catch(() => {}); } catch (e) { /* ignore */ } }
}
function teq(a, b) { a = String(a == null ? "" : a); b = String(b == null ? "" : b); if (a.length !== b.length) return false; let d = 0; for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i); return d === 0; } // مقارنة بزمن ثابت (لا تكشف الفرق بالتوقيت)
const norm = (s) => String(s || "").normalize("NFKD").replace(/[\u064B-\u065F\u0670\u0640]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").replace(/\s+/g, " ").trim().toLowerCase();
const lc = (s) => String(s || "").trim().toLowerCase().replace(/[^a-z0-9_-]/g, "");
function genCode(n) { const a = new Uint8Array(n || 8); crypto.getRandomValues(a); return [...a].map((x) => ALPHA[x % ALPHA.length]).join(""); }
function b64u(x) {
  const s = typeof x === "string" ? btoa(unescape(encodeURIComponent(x))) : btoa(String.fromCharCode(...new Uint8Array(x)));
  return s.replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}
function b64std(buf) { // base64 عادي لمصفوفة كبيرة (على دفعات لتجنّب تجاوز حد المكدّس)
  const u = new Uint8Array(buf); let s = "";
  for (let i = 0; i < u.length; i += 0x8000) s += String.fromCharCode.apply(null, u.subarray(i, i + 0x8000));
  return btoa(s);
}
function b64bytes(s) { const a = atob(s), n = a.length, u = new Uint8Array(n); for (let i = 0; i < n; i++) u[i] = a.charCodeAt(i); return u; }
function unb64u(s) { s = s.replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) s += "="; return decodeURIComponent(escape(atob(s))); }


// فحص شكل جسم JSON مركزياً: كائن عادي فقط، بعمق وعدد عقد محدودين (يمنع الأجسام المتداخلة بعمق أو الضخمة بالعقد).
function bodyShapeOk(b, maxDepth = 10, maxNodes = 200000) {
  if (b === null || typeof b !== "object" || Array.isArray(b)) return false;
  let nodes = 0;
  const walk = (v, d) => {
    if (++nodes > maxNodes || d > maxDepth) return false;
    if (v && typeof v === "object") {
      for (const x of Array.isArray(v) ? v : Object.values(v)) if (!walk(x, d + 1)) return false;
    }
    return true;
  };
  return walk(b, 1);
}
