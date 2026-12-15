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
// يعمل عبر كل نسخ الـ Worker ولا يُمسح بإعادة التشغيل. عند عطل قاعدة البيانات لا نمنع أحداً (نكتفي بالذاكرة).
const RL_WIN = 600000; // 10 دقائق
async function rlId(k) {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(k));
  return "rl_" + [...new Uint8Array(d)].slice(0, 16).map((b) => b.toString(16).padStart(2, "0")).join("");
}
async function rlBlocked(env, lims) { // lims: [{ k, max }]
  for (const l of lims) {
    if (blocked(l.k, l.max)) return true;
    try { const r = await fget(env, "rl", await rlId(l.k)); l.seen = !!r; if (r && Number(r.n) >= l.max && Number(r.t) > Date.now()) return true; } catch (e) { /* ignore */ }
  }
  return false;
}
async function rlFail(env, lims) {
  const now = Date.now();
  for (const l of lims) {
    fail(l.k);
    try {
      const id = await rlId(l.k);
      const cur = await fget(env, "rl", id).catch(() => null);
      if (!cur || Number(cur.t || 0) <= now) {
        await fset(env, "rl", id, { n: 1, t: now + RL_WIN });
      } else {
        await finc(env, "rl", id, "n", 1, { t: now + RL_WIN });
      }
    } catch (e) { /* ignore */ }
  }
}
async function rlClear(env, lims) { // عند نجاح الدخول نصفّر عدّاد (IP|الكود) فقط
  const l = lims[0]; FAILS.delete(l.k);
  if (l.seen) { try { await fdel(env, "rl", await rlId(l.k)); } catch (e) { /* ignore */ } }
}

async function login(env, req, b) {
  const ip = req.headers.get("CF-Connecting-IP") || "x";
  const code = lc(b.c);
  const pw = String(b.n || "");
  if (!code || !pw) return bad("أدخل الكود والاسم");
  // قيد صارم على المحاولات الخاطئة فقط: 3 محاولات خاطئة كل 10 دقائق لكل جهاز/IP (الدخول الصحيح لا يُقيّد)
  const lims = [{ k: failKey(req, code), max: 3 }, { k: "adm_ip|" + ip, max: 3 }, { k: "code|" + code, max: (code === "owner" || code === "admin") ? 60 : 6 }];
  if (await rlBlocked(env, lims)) return bad("تجاوزت الحد المسموح للمحاولات الخاطئة (3 محاولات كل 10 دقائق). حاول بعد 10 دقائق.", 429);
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
    code: u.code || u.id, name: u.name, role: u.role, email: u.email || "",
    grd: u.grd || "", gid: sg(u)[0] || "", gids: sg(u),
    prov: u.prov || "", pph: u.pph || "", sph: u.sph || "",
    tg: !!u.tgid, locked: isLocked(u), exp: Number(u.exp) || 0,
    trialEnd: tEnd, subEnd: sEnd, subActive: active, subStatus: st,
    subRemainingMs: active ? Math.max(0, endMs - now) : 0, monthlyCode: u.monthlyCode || "",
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

