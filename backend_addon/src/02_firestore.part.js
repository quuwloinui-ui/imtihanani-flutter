// @ts-check
// ---------- Firestore value encoding ----------
function enc(v) {
  if (v === null || v === undefined) return { nullValue: null };
  if (typeof v === "string") return { stringValue: v };
  if (typeof v === "boolean") return { booleanValue: v };
  if (typeof v === "number") return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(enc) } };
  return { mapValue: { fields: encF(v) } };
}
function encF(o) { const f = {}; for (const [k, x] of Object.entries(o)) if (x !== undefined) f[k] = enc(x); return f; }
function dec(v) {
  if ("stringValue" in v) return v.stringValue;
  if ("integerValue" in v) return Number(v.integerValue);
  if ("doubleValue" in v) return v.doubleValue;
  if ("booleanValue" in v) return v.booleanValue;
  if ("timestampValue" in v) return Date.parse(v.timestampValue);
  if ("arrayValue" in v) return (v.arrayValue.values || []).map(dec);
  if ("mapValue" in v) return decF(v.mapValue.fields || {});
  return null;
}
/** @param {any} f @returns {Record<string, any>} */
function decF(f) { const o = {}; for (const [k, x] of Object.entries(f || {})) o[k] = dec(x); return o; }
/** @param {any} d @returns {Doc | null} */
function toDoc(d) { return d && d.name ? { id: decodeURIComponent(d.name.split("/").pop()), ...decF(d.fields) } : null; }

