// @ts-check
// ---------- انتهاء كود الطالب بعد شهر من التفعيل ----------
// التفعيل = إنشاء الحساب أو فتحه من المدير/النائب. الانتهاء بعد شهر ميلادي كامل بالضبط (بتوقيت UTC).
const addMonth = (ts) => {
  const d = new Date(ts), day = d.getUTCDate();
  d.setUTCDate(1); d.setUTCMonth(d.getUTCMonth() + 1);
  const last = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 0)).getUTCDate();
  d.setUTCDate(Math.min(day, last));
  return d.getTime();
};
const TRIAL_MS = 3 * 3600000;
const hasActiveAccess = (u, now = Date.now()) => {
  if (!u || u.role !== "student") return true;
  if (u.locked) return false;
  const tEnd = Number(u.trialEnd || 0);
  const sEnd = Number(u.subEnd || 0);
  if (tEnd > now || sEnd > now) return true;
  if (u.trialEnd === undefined && u.subEnd === undefined && Number(u.exp || 0) > now) return true;
  return false;
};
const subStatusOf = (u, now = Date.now()) => {
  if (!u || u.role !== "student") return "active";
  if (Number(u.subEnd || 0) > now) return "active";
  if (u.trialEnd === undefined && u.subEnd === undefined && Number(u.exp || 0) > now) return "active";
  if (Number(u.trialEnd || 0) > now) return "trial";
  return "expired";
};
const isExpired = (u) => !!u && u.role === "student" && !hasActiveAccess(u);
const isLocked = (u) => !!u && !!u.locked;

// ---------- حد محاولات الدخول الدائم (Firestore) ----------
// Firestore is authoritative. A conditional reservation precedes credential checks.
const RL_WIN = 600000; // 10 دقائق
async function rlId(k) {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(k));
  return "rl_" + [...new Uint8Array(d)].slice(0, 16).map((b) => b.toString(16).padStart(2, "0")).join("");
}
const cooldown = new Map();
async function rlBlocked(env, lims) {
  for (const l of lims) {
    const id = await rlId(l.k);
    if (cooldown.get(id)>Date.now()) return true;
    l.slot = crypto.randomUUID();
    for (let i = 0; ; i++) {
      const doc = await versionedDoc(env, "rl", id);
      const now = Date.now();
      const current = doc.value && doc.value.t > now ? doc.value : null;
      const n = Number(current?.n || 0);
      if (n >= l.max) return true;
      if (i >= 8) throw new Error("rate contention");
      if (await doc.save({n:n+1,t:now+RL_WIN,last:l.slot})) {
        if (n+1 === l.max) l.full = id;
        break;
      }
    }
  }
  return false;
}
// Failed attempts keep their reservation. A successful login may clear only
// the snapshot it owns, never an intervening attempt from another isolate.
async function rlFail(_env, lims) {
  // Cool down bursts locally without replacing the Firestore reservation.
  for (const l of lims) if (l.full) {
    if(cooldown.size>=4096)cooldown.delete(cooldown.keys().next().value);
    cooldown.set(l.full,Date.now()+1000);
  }
}
async function rlClear(env, lims) {
  for (const l of lims) {
    const doc = await versionedDoc(env, "rl", await rlId(l.k));
    if (doc.value?.last === l.slot) await doc.save({n:0,t:0});
  }
}

