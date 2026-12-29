// @ts-check
  if (p === "/api/boot") {
    const needUser = !["owner", "admin", "guest"].includes(A.r);
    const needMyGroups = A.r === "teacher" || A.r === "group_admin";
    const [u, gl, bot, staffGroups] = await Promise.all([
      bootUser,
      bootGroups ?? groups(env),
      botName(env),
      needMyGroups ? myGroupIds(env, A) : Promise.resolve([]),
    ]);
    let me = { code: A.c, name: A.n, role: A.r, grd: "", tg: false };
    if (needUser) { if (!u || isLocked(u) || u.role !== A.r || (A.r==="student" && (u.sessionGeneration||"") !== (A.generation||""))) return bad("الحساب غير متاح", 401); me = pub(u); }
    const mg = me.role === "student" ? sg(me) : needMyGroups ? staffGroups : [];
    me.gname = gl.filter((x) => mg.includes(x.id)).map((x) => x.name).join("، ");
    const now = Date.now();
    // Authentication must survive expiry so the student can reach renewal.
    // Protected routes still enforce hasActiveAccess in the session guard.
    const exp = now + SESSION_MS;
    return sessionResponse({ user: me, now, bot }, await mkToken(env, { c: A.c, r: A.r, n: A.n, e: exp, pv: A.pv, generation:A.generation })); // تجديد الجلسة عند كل فتح
  }
  if (p === "/api/exams") {
    if (isStaff && url.searchParams.get("fresh") === "1") bust("exams"); // الإدارة بعد إضافة/حذف: اقرأ من القاعدة مباشرة (كاش كل نسخة من الخادم منفصل)
    if (A.r === "student" && url.searchParams.get("mine") === "1") {
      const [visible, rows] = await Promise.all([
        examsFor(env, A, requestExamGroups), ownSubmissionRows(env, A.c)
      ]);
      const view = await studentSubmissions(env, A.c, visible, rows, url.searchParams.get("avg") === "1");
      const now = Date.now();
      return J({exams:visible.map(e=>studentExam(e,now)), ...view, now});
    }
    const L = await examsFor(env, A, requestExamGroups), t = Date.now();
    if (isStaff) return J({ exams: L, now: t });
    return J({ exams: L.map(e => studentExam(e,t)), now: t });
  }

  if (p === "/api/classes") {
    let L = await classes(env);
    if (!ADM.includes(A.r)) { const mine = new Set(await myGroupIds(env, A)), ids = new Set((await groups(env)).filter((g) => mine.has(g.id)).map((g) => g.classId).filter(Boolean)); L = L.filter((x) => ids.has(x.id)); }
    return J({ classes: L });
  }
  if (p === "/api/subjects") {
    let L = await subjects(env);
    if (!ADM.includes(A.r)) { const mine = new Set(await myGroupIds(env, A)), ids = new Set((await groups(env)).filter((g) => mine.has(g.id)).map((g) => g.subjectId).filter(Boolean)); L = L.filter((x) => ids.has(x.id)); }
    return J({ subjects: L });
  }
  if (p === "/api/class" && ADM.includes(A.r)) {
    const oldId = body.id ? lc(body.id) : "";
    if (oldId && (!/^[a-z0-9_-]{1,40}$/.test(oldId) || oldId.includes("__"))) return bad("معرّف غير صالح");
    const id = oldId || "cl_" + genCode(10), name = String(body.name || "").trim().slice(0, 100);
    if (!name) return bad("اسم الصف مطلوب");
    const obj = { id, name, code: String(body.code || "").trim().slice(0, 30), active: body.active !== false, order: Number(body.order) || 0 };
    if (oldId && !(await fget(env, "cl", id))) return bad("الصف غير موجود", 404);
    if (oldId) await fupd(env, "cl", id, obj); else if (!(await fcreate(env, "cl", id, obj))) return bad("المعرف مستخدم", 409);
    bust("classes"); return J({ class: obj });
  }
  if (p === "/api/class/del" && FULL.includes(A.r)) {
    const id = lc(body.id); if (!id) return bad("المعرف مطلوب");
    if ((await groups(env)).some((g) => g.classId === id)) return bad("لا يمكن حذف صف مرتبط بمجموعات", 409);
    await fdel(env, "cl", id); bust("classes"); return J({ ok: true });
  }
  if (p === "/api/subject" && ADM.includes(A.r)) {
    const oldId = body.id ? lc(body.id) : "";
    if (oldId && (!/^[a-z0-9_-]{1,40}$/.test(oldId) || oldId.includes("__"))) return bad("معرّف غير صالح");
    const id = oldId || "sb_" + genCode(10), name = String(body.name || "").trim().slice(0, 100);
    if (!name) return bad("اسم المادة مطلوب");
    const obj = { id, name, code: String(body.code || "").trim().slice(0, 30), active: body.active !== false, order: Number(body.order) || 0 };
    if (oldId && !(await fget(env, "sb", id))) return bad("المادة غير موجودة", 404);
    if (oldId) await fupd(env, "sb", id, obj); else if (!(await fcreate(env, "sb", id, obj))) return bad("المعرف مستخدم", 409);
    bust("subjects"); return J({ subject: obj });
  }
  if (p === "/api/subject/del" && FULL.includes(A.r)) {
    const id = lc(body.id); if (!id) return bad("المعرف مطلوب");
    if ((await groups(env)).some((g) => g.subjectId === id)) return bad("لا يمكن حذف مادة مرتبطة بمجموعات", 409);
    await fdel(env, "sb", id); bust("subjects"); return J({ ok: true });
  }

  if (p === "/api/exam" && MGR.includes(A.r)) {
    if (body.qs != null && (!Array.isArray(body.qs) || body.qs.length>60 ||
        body.qs.some(q=>!q || typeof q!=="object" || !Number.isFinite(Number(q.max)) || Number(q.max)<0))) return bad("درجات غير صالحة");
    const id = body.id ? String(body.id) : "e" + Date.now().toString(36) + genCode(6);
    if (!/^[A-Za-z0-9_-]{1,40}$/.test(id) || id.includes("__")) return bad("معرّف غير صالح");
    const old = body.id ? await fget(env, "exm", id) : null;
    if (old && !(await canEditEx(env, A, old))) return bad("لا تملك صلاحية على هذا الامتحان", 403);
    if (body.gids !== undefined && !Array.isArray(body.gids)) return bad("مجموعات غير صالحة");
    const gall = (await groups(env)).map((g) => g.id);
    let gids = body.gids === undefined && old ? exG(old) : cleanG(body.gids).filter((g) => gall.includes(g));
    if (A.r === "teacher" || A.r === "group_admin") {
      const mine = await myGroupIds(env, A);
      if (!gids.length || !gids.every((g) => mine.includes(g))) return bad("اختر مجموعة واحدة أو أكثر من مجموعاتك", 403);
    } else if (body.gids !== undefined && Array.isArray(body.gids) && body.gids.length && !gids.length) return bad("المجموعات المختارة غير موجودة");
    const e = cleanExam({ ...body, gids, by: old ? old.by : A.c, ended: old ? old.ended : false, pub: old ? old.pub : false, qimgs: old ? old.qimgs : [], aimgs: old ? old.aimgs : [] }, id);
    await fset(env, "exm", id, e); bust("exams");
    if (!old) {
      const topics = gids.length ? gids.map((g) => "group_" + g) : ["students"];
      await Promise.all(topics.map((tp) => sendPushToTopic(env, tp, "📝 امتحان جديد", "تمت إضافة امتحان جديد، افتح التطبيق لمراجعة التفاصيل.", { type: "exam" }))).catch(() => {});
    }
    return J({ exam: e });
  }
  if (p === "/api/exam/end" && [...MGR, "assistant"].includes(A.r)) {
    const ex0 = await examGet(env, A, String(body.id || ""));
    if (!ex0) return bad("الامتحان غير موجود", 404);
    if (A.r === "assistant") {
      const xg = exG(ex0), mg = await monitorGroups(env, A, ex0);
      if (!xg.length || !xg.every((g) => mg.has(g))) return bad("هذا امتحان موحّد من الإدارة", 403);
    } else if (!(await canEditEx(env, A, ex0))) return bad("هذا امتحان موحّد من الإدارة", 403);
    await fupd(env, "exm", String(body.id), { ended: true }); bust("exams");
    return J({ ok: true });
  }
  if (p === "/api/exam/pub" && [...MGR, "assistant"].includes(A.r)) {
    const ex0 = await examGet(env, A, String(body.id || ""));
    if (!ex0) return bad("الامتحان غير موجود", 404);
    if (A.r === "assistant") {
      const xg = exG(ex0), mg = await monitorGroups(env, A, ex0);
      if (!xg.length || !xg.every((g) => mg.has(g))) return bad("هذا امتحان موحّد من الإدارة", 403);
    } else if (!(await canEditEx(env, A, ex0))) return bad("هذا امتحان موحّد من الإدارة", 403);
    await fupd(env, "exm", String(body.id), { pub: !!body.v }); bust("exams");
    return J({ ok: true });
  }
  if (p === "/api/imgup" && MGR.includes(A.r)) {
    const ex = await examGet(env, A, String(body.exam)); const k = body.kind === "a" ? "aimgs" : "qimgs";
    if (!ex) return bad("الامتحان غير موجود", 404);
    if (!(await canEditEx(env, A, ex))) return bad("لا تملك صلاحية على هذا الامتحان", 403);
    const d = String(body.d || ""); if (d.length < 100 || d.length > 900000 || !d.startsWith("/9j/") || !/^[A-Za-z0-9+/=]+$/.test(d)) return bad("الصورة غير صالحة أو كبيرة");
    if ((ex[k] || []).length >= 15) return bad("الحد الأقصى 15 صورة");
    const id = "i" + Date.now().toString(36) + genCode(3);
    await fset(env, "img", id, { exam: ex.id, kind: body.kind === "a" ? "a" : "q", d });
    await fupd(env, "exm", ex.id, { [k]: [...(ex[k] || []), id] }); bust("exams");
    return J({ id });
  }
  if (p === "/api/imgdel" && MGR.includes(A.r)) {
    const ex = await examGet(env, A, String(body.exam)); if (!ex) return bad("غير موجود", 404);
    if (!(await canEditEx(env, A, ex))) return bad("لا تملك صلاحية على هذا الامتحان", 403);
    const id = String(body.id);
    if (![...(ex.qimgs || []), ...(ex.aimgs || [])].includes(id)) return bad("غير موجود",404);
    await fupd(env, "exm", ex.id, { qimgs: (ex.qimgs || []).filter((x) => x !== id), aimgs: (ex.aimgs || []).filter((x) => x !== id) });
    PIC.delete(id); await fdel(env, "img", id); bust("exams"); return J({ ok: true });
  }
  if (p === "/api/pic") {
    const pidv = String(url.searchParams.get("id") || "x");
    let im = PIC.get(pidv);
    if (!im || Date.now() - im.at > 600000) {
      const d = await fget(env, "img", pidv);
      if (!d) { PIC.delete(pidv); return new Response("not found", { status: 404 }); }
      im = { exam: d.exam, kind: d.kind, bytes: b64bytes(d.d), at: Date.now() };
      PIC.set(pidv, im); if (PIC.size > 24) PIC.delete(PIC.keys().next().value);
    }
    if (!ADM.includes(A.r)) {
      const ex = await examGet(env, A, im.exam); const t = Date.now();
      if (!ex) return new Response("forbidden", { status: 403 });
      if (!isStaff && !(im.kind === "q" ? t >= ex.start && (ex.qimgs || []).includes(pidv) : im.kind === "a" && examFinished(ex,t) && (ex.aimgs || []).includes(pidv))) return new Response("forbidden", { status: 403 });
    }
    return new Response(im.bytes, { headers: { "content-type": "image/jpeg", "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer" } });
  }