// ---------- Google auth + Firestore ----------
let GT = null, GTP = null;
function getToken(env) {
  if (GT && GT.exp > Date.now()) return Promise.resolve(GT);
  if (!GTP) GTP = mintToken(env).finally(() => { GTP = null; }); // طلب واحد لكل isolate مهما كان عدد الطلبات المتزامنة
  return GTP;
}
async function mintToken(env) {
  const key = JSON.parse(env.FIREBASE_KEY);
  const now = Math.floor(Date.now() / 1000);
  const header = b64u(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = b64u(JSON.stringify({ iss: key.client_email, scope: "https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging", aud: "https://oauth2.googleapis.com/token", iat: now, exp: now + 3600 }));
  const data = header + "." + claim;
  const pem = key.private_key.replace(/-----[A-Z ]+-----/g, "").replace(/\s+/g, "");
  const der = b64bytes(pem);
  const ck = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", ck, new TextEncoder().encode(data));
  const r = await fetchWithTimeout("https://oauth2.googleapis.com/token", { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" }, body: "grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=" + data + "." + b64u(sig) }, 10000);
  if (!r.ok) throw new Error("google token failed " + r.status);
  const j = await r.json();
  if (!j.access_token) throw new Error("google token failed");
  GT = { token: j.access_token, project: key.project_id, exp: Date.now() + 3300000 };
  return GT;
}
const BASE = (t) => "https://firestore.googleapis.com/v1/projects/" + t.project + "/databases/(default)/documents";
async function F(env, method, path, body) {
  const t = await getToken(env);
  const url = BASE(t) + path, init = { method, headers: { authorization: "Bearer " + t.token, "content-type": "application/json" }, body: body ? JSON.stringify(body) : undefined };
  // القراءات آمنة لإعادة المحاولة عند ازدحام Firestore؛ لا نكرر عمليات الكتابة حتى لا نضيف صفحة أو سجلًا مرتين.
  const safeRead = method === "GET" || path.endsWith(":runQuery");
  for (let n = 0; ; n++) {
    const r = await fetch(url, init);
    if (!safeRead || (r.status !== 429 && r.status < 500) || n >= 2) return r;
    await new Promise((resolve) => setTimeout(resolve, 120 * (n + 1) + Math.random() * 180));
  }
}
const eid = (id) => {
  const s = String(id ?? "");
  if (!s || s === "." || s === ".." || s.includes("/")) throw new Error("invalid doc id");
  return encodeURIComponent(s);
};
/** @param {any} env @param {string} col @param {string} id @param {string[]} [fields] @returns {Promise<Doc | null>} */
async function fget(env, col, id, fields) {
  const r = await F(env, "GET", "/" + col + "/" + eid(id) + (fields ? "?" + fields.map((f) => "mask.fieldPaths=" + encodeURIComponent(f)).join("&") : ""));
  if (r.status === 404) return null;
  if (!r.ok) throw new Error("db get " + r.status);
  return toDoc(await r.json());
}
/** جلب عدة مستندات بطلب واحد (:batchGet) لتفادي مشكلة N+1 */
async function fbatchGet(env, col, ids, fields, strict=false, batchSize=100) {
  const uniq = [...new Set((ids || []).filter(Boolean))];
  if (!uniq.length) return [];
  const t = await getToken(env);
  const out = [];
  for (let i = 0; i < uniq.length; i += batchSize) {
    const chunk = uniq.slice(i, i + batchSize);
    const body = { documents: chunk.map((id) => "projects/" + t.project + "/databases/(default)/documents/" + col + "/" + eid(id)) };
    if (fields && fields.length) body.mask = { fieldPaths: fields };
    try {
      const r = await F(env, "POST", ":batchGet", body);
      if (r.ok) {
        const rows = await r.json();
        if (Array.isArray(rows)) {
          for (const row of rows) if (row && row.found) out.push(toDoc(row.found));
          continue;
        }
      }
    } catch (_) { /* non-fatal */ }
    if (strict && batchSize > 100) throw Error("roster batch unavailable");
    for (let j = 0; j < chunk.length; j += 10) {
      const subChunk = chunk.slice(j, j + 10);
      const fallback = await Promise.all(subChunk.map((id) => strict ? fget(env,col,id,fields) : fget(env, col, id, fields).catch(() => null)));
      for (const d of fallback) if (d) out.push(d);
    }
  }
  return out;
}
async function fset(env, col, id, obj) {
  const r = await F(env, "PATCH", "/" + col + "/" + eid(id), { fields: encF(obj) });
  if (!r.ok) throw new Error("db set " + r.status + " " + (await r.text()).slice(0, 120));
}
async function fupd(env, col, id, obj) {
  const keys = Object.keys(obj || {});
  if (!keys.length) return;
  const qs = keys.map((k) => "updateMask.fieldPaths=" + encodeURIComponent(k)).join("&");
  const r = await F(env, "PATCH", "/" + col + "/" + eid(id) + "?" + qs, { fields: encF(obj) });
  if (!r.ok) throw new Error("db upd " + r.status + " " + (await r.text()).slice(0, 120));
}
async function fdel(env, col, id) { const r = await F(env, "DELETE", "/" + col + "/" + eid(id)); if (!r.ok && r.status !== 404) throw new Error("db del " + r.status + " " + (await r.text()).slice(0, 120)); }
async function fcreate(env, col, id, obj) {
  const r = await F(env, "POST", "/" + col + "?documentId=" + eid(id), { fields: encF(obj) });
  if (!r.ok && r.status!==409) throw new Error("db create "+r.status);
  return r.ok;
}
/** @param {any} env @param {string} col @param {any[]} [where] @param {number} [limit] @param {any} [desc] @param {any} [sel] @returns {Promise<Doc[]>} */
async function fq(env, col, where, limit, desc, sel) {
  const build = (ordered) => {
    const sq = { from: [{ collectionId: col }], limit: desc ? (ordered ? limit || 50 : 400) : limit || 20000 };
    if (where && where.length) {
      const fl = where.map(([f, v]) => ({ fieldFilter: { field: { fieldPath: f }, op: "EQUAL", value: enc(v) } }));
      sq.where = fl.length === 1 ? fl[0] : { compositeFilter: { op: "AND", filters: fl } };
    }
    if (desc && ordered) sq.orderBy = [{ field: { fieldPath: "__name__" }, direction: "DESCENDING" }];
    if (sel) sq.select = { fields: sel.map((f) => ({ fieldPath: f })) };
    return sq;
  };
  const run = (sq) => F(env, "POST", ":runQuery", { structuredQuery: sq });
  let ordered = !!desc;
  let r = await run(build(ordered));
  if (!r.ok && ordered) { console.error("fq: ordered query rejected, falling back", col, r.status); ordered = false; r = await run(build(false)); } // احتياط: لو رفض Firestore الترتيب نرجع للسلوك القديم
  if (!r.ok) throw new Error("db query " + col + " " + r.status + " " + (await r.text()).slice(0, 160));
  const L = (await r.json()).filter((x) => x.document).map((x) => toDoc(x.document));
  if (desc) return ordered ? L : L.sort((a, b) => (a.id < b.id ? 1 : -1)).slice(0, limit || 50);
  return L;
}
async function finc(env, col, id, field, delta, extra) {
  const t = await getToken(env);
  const name = "projects/" + t.project + "/databases/(default)/documents/" + col + "/" + eid(id);
  const hasExtra = !!(extra && Object.keys(extra).length);
  const w = hasExtra
    ? { update: { name, fields: encF(extra) }, updateMask: { fieldPaths: Object.keys(extra) }, updateTransforms: [{ fieldPath: field, increment: { integerValue: String(delta) } }] }
    : { transform: { document: name, fieldTransforms: [{ fieldPath: field, increment: { integerValue: String(delta) } }] } };
  const r = await F(env, "POST", ":commit", { writes: [w] });
  if (!r.ok) throw new Error("db inc " + r.status);
}
async function fcommit(env, writes) {
  const t = await getToken(env);
  const root = "projects/" + t.project + "/databases/(default)/documents/";
  const w = writes.map((x) => x(root));
  const r = await fetch(BASE(t) + ":commit", { method: "POST", headers: { authorization: "Bearer " + t.token, "content-type": "application/json" }, body: JSON.stringify({ writes: w }) });
  if (!r.ok) throw new Error("db commit " + r.status + " " + (await r.text()).slice(0, 120));
}
const wSet = (col, id, obj) => (root) => ({ update: { name: root + col + "/" + eid(id), fields: encF(obj) } });
// إضافة صفحة مع منع التكرار بشكل ذري: وثيقة dup تُنشأ بشرط عدم وجودها في نفس العملية (commit) التي تضيف الصفحة.
// إن كانت موجودة سابقاً تفشل العملية كلها فلا تُضاف الصفحة (حتى لو وصل الطلبان إلى نسختين مختلفتين من الخادم).
async function fappendOnce(env, id, fields, vals, dupKey, condition) {
  const t = await getToken(env);
  const root = "projects/" + t.project + "/databases/(default)/documents/";
  const w = [
    { update: { name: root + "dup/" + eid(dupKey), fields: encF({ t: Date.now() }) }, currentDocument: { exists: false } },
    { currentDocument:condition, update: { name: root + "sub/" + eid(id), fields: encF(fields) }, updateMask: { fieldPaths: Object.keys(fields) }, updateTransforms: [{ fieldPath: "pages", appendMissingElements: { values: vals.map(enc) } }] },
  ];
  const r = await fetch(BASE(t) + ":commit", { method: "POST", headers: { authorization: "Bearer " + t.token, "content-type": "application/json" }, body: JSON.stringify({ writes: w }) });
  if (r.ok) return true;
  const tx = await r.text();
  if (r.status===409 || r.status===412 || /ALREADY_EXISTS|FAILED_PRECONDITION/.test(tx)) return false;
  throw new Error("db commit " + r.status + " " + tx.slice(0, 120));
}

// ---------- تخزين صفحات الطلاب (رفع من داخل التطبيق) ----------
const MAXB = 700000; // أقصى حجم للصورة بعد الضغط (بايت)
// R2 إن رُبط باسم R2 في إعدادات Pages، وإلا Firestore (يكفي للتجارب الصغيرة فقط)
async function putPage(env, exam, code, k, buf) {
  // Concurrent attempts must never overwrite or clean up the winning object.
  k += "_" + crypto.randomUUID();
  if (env.R2) {
    const key = "p/" + exam + "/" + code + "/" + k + ".jpg";
    await env.R2.put(key, buf, { httpMetadata: { contentType: "image/jpeg" } });
    return key;
  }
  const id = "pg_" + exam + "_" + code + "_" + k;
  await fset(env, "pgi", id, { d: b64std(buf) });
  return "f/" + id;
}


// Conditional writes prevent concurrent clients from overwriting a room or a quota.
async function versionedDoc(env,col,id) {
  const path = "/" + col + "/" + eid(id);
  const res = await F(env,"GET",path);
  if (!res.ok && res.status !== 404) throw new Error("db read " + res.status);
  const raw = res.ok ? await res.json() : null;
  const condition = raw?.updateTime ? "updateTime=" + encodeURIComponent(raw.updateTime)
    : "exists=" + !!raw;
  return { condition: raw?.updateTime ? {updateTime:raw.updateTime} : {exists:!!raw}, value: toDoc(raw), save: async value => {
    const write = await F(env,"PATCH",path+"?currentDocument."+condition,{fields:encF(value)});
    if (write.ok) return true;
    if (write.status===409 || write.status===412 || (write.status===400 && (await write.text()).includes("FAILED_PRECONDITION"))) return false;
    throw new Error("db write " + write.status);
  }};
}

async function discardPage(env,ref) {
  if (ref.startsWith("p/") && env.R2) await env.R2.delete(ref).catch(()=>{});
  if (ref.startsWith("f/")) await fdel(env,"pgi",ref.slice(2)).catch(()=>{});
}

// Only use the unbounded legacy query while a required index is being built.
async function latestChallenges(env, fieldPath, code) {
  const r = await F(env, "POST", ":runQuery", {structuredQuery:{
    from:[{collectionId:"chl"}],
    where:{fieldFilter:{field:{fieldPath},op:"EQUAL",value:enc(code)}},
    orderBy:[{field:{fieldPath:"at"},direction:"DESCENDING"}], limit:30
  }});
  if (r.status === 400 && /FAILED_PRECONDITION|requires an index/i.test(await r.text())) {
    return fq(env,"chl",[[fieldPath,code]]);
  }
  if (!r.ok) throw Error("challenge list " + r.status);
  return (await r.json()).filter(row=>row.document).map(row=>toDoc(row.document));
}