async function login(env, req, b) {
  const ip = req.headers.get("CF-Connecting-IP") || "x";
  const code = lc(b.c);
  const pw = String(b.n || "");
  if (typeof b.c !== "string" || typeof b.n !== "string" || code.length>96 || pw.length>256 || !code || !pw) return bad("أدخل الكود والاسم");
  // The app persists d in secure storage. Separate legacy clients from identified devices.
  const device = typeof b.d === "string" && /^[A-Za-z0-9_.:-]{1,128}$/.test(b.d) ? b.d : "";
  const lims = [{ k: JSON.stringify(["staff-login", ip, device]), max: 4 }];
  if (await rlBlocked(env, lims)) return bad("تجاوزت 4 محاولات خاطئة على هذا الجهاز. حاول بعد 10 دقائق.", 429);
  /** @type {any} */
  let user = null;
  const secrets = { owner: env.OWNER_PASS, admin: env.ADMIN_PASS };
  if (code === "owner" || code === "admin") {
    if (secrets[code] && teq(pw, secrets[code])) user = { code, name: code === "owner" ? "المالك" : "المدير", role: code };
  } else {
    const u = await fget(env, "usr", code);
    if (u) {
      const hp = !!(u.pwh && u.pws);
      let match = false;
      if (u.role === "assistant") match = hp ? teq(await pwHash(pw, u.pws), u.pwh) : !!(env.ASSIST_PASS && teq(pw, env.ASSIST_PASS));
      else if (u.role === "deputy" || u.role === "teacher" || u.role === "group_admin") match = hp && teq(await pwHash(pw, u.pws), u.pwh);
      else if (u.role === "grader") {
        match = hp ? teq(await pwHash(pw, u.pws), u.pwh) : (env.LEGACY_GRADER_NAME_LOGIN === "1" && teq(pw, String(u.name || "")));
      }
      else {
        return bad("تم إيقاف دخول الطلاب بالكود. يرجى التسجيل والدخول عبر حساب Google.", 403);
      }
      if (match) {
        if (u.locked) return bad("هذا الحساب موقوف مؤقتاً. راجع الإدارة.", 403);
        user = u;
      }
    }
  }
  if (!user) { await rlFail(env, lims); await new Promise((r) => setTimeout(r, 400)); return bad("الكود أو الاسم غير صحيح", 401); }
  await rlClear(env, lims);
  let sessEnd = Date.now() + SESSION_MS;
  if (user.role === "student" && Number(user.exp) > 0) sessEnd = Math.min(sessEnd, Number(user.exp));
  const tp = { c: user.code, r: user.role, n: user.name, e: sessEnd };
  if (user.role === "owner" || user.role === "admin") tp.pv = await passVer(env, user.role);
  else if (user.role !== "student") tp.pv = user.pws || ""; // تغيير كلمة المرور يُنهي جلسات الكادر القديمة
  const token = await mkToken(env, tp);
  return sessionResponse({ user: pub(user), now: Date.now(), bot: await botName(env) }, token);
}
const pub = (u) => {
  const now = Date.now();
  const tEnd = Number(u.trialEnd || 0);
  const sEnd = Number(u.subEnd || 0);
  const active = hasActiveAccess(u, now);
  const st = subStatusOf(u, now);
  const endMs = Math.max(sEnd, tEnd, Number(u.exp || 0));
  return {
    ...(u.role === "student" ? {examOverview: true} : {}),
    code: u.code || u.id, name: u.name, role: u.role, email: u.email || "",
    grd: u.grd || "", gid: sg(u)[0] || "", gids: sg(u),
    prov: u.prov || "", pph: u.pph || "", sph: u.sph || "",
    tg: !!u.tgid, locked: isLocked(u), exp: Number(u.exp) || 0,
    trialEnd: tEnd, subEnd: sEnd, subActive: active, subStatus: st,
    subRemainingMs: active ? Math.max(0, endMs - now) : 0,
    avatar: u.avatar || "", profileCompleted: u.profileCompleted === true,
  };
};
const STAFF = ["owner", "admin", "deputy", "group_admin", "teacher", "assistant", "grader"];
const ADM = ["owner", "admin", "deputy"]; // الإدارة: المالك والمدير ونائب المدير (نائب المدير بصلاحيات محدودة)
const MGR = ["owner", "admin", "deputy", "group_admin", "teacher"]; // يديرون ضمن نطاق المجموعة
const FULL = ["owner", "admin"];          // صلاحيات المدير الكاملة فقط (الحذف، إنشاء الطلاب، التنظيف، وضع التجربة...)
async function pwHash(pw, salt) {
  const k = await crypto.subtle.importKey("raw", new TextEncoder().encode(String(pw)), "PBKDF2", false, ["deriveBits"]);
  const bits = await crypto.subtle.deriveBits({ name: "PBKDF2", hash: "SHA-256", salt: new TextEncoder().encode(salt), iterations: 100000 }, k, 256);
  return [...new Uint8Array(bits)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

