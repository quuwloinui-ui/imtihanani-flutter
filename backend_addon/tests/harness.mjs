// يشغّل _worker.js الحقيقي كاملاً (دخول + جلسات + أدوار) فوق Firestore وهمي في الذاكرة.
import crypto from "node:crypto";
if (!globalThis.crypto) globalThis.crypto = crypto.webcrypto;
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
export const SECRET = "test-session-secret";
const { privateKey } = crypto.generateKeyPairSync("rsa", { modulusLength: 2048 });
const FIREBASE_KEY = JSON.stringify({
  client_email: "t@t.iam.gserviceaccount.com", project_id: "test-proj",
  private_key: privateKey.export({ type: "pkcs8", format: "pem" }),
});

const b64u = (b) => Buffer.from(b).toString("base64url");
export function mkToken(payload) {
  const body = b64u(JSON.stringify(payload));
  return body + "." + crypto.createHmac("sha256", SECRET).update(body).digest("base64url");
}

// ---- Firestore REST وهمي ----
const enc = (v) => {
  if (v === null || v === undefined) return { nullValue: null };
  if (typeof v === "string") return { stringValue: v };
  if (typeof v === "boolean") return { booleanValue: v };
  if (typeof v === "number") return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(enc) } };
  return { mapValue: { fields: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, enc(x)])) } };
};
const dec = (v) => {
  if ("stringValue" in v) return v.stringValue;
  if ("integerValue" in v) return Number(v.integerValue);
  if ("doubleValue" in v) return v.doubleValue;
  if ("booleanValue" in v) return v.booleanValue;
  if ("arrayValue" in v) return (v.arrayValue.values || []).map(dec);
  if ("mapValue" in v) return Object.fromEntries(Object.entries(v.mapValue.fields || {}).map(([k, x]) => [k, dec(x)]));
  return null;
};
const R = (status, obj) => new Response(JSON.stringify(obj ?? {}), { status, headers: { "content-type": "application/json" } });

