// @ts-check
  // submissions
  if (p === "/api/my" && A.r === "student") {
    const s = await fq(env, "sub", [["code", A.c]], 500, false, ["exam", "code", "name", "pages", "done", "doneAt", "graded", "scores", "total", "comment"]);
    const avg = {};
    try {
      const done = new Set(s.filter((x) => x.graded).map((x) => x.exam));
      const pubs = (await exams(env)).filter((x) => x.pub && done.has(x.id)).sort((a, b) => b.start - a.start).slice(0, 12);
      await Promise.all(pubs.map(async (x) => { const v = await examAvg(env, x); if (v != null) avg[x.id] = v; }));
    } catch (e) { /* المعدلات اختيارية */ }
    return J({ subs: s.map((x) => subView(x)), avg, now: Date.now() });
  }
  if (p === "/api/sub") {
    const e = url.searchParams.get("exam"); const c = lc(url.searchParams.get("code") || A.c);
    if (!(await canSeeSubmission(env, A, e, c))) return bad("غير مسموح", 403);
    const sk = sid(e, c);
    const s = await memo("sub:" + sk, 4000, () => fget(env, "sub", sk));
    const ob = s && s.graded ? await fget(env, "obj", sk) : null;
    const v = (s ? pageList(s).length + ":" + pageList(s).reduce((a, x) => a + x.v, 0) + "|" + (s.done ? 1 : 0) + "|" + (s.graded ? s.gradedAt || 1 : 0) : "0") + "|" + (ob ? ob.status + "|" + (ob.n || 0) + "|" + (ob.repAt || 0) : "");
    if (url.searchParams.get("v") === v) return J({ same: true, v, now: Date.now() });
    return J({ v, sub: s ? subView(s, isStaff) : { exam: e, code: c, n: 0, pages: [], done: false, graded: false, scores: [], total: null, comment: "" }, obj: objView(ob), now: Date.now() });
  }
  if (p === "/api/finish" && A.r === "student") {
    const e = String(body.exam), id = sid(e, A.c);
    const ex = await examGet(env, A, e);
    if (!ex || !isOpen(ex, Date.now())) return bad("انتهى وقت الامتحان، لا يمكن إنهاء التسليم الآن", 403);
    const s = await fget(env, "sub", id, ["pages", "done", "doneAt", "name"]);
    if (s && s.done) return J({ ok: true, already: true });
    if (!s || !pageList(s).length) return bad("لم تُرفع أي صفحة بعد. أضف صور إجابتك أولاً.");
    await fupd(env, "sub", id, { exam: e, code: A.c, name: s.name || A.n, done: true, doneAt: Date.now() });
    SUBM.delete(id); bust("sub:" + id);
    return J({ ok: true });
  }
  if (p === "/api/subs" && isStaff) {
    const e = url.searchParams.get("exam");
    const exs = await examGet(env, A, e); if (!exs) return bad("غير موجود", 404);
    const mg = await monitorGroups(env, A, exs);
    if (A.r === "assistant" && !mg.size) return bad("لا تملك صلاحية متابعة هذا الامتحان", 403);
    const [stu0, subs] = await Promise.all([usersOf(env, A, "student"), memo("subs:" + e, 20000, () => fq(env, "sub", [["exam", e]], 20000, false, ["code", "pages", "done", "doneAt", "graded", "total"]), true)]);
    const stu = stu0.filter((u) => exFor(exs, sg(u)) && (A.r !== "assistant" || hit(sg(u), [...mg])));
    const m = new Map(subs.map((s) => [s.code, s]));
    let ob = []; try { ob = await memo("objs:" + e, 20000, () => fq(env, "obj", [["exam", e]], 20000, false, ["code", "status"]), true); } catch (x) { /* اختياري */ }
    const op = new Set(ob.filter((o) => o.status === "open").map((o) => o.code));
    const rows = stu.map((u) => { const s = m.get(u.id); return { code: u.id, name: u.name, grd: u.grd || "", tg: !!u.tgid, n: s ? pageList(s).length : 0, done: !!(s && s.done), graded: !!(s && s.graded), total: s && s.graded ? s.total : null, obj: op.has(u.id) }; });
    let h = 7; for (const r of rows) { const z = r.code + r.n + (r.done ? 1 : 0) + (r.graded ? 1 : 0) + (r.obj ? 1 : 0); for (let i = 0; i < z.length; i++) h = (h * 31 + z.charCodeAt(i)) | 0; }
    const v = rows.length + ":" + h; if (url.searchParams.get("v") === v) return J({ same: true, v });
    return J({ rows, v });
  }
  if (p === "/api/grade" && A.r === "grader") {
    const e = String(body.exam); const c = lc(body.code);
    if (!(await canSee(env, A, c))) return bad("غير مسموح", 403);
    const ex = await examGet(env, A, e);
    if (!ex) return bad("الامتحان غير موجود", 404);
    if (!(await canGradeSubmission(env, A, e, c))) return bad("لا تملك صلاحية إجراء التصحيح لهذه الورقة", 403);
    const scores = ex.qs.map((q, i) => r1(Math.max(0, Math.min(q.max, Number((body.scores || [])[i]) || 0))));
    const total = r1(scores.reduce((a, b) => a + b, 0));
    const ann = (Array.isArray(body.ann) ? body.ann : []).slice(0, 30).map((x) => {
      const s = typeof x === "string" ? x : JSON.stringify(x || []);
      try { const pr = JSON.parse(s); return Array.isArray(pr) ? JSON.stringify(pr) : "[]"; } catch { return "[]"; }
    });
    if (ann.reduce((a, x) => a + x.length, 0) > 700000) return bad("التأشيرات كبيرة جداً، قلل الرسم");
    const u = await fget(env, "usr", c);
    const comment = String(body.comment || "").slice(0, 1000);
    await fupd(env, "sub", sid(e, c), { exam: e, code: c, name: u ? u.name : "", scores, total, comment, ann, graded: true, gradedBy: A.c, gradedAt: Date.now() });
    bust("subs:" + e); bust("rank:" + e); bust("sub:" + sid(e, c));
    if (typeof ex.avg === "number") { try { await fupd(env, "exm", e, { avg: null }); AVGP.delete(e); bust("exams"); } catch (x) { /* اختياري */ } } // المتوسط المحفوظ يصبح قديماً بعد كل تصحيح جديد فيُعاد حسابه
    await audit(env, A, "submission.grade", { exam: e, code: c, total });
    const sent = await notifyGrade(env, u, ex, total, scores, comment);
    await sendPushToStudent(env, c, "🎉 صدرت درجتك في " + ex.title, "حصلت على " + total + " — افتح التطبيق لمشاهدة ورقتك مصحّحة", { type: "grade", examId: e }, u);
    return J({ ok: true, total, sent, tg: !!(u && u.tgid) });
  }
  if (p === "/api/img") {
    const e = url.searchParams.get("e"); const c = lc(url.searchParams.get("c")); const i = parseInt(url.searchParams.get("i"), 10);
    if (!(await canSeeSubmission(env, A, e, c))) return new Response("forbidden", { status: 403 });
    const sk = sid(e, c);
    let s = await memo("pg:" + sk, 5000, () => fget(env, "sub", sk, ["pages"]));
    let pg = s && s.pages && s.pages[i];
    if (!pg) { bust("pg:" + sk); s = await fget(env, "sub", sk, ["pages"]); pg = s && s.pages && s.pages[i]; }
    if (!pg) return new Response("not found", { status: 404 });
    const fid = String(pg).split("|")[0];
    if (fid.startsWith("p/")) { // صفحة مرفوعة من التطبيق (R2)
      if (!env.R2) return new Response("storage not bound", { status: 500 });
      const o = await env.R2.get(fid);
      if (!o) return new Response("not found", { status: 404 });
      return new Response(o.body, { headers: { "content-type": "image/jpeg", "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer" } });
    }
    if (fid.startsWith("f/")) { // صفحة مرفوعة من التطبيق (Firestore)
      const d = await fget(env, "pgi", fid.slice(2));
      if (!d || !d.d) return new Response("not found", { status: 404 });
      return new Response(b64bytes(d.d), { headers: { "content-type": "image/jpeg", "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer" } });
    }
    if (!env.BOT_TOKEN) return new Response("not found", { status: 404 }); // صفحات قديمة كانت عبر تليكرام
    const fp = await memo("fp:" + fid, 3000000, async () => { const j = await (await tg(env, "getFile", { file_id: fid })).json(); if (!j.ok) throw new Error("getFile"); return j.result.file_path; });
    const f = await fetch("https://api.telegram.org/file/bot" + env.BOT_TOKEN + "/" + fp);
    return new Response(f.body, { headers: { "content-type": f.headers.get("content-type") || "image/jpeg", "cache-control": "no-store" } });
  }

