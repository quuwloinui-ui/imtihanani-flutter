// @ts-check
  // users
  if (p === "/api/users" && isStaff) {
    const role = url.searchParams.get("role") || "student";
    if (!["student", "grader", "assistant", "deputy", "teacher", "group_admin"].includes(role)) return bad("دور غير معروف");
    if ((A.r === "grader" || A.r === "assistant") && role !== "student") return J({ users: [] }); // لا تُكشف أكواد المصححين/المساعدين لغير الإدارة
    if ((role === "deputy" || role === "group_admin") && !FULL.includes(A.r)) return bad("غير مسموح", 403);
    if (role === "teacher" && !ADM.includes(A.r) && A.r !== "teacher") return bad("غير مسموح", 403);
    if (role === "deputy" && !FULL.includes(A.r)) return bad("غير مسموح", 403);
    if (url.searchParams.get("fresh") === "1" && MGR.includes(A.r) && Date.now() - FRESH_AT > 700) { FRESH_AT = Date.now(); bust("stu"); bust("usr:"); }
    let list = await usersOf(env, A, role);
    if ((A.r === "teacher" || A.r === "group_admin") && role !== "student") {
      const gl = (await groups(env)).filter((g) => (A.r === "teacher" ? g.teachers : g.admins).includes(A.c));
      const assigned = new Set(gl.flatMap((g) => (role === "grader" ? g.graders : g.assts)));
      list = list.filter((u) => u.id === A.c || !u.own || u.own === A.c || assigned.has(u.id));
    }
    if (role === "teacher" && A.r === "teacher") list = list.filter((u) => u.id === A.c);
    return J({ users: list.map(fullU) });
  }
  if (p === "/api/student/find" && MGR.includes(A.r)) { // بحث عن طالب موجود لإضافته لمجموعة أخرى
    const q = norm(url.searchParams.get("q")); if (q.length < 2) return J({ users: [] });
    const gl = await groups(env), gn = new Map(gl.map((g) => [g.id, g.name]));
    const L = (await usersOf(env, A, "student")).filter((u) => norm(u.name).includes(q) || String(u.id).toLowerCase() === q).slice(0, 15);
    return J({ users: L.map((u) => ({ code: u.id, name: u.name, gids: sg(u), groups: sg(u).map((g) => gn.get(g)).filter(Boolean) })) });
  }
  if (p === "/api/user" && MGR.includes(A.r)) {
    const role = ["student", "grader", "assistant", "deputy", "teacher", "group_admin"].includes(body.role) ? body.role : "student";
    if (A.r === "deputy" && ["deputy", "group_admin"].includes(role)) return bad("لا تملك صلاحية إنشاء هذا الدور", 403);
    if (role === "group_admin" && !FULL.includes(A.r)) return bad("إنشاء مسؤول المجموعة من صلاحية المدير فقط", 403);
    if ((A.r === "teacher" || A.r === "group_admin") && !["student", "grader", "assistant"].includes(role)) return bad("يمكنك إضافة الطلاب والمصححين والمساعدين ضمن مجموعتك فقط", 403);
    const name = String(body.name || "").trim().slice(0, 80);
    if (!name) return bad("الاسم مطلوب");
    const gall = (await groups(env)).map((g) => g.id);
    let gids = cleanG(body.gids !== undefined ? body.gids : body.gid ? [body.gid] : []).filter((g) => gall.includes(g));
    if (A.r === "teacher" || A.r === "group_admin") {
      const mine = await myGroupIds(env, A);
      if (!mine.length) return bad("لم تُسند إليك مجموعة بعد", 403);
      if (!gids.length && role === "student") gids = [mine[0]];
      if (!gids.every((g) => mine.includes(g))) return bad("يمكنك الإضافة لمجموعاتك فقط", 403);
    }
    let cred = {};
    if (role !== "student") {
      const dpw = String(body.pw || ""); if (dpw.length < 6) return bad("كلمة المرور 6 أحرف على الأقل");
      const pws = genCode(16); cred = { pws, pwh: await pwHash(dpw, pws) };
    }
    const code = lc(body.code) || genCode(8);
    if (["owner", "admin"].includes(code)) return bad("كود محجوز");
    if (code.includes("__")) return bad("كود غير صالح");
    if (body.code && (code.length < 8 || !/^[a-z0-9_-]{8,40}$/.test(code))) return bad("الكود المخصص 8 أحرف على الأقل");
    const own = (A.r === "teacher" || A.r === "group_admin") && role !== "student" ? A.c : "";
    if (!(await fcreate(env, "usr", code, { code, name, role, grd: "", gid: role === "student" ? gids[0] || "" : "", gids: role === "student" ? gids : [], own, prov: String(body.prov || "").slice(0, 40), pph: String(body.pph || "").slice(0, 20), sph: String(body.sph || "").slice(0, 20), tgid: "", dev: "", locked: false, exp: role === "student" ? addMonth(Date.now()) : 0, at: Date.now(), ...cred }))) return bad("الكود مستخدم");
    if (role === "student" && gids.length) await syncMemberships(env, code, [], gids, A.c);
    if (role !== "student" && gids.length) await attachTo(env, gids, code, role === "teacher" ? "teachers" : role === "grader" ? "graders" : role === "group_admin" ? "admins" : "assts");
    bust("stu"); bust("usr:");
    return J({ user: { code, name, role } });
  }
  if (p === "/api/users/bulk" && MGR.includes(A.r)) {
    const rows = (Array.isArray(body.names) ? body.names : []).map((x) => (typeof x === "string" ? { name: x } : x || {})).filter((x) => String(x.name || "").trim()).slice(0, 400);
    if (!rows.length) return bad("لا توجد أسماء");
    const gall = (await groups(env)).map((g) => g.id);
    let gids = cleanG(body.gids !== undefined ? body.gids : body.gid ? [body.gid] : []).filter((g) => gall.includes(g));
    if (A.r === "teacher" || A.r === "group_admin") { const mine = await myGroupIds(env, A); if (!gids.length) gids = mine.slice(0, 1); if (!gids.length || !gids.every((g) => mine.includes(g))) return bad("يمكنك الإضافة لمجموعاتك فقط", 403); }
    const out = [];
    const ws = rows.map((r) => { const code = genCode(8), name = String(r.name).trim().slice(0, 80); out.push({ code, name }); return wSet("usr", code, { code, name, role: "student", grd: "", gid: gids[0] || "", gids, prov: String(r.prov || "").slice(0, 40), pph: String(r.pph || "").slice(0, 20), sph: String(r.sph || "").slice(0, 20), tgid: "", dev: "", locked: false, exp: addMonth(Date.now()), at: Date.now() }); });
    await fcommit(env, ws); await syncMembershipBatch(env, out.map((u) => ({ code: u.code, before: [], after: gids })), A.c); bust("stu");
    return J({ users: out });
  }
  if (p === "/api/user/groups" && MGR.includes(A.r)) { // ضبط مجموعات الطالب: add / remove / set. المدرس يؤثر على مجموعاته فقط
    const code = lc(body.code); const u = await fget(env, "usr", code);
    if (!u || u.role !== "student") return bad("الطالب غير موجود", 404);
    const gall = (await groups(env)).map((g) => g.id);
    const mine = (A.r === "teacher" || A.r === "group_admin") ? await myGroupIds(env, A) : null;
    const cur = sg(u); if (mine && !hit(cur, mine)) return bad("ليس من طلاب مجموعاتك", 403); const ok = (g) => gall.includes(g) && (!mine || mine.includes(g));
    let nx;
    if (Array.isArray(body.set)) { const want = cleanG(body.set); if (!want.every(ok)) return bad("مجموعة غير مسموحة", 403); nx = mine ? uniq([...cur.filter((g) => !mine.includes(g)), ...want]) : want; }
    else { const add = cleanG(body.add), rem = cleanG(body.remove); if (![...add, ...rem].every(ok)) return bad("مجموعة غير مسموحة", 403); nx = uniq([...cur.filter((g) => !rem.includes(g)), ...add]); }
    await fupd(env, "usr", code, { gids: nx, gid: nx[0] || "" });
    await syncMemberships(env, code, cur, nx, A.c);
    bust("stu"); bust("usr:"); bust("ug:");
    return J({ ok: true, gids: nx });
  }
  if (p === "/api/user/edit" && MGR.includes(A.r)) {
    const code = lc(body.code); const u = await fget(env, "usr", code);
    if (!u) return bad("غير موجود", 404);
    if (A.r === "deputy" || A.r === "teacher" || A.r === "group_admin") { // نائب المدير والمدرس: إيقاف/تفعيل كود الطالب فقط (المدرس لطلاب مجموعاته)
      if (u.role !== "student") return bad("غير مسموح", 403);
      if ((A.r === "teacher" || A.r === "group_admin") && !hit(sg(u), await myGroupIds(env, A))) return bad("ليس من طلاب مجموعاتك", 403);
      if (body.lock === undefined) return bad("صلاحيتك إيقاف الكود أو تفعيله فقط", 403);
      if (!body.lock && !["deputy"].includes(A.r)) return bad("إعادة تفعيل الكود من المدير أو نائبه فقط", 403);
      await fupd(env, "usr", code, body.lock ? { locked: true } : { locked: false, subEnd: addMonth(Date.now()), exp: addMonth(Date.now()) }); // التفعيل يبدأ شهراً جديداً
      bust("stu"); bust("usr:"); bust("ug:"); bust("acc:"); TGU.clear();
      return J({ ok: true });
    }
    const patch = {};
    if (body.pw !== undefined && u.role !== "student") { const dpw = String(body.pw); if (dpw.length < 6) return bad("كلمة المرور 6 أحرف على الأقل"); const pws = genCode(16); patch.pws = pws; patch.pwh = await pwHash(dpw, pws); }
    if (body.name !== undefined) { const nn = String(body.name).trim().slice(0, 80); if (!nn) return bad("الاسم مطلوب"); patch.name = nn; }
    for (const k of ["prov", "pph", "sph"]) if (body[k] !== undefined) patch[k] = String(body[k]).slice(0, 40);
    if (body.gids !== undefined || body.gid !== undefined) {
      const nx = cleanG(body.gids !== undefined ? body.gids : [body.gid]);
      const valid = new Set((await groups(env)).map((g) => g.id));
      if (nx.some((g) => !valid.has(g))) return bad("توجد مجموعة غير موجودة", 400);
      patch.gids = nx; patch.gid = nx[0] || "";
    }
    if (body.lock !== undefined) { patch.locked = !!body.lock; if (!body.lock && u.role === "student") { const nx = addMonth(Date.now()); patch.subEnd = nx; patch.exp = nx; } }
    if (body.unlink) { patch.tgid = ""; patch.dev = ""; if (u.tgid) await fdel(env, "tgu", u.tgid); }
    if (body.unbind) patch.dev = "";
    if (Object.keys(patch).length) await fupd(env, "usr", code, patch);
    if (patch.gids !== undefined && u.role === "student") await syncMemberships(env, code, sg(u), patch.gids, A.c);
    bust("stu"); bust("usr:"); bust("ug:"); bust("acc:"); TGU.clear();
    return J({ ok: true });
  }
  if (p === "/api/user/del" && FULL.includes(A.r)) {
    const code = lc(body.code); if (!code) return bad("المعرف مطلوب");
    const u = await fget(env, "usr", code);
    if (u && u.tgid) await fdel(env, "tgu", u.tgid);
    await fdel(env, "usr", code); bust("stu"); bust("usr:"); bust("ug:"); bust("acc:"); TGU.clear();
    return J({ ok: true });
  }
  if (p === "/api/assign/auto" && ADM.includes(A.r)) {
    const gr = (await fq(env, "usr", [["role", "grader"]], 500)).map((g) => g.id).sort();
    if (!gr.length) return bad("أضف مصححاً أولاً");
    const un = (await fq(env, "usr", [["role", "student"]], 20000)).filter((u) => !u.grd);
    const ws = un.map((u, i) => (root) => ({ update: { name: root + "usr/" + eid(u.id), fields: encF({ grd: gr[i % gr.length] }) }, updateMask: { fieldPaths: ["grd"] } }));
    for (let i = 0; i < ws.length; i += 400) await fcommit(env, ws.slice(i, i + 400));
    bust("stu");
    return J({ assigned: un.length });
  }

  if (p === "/api/profile/prov" && req.method === "POST") {
    const prov = String(body.prov || "").trim().slice(0, 40);
    if (!prov) return bad("اختر المحافظة");
    await fupd(env, "usr", A.c, { prov });
    bust("stu"); bust("acc:");
    return J({ ok: true, prov });
  }
  if (p === "/api/profile/update" && req.method === "POST") {
    const u = await fget(env, "usr", A.c);
    if (!u) return bad("الحساب غير موجود", 404);
    const fullName = String(body.name || "").trim().slice(0, 80);
    if (fullName.split(/\s+/).filter(Boolean).length < 2) {
      return bad("يرجى كتابة الاسم الثلاثي الكامل");
    }
    const prov = String(body.prov || u.prov || "").trim().slice(0, 40);
    let avatar = u.avatar || "";
    if (body.avatar !== undefined) {
      const raw = String(body.avatar || "");
      if (raw === "") {
        avatar = "";
      } else if (/^av_[1-8]$/.test(raw)) {
        avatar = raw;
      } else {
        const m = raw.match(/^data:image\/(jpeg|png|webp);base64,([A-Za-z0-9+/=]+)$/);
        if (!m || raw.length > 350000) return bad("صورة الملف الشخصي غير صالحة");
        avatar = raw;
      }
    }
    await fupd(env, "usr", A.c, { name: fullName, prov, avatar, profileCompleted: true });
    bust("stu"); bust("usr:"); bust("acc:");
    const updated = { ...u, name: fullName, prov, avatar, profileCompleted: true };
    return J({ ok: true, user: pub(updated) });
  }
  if (p === "/api/subscription/status") {
    const u = await fget(env, "usr", A.c);
    if (!u) return bad("الحساب غير موجود", 404);
    const reqs = await fq(env, "subreq", [["code", A.c]], 20).catch(() => []);
    reqs.sort((a, b) => (b.at || 0) - (a.at || 0));
    return J({ user: pub(u), requests: reqs.slice(0, 5) });
  }
  if (p === "/api/subscription/request" && req.method === "POST") {
    if (!ipRate("subreq|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
    const fullName = String(body.fullName || A.n || "").trim().slice(0, 80);
    if (!fullName) return bad("أدخل الاسم الثلاثي");
    const id = "sr_" + Date.now().toString(36) + "_" + genCode(4).toLowerCase();
    const doc = { id, code: A.c, name: A.n || fullName, fullName, method: "telegram", status: "pending", at: Date.now() };
    await fset(env, "subreq", id, doc);
    return J({ ok: true, request: doc });
  }
  if (p === "/api/subscription/requests" && ADM.includes(A.r)) {
    const list = await fq(env, "subreq", [], 200).catch(() => []);
    list.sort((a, b) => (b.at || 0) - (a.at || 0));
    return J({ requests: list });
  }
  if (p === "/api/subscription/activate" && req.method === "POST" && ADM.includes(A.r)) {
    const code = lc(body.code);
    const u = await fget(env, "usr", code);
    if (!u || u.role !== "student") return bad("الطالب غير موجود", 404);
    const nx = addMonth(Date.now());
    await fupd(env, "usr", code, { locked: false, subEnd: nx, exp: nx, lastActivatedAt: Date.now() });
    const reqId = String(body.requestId || "").trim();
    if (reqId && !reqId.includes("/")) {
      await fupd(env, "subreq", reqId, { status: "approved", by: A.c, approvedAt: Date.now() }).catch(() => {});
    }
    bust("stu"); bust("usr:"); bust("acc:");
    return J({ ok: true, subEnd: nx });
  }
  if (p === "/api/subscription/reject" && req.method === "POST" && ADM.includes(A.r)) {
    const reqId = String(body.requestId || "").trim();
    if (reqId && !reqId.includes("/")) {
      await fupd(env, "subreq", reqId, { status: "rejected", by: A.c, rejectedAt: Date.now() }).catch(() => {});
    }
    if (body.lock === true && body.code) {
      const targetCode = lc(body.code);
      const targetU = await fget(env, "usr", targetCode, ["role"]).catch(() => null);
      if (targetU && (targetU.role === "student" || FULL.includes(A.r))) {
        await fupd(env, "usr", targetCode, { locked: true }).catch(() => {});
      }
    }
    bust("stu"); bust("usr:"); bust("acc:");
    return J({ ok: true });
  }
  if (p === "/api/subscription/generate-code" && req.method === "POST" && ADM.includes(A.r)) {
    const code = lc(body.code);
    const u = await fget(env, "usr", code);
    if (!u || u.role !== "student") return bad("الطالب غير موجود", 404);
    const monthlyCode = genCode(8).toUpperCase();
    await fset(env, "actcode", monthlyCode, { code: monthlyCode, targetUser: code, used: false, by: A.c, at: Date.now() });
    await fupd(env, "usr", code, { monthlyCode, monthlyCodeUsed: false, codeGeneratedAt: Date.now() });
    bust("stu"); bust("usr:"); bust("acc:");
    return J({ ok: true, monthlyCode });
  }
  if (p === "/api/subscription/redeem" && req.method === "POST") {
    if (!ipRate("redeem|" + A.c, 10, 60000)) return bad("محاولات كثيرة، انتظر قليلاً", 429);
    const inputCode = String(body.code || "").trim().toUpperCase();
    if (!inputCode) return bad("أدخل رمز التفعيل الذي أرسله لك المدير");
    const u = await fget(env, "usr", A.c);
    if (!u || u.role !== "student") return bad("الحساب غير موجود", 404);
    const ac = await fget(env, "actcode", inputCode);
    const redemptionId = inputCode + "_" + A.c;
    if (ac) {
      if (ac.used === true || (ac.targetUser && !sameCode(ac.targetUser, A.c))) return bad("رمز التفعيل غير صحيح أو مخصص لطالب آخر");
    } else {
      const expected = String(u.monthlyCode || "").trim().toUpperCase();
      if (!expected || u.monthlyCodeUsed === true || expected !== inputCode) {
        return bad("رمز التفعيل غير صحيح أو تم استخدامه مسبقاً");
      }
    }
    const nx = addMonth(Date.now());
    try {
      await fcommit(env, [(root) => ({
        update: { name: root + "red/" + eid(redemptionId), fields: encF({ code: inputCode, user: A.c, at: Date.now() }) },
        currentDocument: { exists: false },
      }), (root) => ({
        update: { name: root + "usr/" + eid(A.c), fields: encF({ locked: false, subEnd: nx, exp: nx, monthlyCode: inputCode, monthlyCodeUsed: true, lastActivatedAt: Date.now() }) },
        updateMask: { fieldPaths: ["locked", "subEnd", "exp", "monthlyCode", "monthlyCodeUsed", "lastActivatedAt"] },
      }), ...(ac ? [(root) => ({
        update: { name: root + "actcode/" + eid(inputCode), fields: encF({ used: true, usedBy: A.c, usedAt: Date.now() }) },
        updateMask: { fieldPaths: ["used", "usedBy", "usedAt"] },
      })] : [])]);
    } catch (e) {
      if (/409|ALREADY_EXISTS|FAILED_PRECONDITION/i.test(String(e?.message || e))) {
        return bad("تم استخدام رمز التفعيل مسبقاً", 409);
      }
      throw e;
    }
    bust("stu"); bust("usr:"); bust("acc:");
    return J({ ok: true, subEnd: nx });
  }

  if (p === "/api/account/delete" && req.method === "POST") {
    if (A.r !== "student") return bad("حذف الحساب الذاتي متاح للطلاب فقط", 403);
    const u = await fget(env, "usr", A.c);
    if (u && u.tgid) await fdel(env, "tgu", u.tgid).catch(() => {});
    await fdel(env, "usr", A.c);
    await fdel(env, "frnd", A.c).catch(() => {});
    await fdel(env, "prf", A.c).catch(() => {});
    await fdel(env, "ai_prof", A.c).catch(() => {});
    bust("stu"); bust("usr:"); bust("ug:"); bust("acc:"); TGU.clear();
    return clearSessionResponse();
  }
  if (p === "/api/push/register" && req.method === "POST") {
    if (A.r === "guest") return bad("غير مسموح للضيف", 403);
    const token = String(body.token || "").trim();
    if (token.length < 20 || token.length > 512 || /\s/.test(token)) return bad("رمز الإشعارات غير صالح");
    if (A.r === "owner" || A.r === "admin") {
      const d = await fget(env, "fcm_staff", A.c, ["tokens"]).catch(() => null);
      const cur = Array.isArray(d && d.tokens) ? d.tokens.filter((x) => typeof x === "string" && x !== token) : [];
      await fset(env, "fcm_staff", A.c, { tokens: [token, ...cur].slice(0, 5), at: Date.now() });
      return J({ ok: true });
    }
    const u = await fget(env, "usr", A.c, ["fcmTokens"]);
    if (!u) return bad("الحساب غير موجود", 404);
    const cur = Array.isArray(u.fcmTokens) ? u.fcmTokens.filter((x) => typeof x === "string" && x !== token) : [];
    await fupd(env, "usr", A.c, { fcmTokens: [token, ...cur].slice(0, 5) });
    return J({ ok: true });
  }
  if (p === "/api/push/unregister" && req.method === "POST") {
    if (A.r === "guest") return J({ ok: true });
    const token = String(body.token || "").trim();
    if (!token) return J({ ok: true });
    if (A.r === "owner" || A.r === "admin") {
      const d = await fget(env, "fcm_staff", A.c, ["tokens"]).catch(() => null);
      if (d && Array.isArray(d.tokens) && d.tokens.includes(token)) {
        await fset(env, "fcm_staff", A.c, { tokens: d.tokens.filter((x) => x !== token), at: Date.now() });
      }
      return J({ ok: true });
    }
    const u = await fget(env, "usr", A.c, ["fcmTokens"]).catch(() => null);
    if (u && Array.isArray(u.fcmTokens) && u.fcmTokens.includes(token)) {
      await fupd(env, "usr", A.c, { fcmTokens: u.fcmTokens.filter((x) => x !== token) }).catch(() => {});
    }
    return J({ ok: true });
  }
