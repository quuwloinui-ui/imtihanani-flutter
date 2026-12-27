// @ts-check
  if (p === "/api/prefs") {
    if (req.method === "POST") { const o = prefsClean(body); if (Object.keys(o).length) await fupd(env, "prf", A.c, o); return J({ ok: true }); }
    return J({ prefs: await prefsGet(env, A.c) });
  }
  if (p === "/api/stats" && isStaff) {
    const e = String(url.searchParams.get("exam") || "").trim();
    const ex = await examGet(env, A, e);
    if (!ex) return bad("غير موجود", 404);
    if (A.r === "assistant" && !(await canMonitorExam(env, A, ex))) return bad("لا تملك صلاحية متابعة هذا الامتحان", 403);
    const st = await examStats(env, A, e);
    return st ? J(st) : bad("غير موجود", 404);
  }
  if (p === "/api/obj" && req.method === "POST" && A.r === "student") {
    const e = String(body.exam || "").trim(), text = String(body.text || "").trim().slice(0, 500);
    if (!e) return bad("معرّف الامتحان مطلوب");
    const exObj = await examGet(env, A, e);
    if (!exObj) return bad("الامتحان غير موجود", 404);
    const q = Number.isInteger(body.q) && body.q >= 0 && body.q < exObj.qs.length ? body.q : -1;
    if (!text) return bad("اكتب سبب الطلب");
    const s = await fget(env, "sub", sid(e, A.c));
    if (!s || !s.graded) return bad("لا يمكن الطلب قبل تصحيح الورقة");
    if (s.exam!==e || s.code!==A.c) return bad("غير مسموح",403);
    const state = await versionedDoc(env,"obj",sid(e,A.c));
    const old = state.value;
    if (old && old.status === "open") return bad("لديك طلب قيد المراجعة");
    if (old && (old.n || 1) >= 3) return bad("استهلكت الحد الأقصى لطلبات المراجعة");
    const o = { exam: e, code: A.c, name: s.name || A.n, q, text, at: Date.now(), status: "open", reply: "", n: (old ? old.n || 1 : 0) + 1 };
    if (!await state.save(o)) return bad("تغيّرت حالة الطلب",409); bust("objs:" + e);
    await sendPushToStaff(env, "📝 اعتراض جديد", "افتح التطبيق لمراجعة الطلب", { type: "objection", examId: e, student: A.c }).catch(() => {});
    return J({ ok: true, obj: objView(o) });
  }
  if (p === "/api/obj/reply" && req.method === "POST" && (A.r === "grader" || MGR.includes(A.r))) {
    const e = String(body.exam || "").trim(), c = lc(body.code), reply = String(body.reply || "").trim().slice(0, 500);
    if (!e || !c) return bad("بيانات غير مكتملة");
    if (!reply) return bad("اكتب الرد");
    if (A.r === "grader" ? !(await canGradeSubmission(env, A, e, c)) : !(await canSeeSubmission(env, A, e, c))) return bad("غير مسموح", 403);
    const state = await versionedDoc(env,"obj",sid(e,c));
    const o = state.value;
    if (o && (o.exam!==e || o.code!==c)) return bad("غير مسموح",403);
    if (!o) return bad("لا يوجد طلب", 404);
    if (o.status === "done") return bad("تم الرد على هذا الطلب مسبقاً", 409);
    if (!await state.save({...o,status:"done",reply,repliedBy:A.n,repAt:Date.now()})) return bad("تغيّرت حالة الطلب",409); bust("objs:" + e);
    const u = await fget(env, "usr", c);
    const sent = await sendPushToStudent(env, c, "📩 رد على طلب مراجعة درجتك", "افتح التطبيق لقراءة الرد", { type: "objection_reply", examId: e }, u).catch(() => false);
    return J({ ok: true, sent: !!sent });
  }
  if (p === "/api/rank") {
    const e = String(url.searchParams.get("exam")); const ex = await examGet(env, A, e);
    if (!ex) return bad("غير موجود", 404);
    if (!(await canMonitorExam(env, A, ex))) return bad("لا تملك صلاحية متابعة هذا الامتحان", 403);
    if (!isStaff && !ex.pub) return bad("لم يُعلن الترتيب بعد", 403);
    const allowed = new Set(A.r === "student" ? (await allStudents(env)).filter((u) => exFor(ex, sg(u))).map((u) => u.id) : (await studentsForExam(env, A, ex)).map((u) => u.id));
    const L = (await rankList(env, e)).filter((s) => allowed.has(s.code));
    let rk = 0, pv = null;
    return J({ max: ex.qs.reduce((a, q) => a + q.max, 0), pub: !!ex.pub, rows: L.map((s, i) => { if (s.total !== pv) { rk = i + 1; pv = s.total; } return { rank: rk, name: s.name, total: s.total, me: s.code === A.c }; }) });
  }
  if (p === "/api/monthly" && FULL.includes(A.r)) { // الترتيب الشهري: أعلى 400 طالب حسب مجموع درجات امتحانات الشهر (بتوقيت بغداد)
    const mm = String(url.searchParams.get("m") || "").match(/^(\d{4})-(\d{2})$/);
    if (!mm || +mm[2] < 1 || +mm[2] > 12 || +mm[1] < 2020 || +mm[1] > 2100) return bad("شهر غير صالح");
    const y = +mm[1], mo = +mm[2], from = Date.UTC(y, mo - 1, 1) - 3 * 3600000, to = Date.UTC(y, mo, 1) - 3 * 3600000;
    const res = await memo("mon:" + y + "-" + mm[2], 60000, async () => {
      const exs = (await exams(env)).filter((e) => e.start >= from && e.start < to);
      const [stu, ranks] = await Promise.all([allStudents(env), Promise.all(exs.map((e) => rankList(env, e.id)))]);
      const maps = ranks.map((R) => new Map(R.map((s) => [s.code, s.total])));
      const mx = exs.map((e) => e.qs.reduce((a, q) => a + q.max, 0));
      const rows = [];
      for (const u of stu) {
        const sc = []; let tot = 0, den = 0, any = false;
        exs.forEach((e, i) => {
          if (!exFor(e, sg(u))) { sc.push(null); return; }
          den += mx[i]; const v = maps[i].get(u.id);
          if (v === undefined) { sc.push(null); return; }
          sc.push(v); tot += v; any = true;
        });
        if (any) rows.push({ code: u.id, name: u.name, sc, total: r1(tot), max: den, pct: den ? r1((tot / den) * 100) : 0 });
      }
      rows.sort((a, b) => b.pct - a.pct || b.total - a.total || String(a.name).localeCompare(String(b.name), "ar"));
      const top = /** @type {any[]} */ (rows.slice(0, 400)); let rk = 0;
      let lp = null, lt = null;
      top.forEach((r, i) => { if (r.pct !== lp || r.total !== lt) { rk = i + 1; lp = r.pct; lt = r.total; } r.rank = rk; });
      return { month: y + "-" + mm[2], exams: exs.map((e, i) => ({ id: e.id, title: e.title, max: mx[i], start: e.start })), rows: top, candidates: rows.length };
    });
    return J(res);
  }