export function makeDb() {
  const store = new Map(); // "col/id" -> {field: decodedValue}
  const indexed=new Map();
  const calls = [];
  const versions=new Map();
  const stamp=k=>new Date(1700000000000+(versions.get(k)||0)).toISOString();
  const bump=k=>versions.set(k,(versions.get(k)||0)+1);
  const docRes = (k) => ({ updateTime:stamp(k),name: "projects/test-proj/databases/(default)/documents/" + k, fields: Object.fromEntries(Object.entries(store.get(k)).map(([f, x]) => [f, enc(x)])) });
  const fields = (o) => Object.fromEntries(Object.entries(o || {}).map(([k, x]) => [k, dec(x)]));
  async function fake(input, init = {}) {
    const url = new URL(typeof input === "string" ? input : input.url);
    const method = (init.method || "GET").toUpperCase();
    let body = null; try { body = init.body ? JSON.parse(init.body) : null; } catch { body = null; }
    calls.push(method + " " + url.pathname);
    if (url.hostname === "oauth2.googleapis.com") return R(200, { access_token: "tok" });
    if (url.hostname !== "firestore.googleapis.com") return R(200, {});
    const rel = decodeURIComponent(url.pathname.split("/documents")[1] || "");
    if (rel === ":runQuery"||rel===":runAggregationQuery") {
      const sq = body.structuredQuery||body.structuredAggregationQuery.structuredQuery, col = sq.from[0].collectionId;
      const flt = !sq.where ? [] : sq.where.compositeFilter ? sq.where.compositeFilter.filters : [sq.where];
      const out = [];
      const member=flt.find(f=>f.fieldFilter.field.fieldPath==="memberCodes")?.fieldFilter;
      const subset=col==="srm"&&member?indexed.get(dec(member.value)):null;
      for (const [k, d] of subset||store) {
        if (!k.startsWith(col + "/")) continue;
        if(sq.orderBy?.[0].field.fieldPath==="__name__"&&sq.startAt){
          if(k<=decodeURIComponent(sq.startAt.values[0].referenceValue.split("/documents/")[1]))continue;
        }else if(sq.orderBy?.[0].field.fieldPath==="roomOrder"){
          if(!d.roomOrder||sq.startAt&&d.roomOrder>=dec(sq.startAt.values[0]))continue;
        }else if(sq.startAt){
          const value=d[sq.orderBy[0].field.fieldPath];
          const start=dec(sq.startAt.values[0]);
          if(!value||value<start||(!sq.startAt.before&&value===start)||value>dec(sq.endAt.values[0]))continue;
        }
        if (flt.every((f) => f.fieldFilter.op==="IN"?dec(f.fieldFilter.value).includes(d[f.fieldFilter.field.fieldPath]):f.fieldFilter.op==="LESS_THAN_OR_EQUAL"?d[f.fieldFilter.field.fieldPath]<=dec(f.fieldFilter.value):f.fieldFilter.op==="ARRAY_CONTAINS"?d[f.fieldFilter.field.fieldPath]?.includes(dec(f.fieldFilter.value)):f.fieldFilter.op==="GREATER_THAN"?d[f.fieldFilter.field.fieldPath]>dec(f.fieldFilter.value):JSON.stringify(d[f.fieldFilter.field.fieldPath] ?? null) === JSON.stringify(dec(f.fieldFilter.value)))) out.push({ document: docRes(k) });
      }
      if(rel===":runAggregationQuery")return R(200,[{result:{aggregateFields:{ahead:{integerValue:String(out.length)}}}}]);
      const field=sq.orderBy?.[0]?.field.fieldPath;
      if(field==="__name__")out.sort((x,y)=>(x.document.name<y.document.name?-1:1)*(sq.orderBy[0].direction==="DESCENDING"?-1:1));
      else if(field==="roomOrder")out.sort((x,y)=>dec(x.document.fields.roomOrder)<dec(y.document.fields.roomOrder)?1:-1);
      else if(field==="directory")out.sort((x,y)=>dec(x.document.fields.directory)<dec(y.document.fields.directory)?-1:1);
      else if(field)out.sort((x,y)=>dec(y.document.fields[field])-dec(x.document.fields[field]));
      return R(200, out.slice(0, sq.limit || 1e9));
    }
    if (rel === ":batchGet") {
      const out = [];
      for (const full of body.documents || []) {
        const k = decodeURIComponent(String(full).split("/documents/")[1] || "");
        if (store.has(k)) out.push({ found: docRes(k) });
        else out.push({ missing: full });
      }
      return R(200, out);
    }
    if (rel === ":commit") {
      for (const w of body.writes) {
        if (w.delete) continue;
        const k = decodeURIComponent(w.update.name.split("/documents/")[1]);
        if(w.currentDocument?.updateTime&&stamp(k)!==w.currentDocument.updateTime)return R(409,{});
        if (w.currentDocument && w.currentDocument.exists === false && store.has(k)) return R(409, { error: "ALREADY_EXISTS" });
      }
      for (const w of body.writes) {
        if (w.delete) {
          store.delete(decodeURIComponent(w.delete.split("/documents/")[1]));
          continue;
        }
        const k = decodeURIComponent(w.update.name.split("/documents/")[1]);
        const cur = store.get(k) || {};
        const nf = fields(w.update.fields);
        for (const t of w.updateTransforms || []) {
          if (t.increment) {
            nf[t.fieldPath] = (Number(cur[t.fieldPath]) || 0) + Number(dec(t.increment));
          } else if (t.appendMissingElements) {
            const arr = cur[t.fieldPath] || [];
            for (const v of t.appendMissingElements.values.map(dec)) if (!arr.some((x) => JSON.stringify(x) === JSON.stringify(v))) arr.push(v);
            nf[t.fieldPath] = arr;
          }
        }
        bump(k);store.set(k, w.updateMask?{ ...cur, ...nf }:nf);
      }
      return R(200, {});
    }
    const parts = rel.replace(/^\//, "").split("/");
    const col = parts[0], id = parts[1], k = col + "/" + id;
    if (method === "GET") return store.has(k) ? R(200, docRes(k)) : R(404, {});
    if (method === "DELETE") { store.delete(k); return R(200, {}); }
    if (method === "POST") { const did = url.searchParams.get("documentId"); const kk = col + "/" + did; if (store.has(kk)) return R(409, {}); store.set(kk, fields(body.fields)); return R(200, {}); }
    if (method === "PATCH") {
      const expected=url.searchParams.get("currentDocument.updateTime");
      if((expected&&expected!==stamp(k))||(url.searchParams.get("currentDocument.exists")==="false"&&store.has(k)))return R(409,{});
      bump(k);
      const mask = url.searchParams.getAll("updateMask.fieldPaths");
      const nf = fields(body.fields);
      if (mask.length) store.set(k, { ...(store.get(k) || {}), ...nf }); else store.set(k, nf);
      return R(200, {});
    }
    return R(200, {});
  }
  return { store,indexed, calls, fake, seed: (col, id, obj) => store.set(col + "/" + id, { id, code: id, ...obj }) };
}

export async function loadWorker() {
  const mod = await import(pathToFileURL(path.join(here, "..", "_worker.js")).href + "?t=" + Math.random());
  return mod.default;
}

export const ROLES = ["student", "grader", "assistant", "teacher", "group_admin", "deputy", "admin", "owner"];

export function makeApp() {
  const db = makeDb();
  globalThis.fetch = db.fake;
  const env = {
    SESSION_SECRET: SECRET, FIREBASE_KEY, WEBHOOK_SECRET: "wh", ADMIN_PASS: "x", OWNER_PASS: "y",
    ASSETS: { fetch: async () => new Response("asset") },
  };
  for (const r of ROLES.filter((r) => r !== "owner" && r !== "admin")) db.seed("usr", r + "1", { name: r, role: r, locked: false, gids: [], exp: Date.now() + 9e11, trialEnd: Date.now() + 9e11, subEnd: Date.now() + 9e11 });
  db.seed("usr", "student2", { name: "s2", role: "student", locked: false, gids: [], exp: Date.now() + 9e11, subEnd: Date.now() + 9e11 });
  return { db, env };
}

export async function call(worker, env, role, method, pathAndQuery, body, opts = {}) {
  const headers = { "content-type": "application/json", "CF-Connecting-IP": "1.1.1.1" };
  if (role) {
    const c = opts.code || (role === "guest" ? "guest_x" : role + "1");
    const payload = { generation:opts.generation, r: role, n: role, c, e: Date.now() + 3600000 };
    if (role === "owner" || role === "admin") {
      const pass = role === "owner" ? env.OWNER_PASS : env.ADMIN_PASS;
      const d = crypto.createHash("sha256").update(SECRET + "|" + role + "|" + pass).digest();
      payload.pv = [...d.subarray(0, 6)].map((b) => b.toString(16).padStart(2, "0")).join("");
    }
    headers.cookie = "__Host-session=" + encodeURIComponent(mkToken(payload));
  }
  const req = new Request("https://app.test" + pathAndQuery, { method, headers, body: body ? JSON.stringify(body) : undefined });
  const res = await worker.fetch(req, env);
  let json = null; try { json = await res.clone().json(); } catch {}
  return { status: res.status, json, headers:res.headers };
}
