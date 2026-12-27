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
      list = list.filter((u) => u.id === A.c || u.own === A.c || assigned.has(u.id));
    }
    if (role === "teacher" && A.r === "teacher") list = list.filter((u) => u.id === A.c);
    if (A.r==="grader" || A.r==="assistant") {
      return J({users:list.map(u=>({code:u.id,name:u.name,role:u.role,grd:u.grd||""}))});
    }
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
    if (/^(g|gx|guest)_/.test(code)) return bad("بادئة الكود محجوزة");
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
      bust("stu"); bust("usr:"); bust("ug:"); bust("acc:");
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
    bust("stu"); bust("usr:"); bust("ug:"); bust("acc:");
    return J({ ok: true });
  }
  if (p === "/api/user/del" && FULL.includes(A.r)) {
    const code = lc(body.code); if (!code) return bad("المعرف مطلوب");
    const u = await fget(env, "usr", code);
    if (u && u.tgid) await fdel(env, "tgu", u.tgid);
    await fdel(env, "usr", code); bust("stu"); bust("usr:"); bust("ug:"); bust("acc:");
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
    if (fullName.length < 2) return bad("يرجى إدخال الاسم أو اللقب");
    const contacts = {};
    for (const key of ["sph","pph"]) {
      if (body[key] === undefined) continue;
      const number = String(body[key]).replace(/[٠-٩۰-۹]/g, d => String(d.charCodeAt(0) & 15)).replace(/[\s()-]/g,"");
      if (number && !/^\+?[0-9]{7,15}$/.test(number)) return bad(key === "sph" ? "رقم الطالب غير صالح" : "رقم ولي الأمر غير صالح");
      contacts[key] = number;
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
    await fupd(env, "usr", A.c, { name: fullName, prov, avatar, ...contacts, profileCompleted: true });
    bust("stu"); bust("usr:"); bust("acc:");
    const updated = { ...u, name: fullName, prov, avatar, ...contacts, profileCompleted: true };
    return J({ ok: true, user: pub(updated) });
  }
  if (p === "/api/subscription/resolve" && req.method === "POST") {
    if (!ADM.includes(A.r)) return bad("غير مخول",403);
    const ref = String(body.ref || "");
    if (!/^[a-f0-9]{32}$/.test(ref)) return bad("رابط غير صالح");
    const [student] = await fq(env,"usr",[["renewalRef",ref]],1);
    if (!student || student.role !== "student") return bad("الحساب غير موجود",404);
    return J({user:pub(student)});
  }
  if (p === "/api/subscription/status") {
    const u = await fget(env, "usr", A.c);
    if (!u) return bad("الحساب غير موجود", 404);
    const reqs = await fq(env, "subreq", [["code", A.c]], 20).catch(() => []);
    reqs.sort((a, b) => (b.at || 0) - (a.at || 0));
    if (A.r === "student" && !u.renewalRef) {
      u.renewalRef = crypto.randomUUID().replace(/-/g, "");
      await fupd(env,"usr",A.c,{renewalRef:u.renewalRef});
    }
    return J({ user: pub(u), renewalRef:u.renewalRef, requests: reqs.slice(0, 5) });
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
    const rLims = [{ k: "redeem|" + A.c, max: 5 }, { k: "redeem_ip|" + (req.headers.get("CF-Connecting-IP") || "x"), max: 10 }];
    if (!ipRate("redeem|" + A.c, 10, 60000) || await rlBlocked(env, rLims)) return bad("محاولات كثيرة، انتظر 10 دقائق", 429);
    const inputCode = String(body.code || "").trim().toUpperCase();
    if (!/^[A-Z0-9_-]{1,64}$/.test(inputCode)) return bad("أدخل رمز التفعيل الذي أرسله لك المدير");
    const account = await versionedDoc(env, "usr", A.c);
    const u = account.value;
    if (!u || u.role !== "student" || u.locked) return bad("الحساب غير موجود", 404);
    const activation = await versionedDoc(env, "actcode", inputCode);
    const ac = activation.value;
    const redemptionId = inputCode + "_" + A.c;
    if (ac) {
      if (ac.used === true || (ac.targetUser && !sameCode(ac.targetUser, A.c))) { await rlFail(env, rLims); return bad("رمز التفعيل غير صحيح أو مخصص لطالب آخر"); }
    } else {
      const expected = String(u.monthlyCode || "").trim().toUpperCase();
      if (!expected || u.monthlyCodeUsed === true || expected !== inputCode) {
        { await rlFail(env, rLims); return bad("رمز التفعيل غير صحيح أو تم استخدامه مسبقاً"); }
      }
    }
    const nx = addMonth(Math.max(Date.now(), Number(u.subEnd || 0)));
    try {
      await fcommit(env, [(root) => ({
        update: { name: root + "red/" + eid(redemptionId), fields: encF({ code: inputCode, user: A.c, at: Date.now() }) },
        currentDocument: { exists: false },
      }), (root) => ({
        update: { name: root + "usr/" + eid(A.c), fields: encF({ locked: false, subEnd: nx, exp: nx, monthlyCode: inputCode, monthlyCodeUsed: true, lastActivatedAt: Date.now() }) },
        currentDocument: account.condition,
        updateMask: { fieldPaths: ["locked", "subEnd", "exp", "monthlyCode", "monthlyCodeUsed", "lastActivatedAt"] },
      }), ...(ac ? [(root) => ({
        update: { name: root + "actcode/" + eid(inputCode), fields: encF({ used: true, usedBy: A.c, usedAt: Date.now() }) },
        currentDocument: activation.condition,
        updateMask: { fieldPaths: ["used", "usedBy", "usedAt"] },
      })] : [])]);
    } catch (e) {
      if (/409|ALREADY_EXISTS|FAILED_PRECONDITION/i.test(String(e?.message || e))) {
        return bad("تم استخدام رمز التفعيل مسبقاً", 409);
      }
      throw e;
    }
    bust("stu"); bust("usr:"); bust("acc:");
    await rlClear(env, rLims).catch(() => {});
    return J({ ok: true, subEnd: nx });
  }

  if (p === "/api/account/delete" && req.method === "POST") {
    if (A.r !== "student") return bad("حذف الحساب الذاتي متاح للطلاب فقط", 403);
    const u = await fget(env, "usr", A.c);
    if (u && u.gsub) {
      const gh = await googleSubHash(u.gsub);
      await fset(env, "trial_guard", gh, {
        trialEnd: Number(u.trialEnd || 0),
        subEnd: Number(u.subEnd || 0),
        locked: Boolean(u.locked),
        deletedAt: Date.now(),
      });
    }

    const wDel = (col, id) => (root) => ({ delete: root + col + "/" + eid(id) });
    const wMaskUpd = (col, id, upd) => (root) => ({
      update: { name: root + col + "/" + eid(id), fields: encF(upd) },
      updateMask: { fieldPaths: Object.keys(upd) },
    });

    const [
      subs, sentMsgs, dmMsgs, objs, qzRes, subReqs,
      fReqFrom, fReqTo, actCodes, mems, chlFrom, chlTo, myFrnd,
    ] = await Promise.all([
      fq(env, "sub", [["code", A.c]], 20000),
      fq(env, "msg", [["c", A.c]], 20000),
      fq(env, "msg", [["room", "d_" + A.c]], 20000),
      fq(env, "obj", [["code", A.c]], 20000),
      fq(env, "qzs", [["code", A.c]], 20000),
      fq(env, "subreq", [["code", A.c]], 20000),
      fq(env, "frndreq", [["fromCode", A.c]], 20000),
      fq(env, "frndreq", [["toCode", A.c]], 20000),
      fq(env, "actcode", [["targetUser", A.c]], 20000),
      fq(env, "mem", [["student", A.c]], 20000),
      fq(env, "chl", [["fromCode", A.c]], 20000),
      fq(env, "chl", [["toCode", A.c]], 20000),
      fget(env, "frnd", A.c),
    ]);

    const r2Keys = [];
    const writes = [];

    for (const sb of subs) {
      for (const rawP of (Array.isArray(sb.pages) ? sb.pages : [])) {
        const ref = String(rawP || "").split("|")[0];
        if (!ref) continue;
        if (ref.startsWith("p/")) r2Keys.push(ref);
        else if (ref.startsWith("f/")) writes.push(wDel("pgi", ref.slice(2)));
        else writes.push(wDel("pgi", ref));
      }
      writes.push(wDel("sub", sb.id));
      if (sb.exam) { bust("subs:" + sb.exam); bust("rank:" + sb.exam); }
      bust("sub:" + sb.id);
    }

    const seenMsgIds = new Set();
    for (const m of [...sentMsgs, ...dmMsgs]) {
      if (!m || !m.id || seenMsgIds.has(m.id)) continue;
      seenMsgIds.add(m.id);
      if (m.img) writes.push(wDel("cimg", String(m.img)));
      writes.push(wDel("msg", m.id));
      if (m.room) bust("chat:" + m.room);
    }

    for (const o of objs) {
      writes.push(wDel("obj", o.id));
      if (o.exam) bust("objs:" + o.exam);
    }

    for (const q of qzRes) writes.push(wDel("qzs", q.id));
    bust("qzm:" + A.c); bust("quiz:");

    for (const sr of subReqs) writes.push(wDel("subreq", sr.id));

    const seenFrIds = new Set();
    for (const fr of [...fReqFrom, ...fReqTo]) {
      if (!fr || !fr.id || seenFrIds.has(fr.id)) continue;
      seenFrIds.add(fr.id);
      writes.push(wDel("frndreq", fr.id));
    }

    for (const ac of actCodes) writes.push(wDel("actcode", ac.id));
    for (const m of mems) writes.push(wDel("mem", m.id));

    if (u && Array.isArray(u.fcmTokens)) {
      for (const tok of u.fcmTokens) {
        if (typeof tok === "string" && tok) {
          const th = await fcmTokenHash(tok);
          const device = await versionedDoc(env,"fcm_dev",th);
          if (device.value?.code === A.c) {
            writes.push(root=>({delete:root+"fcm_dev/"+th,currentDocument:device.condition}));
          }
        }
      }
    }

    const seenChl = new Set();
    for (const ch of [...chlFrom, ...chlTo]) {
      if (!ch || !ch.id || seenChl.has(ch.id)) continue;
      seenChl.add(ch.id);
      const upd = {};
      if (sameCode(ch.fromCode, A.c)) upd.fromName = "حساب محذوف";
      if (sameCode(ch.toCode, A.c)) upd.toName = "حساب محذوف";
      if (Object.keys(upd).length) writes.push(wMaskUpd("chl", ch.id, upd));
    }

    // Never silently truncate account deletion at the old 20,000 room limit.
    await removeRoomIdentity(env,A.c);

    if (myFrnd && Array.isArray(myFrnd.list)) {
      const friendCodes = myFrnd.list
        .map((x) => lc(x && typeof x === "object" ? x.code : x))
        .filter((fc) => fc && !sameCode(fc, A.c));
      const friendDocs = await fbatchGet(env, "frnd", friendCodes);
      for (const doc of friendDocs) {
        if (!doc || !doc.id || !Array.isArray(doc.list)) continue;
        const filtered = doc.list.filter((x) => !sameCode(x && typeof x === "object" ? x.code : x, A.c));
        if (filtered.length !== doc.list.length) {
          writes.push(wMaskUpd("frnd", doc.id, { list: filtered }));
        }
      }
    }

    if (u && u.tgid) writes.push(wDel("tgu", u.tgid));
    writes.push(wDel("frnd", A.c));
    writes.push(wDel("prf", A.c));
    writes.push(wDel("ai_prof", A.c));
    writes.push(wDel("recent", A.c), wDel("blitz_lb_"+seasonKeys().month, A.c), wDel("ai_quota", A.c), wDel("quota_recite", A.c), wDel("quota_schedule", A.c), wDel("presence", A.c), wDel(seasonCol(seasonKeys().month), A.c));

    if (env.R2 && r2Keys.length) {
      for (let i=0;i<r2Keys.length;i+=16) {
        await Promise.all(r2Keys.slice(i,i+16).map(k=>env.R2.delete(k)));
      }
    }
    for (let i = 0; i < writes.length; i += 400) {
      await fcommit(env, writes.slice(i, i + 400));
    }
    await fdel(env, "usr", A.c);
    bust("stu"); bust("usr:"); bust("ug:"); bust("acc:");
    return clearSessionResponse();
  }
  if (p === "/api/push/register" || p === "/api/push/unregister") {
    const add = p === "/api/push/register";
    if (A.r === "guest") return bad("غير مسموح للضيف",403);
    const token = String(body.token || "").trim();
    if (!add && !token) return J({ok:true});
    if (token.length<20 || token.length>512 || /\s/.test(token)) return bad("رمز الإشعارات غير صالح");
    const th = await fcmTokenHash(token);
    for (let attempt=0;attempt<6;attempt++) {
      const device = await versionedDoc(env,"fcm_dev",th);
      const prev = device.value;
      const writes = [];
      const updateOwner = async (code,role,attach) => {
        const staff = FULL.includes(role);
        const col = staff ? "fcm_staff" : "usr";
        const field = staff ? "tokens" : "fcmTokens";
        const doc = await versionedDoc(env,col,code);
        if (!staff && (!doc.value || (attach && (doc.value.locked || doc.value.role!==role)))) return !attach;
        const old = doc.value?.[field];
        const others = Array.isArray(old) ? old.filter(x=>typeof x==="string" && x!==token) : [];
        if (!attach && !old?.includes(token)) return true;
        const values = attach ? [token,...others].slice(0,5) : others;
        const patch = staff ? {tokens:values,role} : {fcmTokens:values};
        writes.push(root=>({...wSet(col,code,patch)(root),updateMask:{fieldPaths:Object.keys(patch)},currentDocument:doc.condition}));
        return true;
      };
      if (add && prev?.code && prev.code!==A.c) await updateOwner(prev.code,prev.role,false);
      if (!await updateOwner(A.c,A.r,add)) return bad("الحساب غير متاح",403);
      if (add) writes.push(root=>({...wSet("fcm_dev",th,{code:A.c,role:A.r,at:Date.now()})(root),currentDocument:device.condition}));
      else if(prev?.code===A.c) writes.push(root=>({delete:root+"fcm_dev/"+th,currentDocument:device.condition}));
      try {
        if(writes.length) await fcommit(env,writes);
        return J({ok:true});
      } catch (e) {
        if (!/409|412|ALREADY_EXISTS|FAILED_PRECONDITION/.test(String(e))) throw e;
      }
    }
    return bad("أعد تسجيل الإشعارات",503);
  }
