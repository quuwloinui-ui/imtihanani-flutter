// @ts-check
  if (p === "/api/groups" && isStaff) {
    const ids = new Set(await myGroupIds(env, A));
    return J({ groups: (await groups(env)).filter((x) => ids.has(x.id)).map((x) => ({ id: x.id, name: x.name, classId: x.classId || "", subjectId: x.subjectId || "", grader: x.graders[0] || "", asst: x.assts[0] || "", teachers: x.teachers, graders: x.graders, assts: x.assts })) });
  }
  if (p === "/api/assignments" && isStaff) {
    const gid = lc(url.searchParams.get("group"));
    if (!gid || !(await myGroupIds(env, A)).includes(gid)) return bad("المجموعة غير مسموحة", 403);
    const g = (await groups(env)).find((x) => x.id === gid); if (!g) return bad("المجموعة غير موجودة", 404);
    const L = await fq(env, "asgn", [["group", gid]], 200, false).catch(() => []);
    /** @type {Map<string, any>} */
    const by = new Map(L.map((x) => /** @type {[string, any]} */ ([x.user, x])));
    for (const c of g.graders) if (!by.has(c)) by.set(c, { id: gid + "__" + c, group: gid, user: c, role: "grader", canGrade: true, canMonitor: true, legacy: true });
    for (const c of g.assts) if (!by.has(c)) by.set(c, { id: gid + "__" + c, group: gid, user: c, role: "assistant", canGrade: false, canMonitor: true, legacy: true });
    return J({ assignments: [...by.values()] });
  }
  if (p === "/api/assignment" && MGR.includes(A.r)) {
    const gid = lc(body.group), user = lc(body.user), role = body.role === "assistant" ? "assistant" : "grader";
    const mine = await myGroupIds(env, A); if (!gid || !mine.includes(gid)) return bad("المجموعة غير مسموحة", 403);
    const g = (await groups(env)).find((x) => x.id === gid), u = await fget(env, "usr", user);
    if (!g || !u || u.role !== role) return bad("المستخدم أو الدور غير صحيح", 400);
    if (A.r === "teacher" && u.own && u.own !== A.c) return bad("المستخدم غير مسموح", 403);
    const active = body.active !== false, canGrade = role === "grader" && body.canGrade !== false, canMonitor = body.canMonitor !== false;
    const next = Object.assign({}, g, { graders: g.graders.slice(), assts: g.assts.slice() });
    next[role === "grader" ? "graders" : "assts"] = active ? uniq([...next[role === "grader" ? "graders" : "assts"].filter((x) => x !== user), user]) : next[role === "grader" ? "graders" : "assts"].filter((x) => x !== user);
    await fset(env, "gp", gid, gSave(next));
    if (active) await fset(env, "asgn", gid + "__" + user, { id: gid + "__" + user, group: gid, user, role, canGrade, canMonitor, by: A.c, at: Date.now() });
    else await fdel(env, "asgn", gid + "__" + user);
    bust("gps"); return J({ ok: true, active, canGrade, canMonitor });
  }
  if (p === "/api/group" && MGR.includes(A.r)) {
    if (A.r === "group_admin" && !body.id) return bad("مسؤول المجموعة لا ينشئ مجموعات جديدة", 403);
    const name = String(body.name || "").trim().slice(0, 60); if (!name) return bad("اسم المجموعة مطلوب");
    const gl = await groups(env), mine = await myGroupIds(env, A);
    const id = body.id ? lc(body.id) : "g" + Date.now().toString(36);
    if (body.id && (!/^[a-z0-9_-]{1,40}$/.test(id) || id.includes("__"))) return bad("معرّف غير صالح");
    const old = gl.find((x) => x.id === id) || null;
    if ((A.r === "teacher" || A.r === "group_admin") && !(old && mine.includes(id))) return bad("يمكنك تعديل مجموعاتك فقط", 403);
    let classId = old ? old.classId || "" : "", subjectId = old ? old.subjectId || "" : "";
    if (body.classId !== undefined || body.subjectId !== undefined) {
      if (!ADM.includes(A.r)) return bad("ربط الصف والمادة من صلاحية الإدارة فقط", 403);
      classId = lc(body.classId); subjectId = lc(body.subjectId);
      if (!(await metaExists(env, "cl", classId))) return bad("الصف غير موجود", 400);
      if (!(await metaExists(env, "sb", subjectId))) return bad("المادة غير موجودة", 400);
    }
    // المدرس يرى المصححين العامين + المصححين الذين أنشأهم هو فقط
    const okSet = async (role) => new Set((await usersOf(env, A, role)).filter((u) => A.r !== "teacher" || !u.own || u.own === A.c).map((u) => u.id));
    const g = old ? Object.assign({}, old) : { id, name, teachers: [], graders: [], assts: [] };
    g.name = name;
    g.classId = classId; g.subjectId = subjectId;
    if (body.graders !== undefined) { const ok = await okSet("grader"); const keepHidden = A.r === "teacher" ? g.graders.filter((c) => !ok.has(c)) : []; g.graders = uniq([...keepHidden, ...cleanG(body.graders).filter((c) => ok.has(c))]); }
    else if (body.grader !== undefined) { const c = lc(body.grader); const ok = await okSet("grader"); if (c && !ok.has(c)) return bad("المصحح غير موجود أو غير مسموح", 403); g.graders = uniq([c, ...g.graders.slice(1)]); }
    if (body.assts !== undefined) { const ok = await okSet("assistant"); const keepHidden = A.r === "teacher" ? g.assts.filter((c) => !ok.has(c)) : []; g.assts = uniq([...keepHidden, ...cleanG(body.assts).filter((c) => ok.has(c))]); }
    else if (body.asst !== undefined) { const c = lc(body.asst); const ok = await okSet("assistant"); if (c && !ok.has(c)) return bad("المساعد غير موجود أو غير مسموح", 403); g.assts = uniq([c, ...g.assts.slice(1)]); }
    if (ADM.includes(A.r) && body.admins !== undefined) {
      const ok = new Set((await usersOf(env, A, "group_admin")).map((u) => u.id));
      g.admins = cleanG(body.admins).filter((c) => ok.has(c));
    }
    if (ADM.includes(A.r) && body.teachers !== undefined) { const ok = new Set((await usersOf(env, A, "teacher")).map((u) => u.id)); g.teachers = cleanG(body.teachers).filter((c) => ok.has(c)); }
    await fset(env, "gp", id, gSave(g)); bust("gps"); bust("stu");
    return J({ id });
  }
  if (p === "/api/group/del" && FULL.includes(A.r)) {
    const id = lc(body.id);
    if (!id) return bad("المعرف مطلوب");
    const st = (await fq(env, "usr", [["role", "student"]], 20000, false, ["gid", "gids"])).filter((u) => sg(u).includes(id));
    const ws = st.map((u) => { const nx = sg(u).filter((x) => x !== id); return (root) => ({ update: { name: root + "usr/" + eid(u.id), fields: encF({ gids: nx, gid: nx[0] || "" }) }, updateMask: { fieldPaths: ["gids", "gid"] } }); });
    for (let i = 0; i < ws.length; i += 400) await fcommit(env, ws.slice(i, i + 400));
    const ml = await fq(env, "mem", [["group", id]], 20000, false, ["group"]);
    for (let i = 0; i < ml.length; i += 400) await fcommit(env, ml.slice(i, i + 400).map((x) => (root) => ({ delete: root + "mem/" + eid(x.id) })));
    await fdel(env, "gp", id); bust("gps"); bust("stu"); bust("ug:"); return J({ ok: true });
  }
