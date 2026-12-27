// @ts-check
// ===== chem-exam: Pages worker (stage 1) =====
const GRACE = 120000; // 2 minutes after the exam ends
const ALPHA = "abcdefghjkmnpqrstuvwxyz23456789";

// ---------- helpers ----------
const J = (o, s) => new Response(JSON.stringify(o), { status: s || 200, headers: { "content-type": "application/json", "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer" } });
const bad = (m, s) => J({ error: m }, s || 400);
const MEM = new Map();
function cacheEntry(key,v,ttl){
  // Replacing expired entries must never trigger a sweep of all students.
  MEM.delete(key);
  if(MEM.size>=16384)MEM.delete(MEM.keys().next().value);
  MEM.set(key,{v,e:Date.now()+ttl});
}
const INF = new Map(); // طلبات قيد التنفيذ: الطلبات المتزامنة تشارك نفس القراءة
// Coalesce in-flight reads without a TTL, stale fallback, error cache or batching delay.
function shareCurrentRead(key,load) {
  if (!INF.has(key)) INF.set(key,load().finally(()=>INF.delete(key)));
  return INF.get(key);
}
const ERRU = new Map(); // k -> { until, msg } : بعد فشل القراءة (مثل 429) لا نعيد المحاولة فوراً
const SH = (k) => new Request("https://cache.internal/m/" + encodeURIComponent(k));
async function shGet(k) { try { const r = await /** @type {any} */ (caches).default.match(SH(k)); return r ? await r.json() : null; } catch (e) { return null; } }
async function shPut(k, v, ttl) { try { await /** @type {any} */ (caches).default.put(SH(k), new Response(JSON.stringify(v), { headers: { "cache-control": "public, max-age=" + Math.max(1, Math.ceil(ttl / 1000)) } })); } catch (e) { /* الكاش المشترك اختياري */ } }
function staleAllowed(k){return !/^(gps|stu|usr:|exams|sub:|pg:|acc:|sr:|srPage:|examFlight|qzList|roster:)/.test(k);}
async function memo(k, ttl, fn, shared) {
  const m = MEM.get(k);
  if (m && m.e > Date.now()) return m.v;
  const er = ERRU.get(k);
  if (er && er.until > Date.now()) { if (m && staleAllowed(k)) return m.v; throw new Error(er.msg); }
  if (INF.has(k)) return INF.get(k);
  const pr = (async () => {
    try {
      if (shared) { const s = await shGet(k); if (s && s.v !== undefined) { cacheEntry(k,s.v,ttl); return s.v; } }
      const v = await fn();
      if(ttl>0 && !(k.startsWith("srPage:") && v.length>5)) cacheEntry(k,v,ttl);
      ERRU.delete(k);
      if (shared) await shPut(k, { v }, ttl);

      return v;
    } catch (e) {
      if (ERRU.size >= 4096) ERRU.delete(ERRU.keys().next().value);
      ERRU.set(k, { until: Date.now() + 15000, msg: "temporary read failure" });
      if (m && staleAllowed(k)) { console.error("memo: serving stale"); return m.v; }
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
function teq(a, b) { a = String(a == null ? "" : a); b = String(b == null ? "" : b); const len = Math.max(a.length, b.length); let d = a.length ^ b.length; for (let i = 0; i < len; i++) d |= (a.charCodeAt(i) || 0) ^ (b.charCodeAt(i) || 0); return d === 0; } // مقارنة بزمن ثابت (لا تكشف الفرق بالتوقيت)
const norm = (s) => String(s || "").normalize("NFKD").replace(/[\u064B-\u065F\u0670\u0640]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").replace(/\s+/g, " ").trim().toLowerCase();
const lc = (s) => String(s || "").trim().toLowerCase().replace(/[^a-z0-9_-]/g, "");
function genCode(n) { const a = new Uint8Array(n || 8); crypto.getRandomValues(a); return [...a].map((x) => ALPHA[x % ALPHA.length]).join(""); }
function b64u(x) {
  const s = typeof x === "string" ? btoa(unescape(encodeURIComponent(x))) : b64std(x);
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
    if (typeof v === "number" && !Number.isFinite(v)) return false;
    if (v && typeof v === "object") {
      if (Object.hasOwn(v,"__proto__") || Object.hasOwn(v,"constructor") || Object.hasOwn(v,"prototype")) return false;
      for (const x of Array.isArray(v) ? v : Object.values(v)) if (!walk(x, d + 1)) return false;
    }
    return true;
  };
  return walk(b, 1);
}

// ---------- Circuit Breaker + Fetch Timeout (حماية الخدمات الخارجية) ----------
const CB = new Map(); // name -> { state: "closed"|"open"|"half_open", fails: number, until: number, lastErr: string }
function cbCanRun(name) {
  const c = CB.get(name);
  if (!c || c.state === "closed") return true;
  if (c.state === "open") {
    if (Date.now() >= c.until) { c.state = "half_open"; return true; }
    return false;
  }
  return true; // half_open: اسمح بمحاولة فحص
}
function cbSuccess(name) {
  if (CB.has(name)) CB.delete(name);
}
function cbFailure(name, errMsg, threshold = 5, cooldownMs = 30000) {
  if (CB.size > 200) { const first = CB.keys().next().value; if (first) CB.delete(first); }
  const c = CB.get(name) || { state: "closed", fails: 0, until: 0, lastErr: "" };
  c.fails = (c.state === "half_open" ? threshold : c.fails + 1);
  c.lastErr = "upstream error";
  if (c.fails >= threshold) {
    c.state = "open";
    c.until = Date.now() + cooldownMs;
  }
  CB.set(name, c);
}
function cbSnapshot() {
  const out = {};
  const now = Date.now();
  for (const [k, v] of CB) {
    out[k] = { state: v.state === "open" && now >= v.until ? "half_open" : v.state, fails: v.fails, retryInMs: v.state === "open" ? Math.max(0, v.until - now) : 0, lastErr: v.lastErr };
  }
  return out;
}
async function fetchWithTimeout(url, init, timeoutMs = 10000) {
  const ac = new AbortController();
  const tid = setTimeout(() => ac.abort(), timeoutMs);
  try {
    return await fetch(url, { ...(init || {}), signal: ac.signal });
  } finally {
    clearTimeout(tid);
  }
}

// ---------- Idempotency-Key (منع التكرار لعمليات الكتابة POST) ----------
const IDEMP = new Map(); // key -> { status, body, ct, exp }
const IDEMP_INF = new Map(); // key -> Promise<{ status, body, ct }>
async function withIdempotency(req, fn) {
  if (req.method !== "POST") return fn();
  const rawKey = String(req.headers.get("idempotency-key") || "").trim();
  if (!rawKey || rawKey.length < 8 || rawKey.length > 128) return fn();
  const url = new URL(req.url);
  if (url.pathname === "/api/login" || url.pathname === "/api/login/google" || url.pathname === "/api/logout") return fn();
  const sess = cookieValue(req, "__Host-session");
  // Never share anonymous sessions behind a NAT. Bind retries to their payload.
  if (!sess || url.pathname.startsWith("/api/login/") || url.pathname==="/api/account/delete") return fn();
  const keyData = JSON.stringify([sess, url.pathname, url.search, rawKey]);
  const scope = b64u(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(keyData)));
  const digest = b64u(await crypto.subtle.digest("SHA-256", await req.clone().arrayBuffer()));
  const ck = scope + ":" + digest;
  const mkReplayHeaders = (d) => {
    const h = new Headers({ "content-type": d.ct, "cache-control": "no-store", "x-idempotent-replay": "true" });

    return h;
  };
  const hit = IDEMP.get(ck);
  if (hit && hit.exp > Date.now()) {
    return new Response(hit.body, { status: hit.status, headers: mkReplayHeaders(hit) });
  }
  if (IDEMP_INF.has(ck)) {
    const resData = await IDEMP_INF.get(ck);
    return new Response(resData.body, { status: resData.status, headers: mkReplayHeaders(resData) });
  }
  const pr = (async () => {
    const r = await fn();
    const body = await r.arrayBuffer();
    const ct = r.headers.get("content-type") || "application/json";
    const sc = r.headers.get("set-cookie") || "";
    // Persist small acknowledgments only, never a profile, a credential or exam content.
    if (!sc && body.byteLength <= 16384 && r.status >= 200 && r.status < 300 &&
        ["/api/prefs","/api/finish","/api/upload","/api/replace","/api/chat/send","/api/grade","/api/obj/reply","/api/subscription/redeem"].includes(url.pathname)) {
      if (IDEMP.size >= 512) {
        const now = Date.now();
        for (const [x, y] of IDEMP) if (y.exp < now) IDEMP.delete(x);
        while (IDEMP.size >= 512) { const first = IDEMP.keys().next().value; if (first !== undefined) IDEMP.delete(first); else break; }
      }
      IDEMP.set(ck, { status: r.status, body, ct, sc, exp: Date.now() + 60000 });
    }
    return { status: r.status, body, ct, sc, origHeaders: r.headers };
  })().finally(() => { IDEMP_INF.delete(ck); });
  IDEMP_INF.set(ck, pr);
  const d = await pr;
  return new Response(d.body, { status: d.status, headers: d.origHeaders });
}
