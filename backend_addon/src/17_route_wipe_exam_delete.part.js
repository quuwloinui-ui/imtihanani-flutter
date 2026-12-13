// @ts-check
  if (p === "/api/wipe" && req.method === "POST" && FULL.includes(A.r)) {
    // تنظيف المنصة: امتحانات + تسليمات + صور + طلاب. يتطلب كود المدير وكلمته من جديد.
    const wc = lc(body.code), wp = String(body.pw || ""), sec = { owner: env.OWNER_PASS, admin: env.ADMIN_PASS };
    // حد دائم في Firestore (يصمد أمام تعدد نسخ الخادم)، لا في الذاكرة فقط: 5 محاولات خاطئة لكل مدير كل 10 دقائق
    const wl = [{ k: "wipe|" + A.c, max: 5 }];
    if (await rlBlocked(env, wl)) return bad("محاولات كثيرة، حاول بعد 10 دقائق", 429);
    if (wc !== String(A.c) || !sec[wc] || !teq(wp, sec[wc])) { await rlFail(env, wl); await new Promise((r) => setTimeout(r, 400)); return bad("الكود أو كلمة المرور غير صحيحة", 401); }
    const list = async (col, where, sel, lim) => {
      const t = await getToken(env);
      const sq = { from: [{ collectionId: col }], select: { fields: (sel || []).concat(sel && sel.length ? [] : ["__name__"]).map((f) => ({ fieldPath: f })) }, limit: lim || 300 };
      if (where) sq.where = { fieldFilter: { field: { fieldPath: where[0] }, op: "EQUAL", value: enc(where[1]) } };
      const r = await fetch(BASE(t) + ":runQuery", { method: "POST", headers: { authorization: "Bearer " + t.token, "content-type": "application/json" }, body: JSON.stringify({ structuredQuery: sq }) });
      if (!r.ok) throw new Error("db query " + col + " " + r.status);
      return (await r.json()).filter((x) => x.document).map((x) => x.document);
    };
    // ميزانية طلبات لكل استدعاء (حد الطلبات الفرعية في Workers). وثائق pgi/img كبيرة (صور) فتُحذف بدفعات صغيرة
    // لأن Firestore يرفض عملية commit يتجاوز حجمها ~10MB (والحذف يحتسب حجم الوثيقة المحذوفة).
    let budget = 40, n = 0, step = "", more = false;
    const CH = { pgi: 6, img: 8, cimg: 6, sub: 100 };
    try {
      // 1) الطلاب أولاً (وهم الغرض الأساسي)، ثم بقية البيانات
      step = "usr";
      for (;;) {
        if (budget < 2) { more = true; break; }
        const L = await list("usr", ["role", "student"], ["tgid"], 150); budget--;
        if (!L.length) break;
        const ws = [];
        for (const d of L) {
          const u = toDoc(d), id = u.id;
          ws.push(() => ({ delete: d.name }));
          if (u.tgid) ws.push((root) => ({ delete: root + "tgu/" + eid(u.tgid) }));
          ws.push((root) => ({ delete: root + "prf/" + eid(id) }));
        }
        await fcommit(env, ws); budget--; n += L.length;
      }
      if (!more) {
        outer: for (const col of ["sub", "pgi", "img", "cimg", "msg", "obj", "exm", "rem", "gp", "mem", "asgn", "subreq", "actcode", "frnd", "cl", "sb", "dup"]) {
          step = col; const ch = CH[col] || 300;
          for (;;) {
            if (budget < 2) { more = true; break outer; }
            const nch = Math.min(8, budget - 1);
            const L = await list(col, null, null, Math.min(300, ch * nch)); budget--;
            if (!L.length) break;
            const parts = [];
            for (let i = 0; i < L.length; i += ch) parts.push(L.slice(i, i + ch));
            await Promise.all(parts.map((part) => fcommit(env, part.map((d) => () => ({ delete: d.name })))));
            budget -= parts.length; n += L.length;
          }
        }
      }
    } catch (e) { return J({ error: "تعذّر الحذف عند «" + step + "»: " + String(e && e.message || e).slice(0, 200), n }, 500); }
    if (!more && env.R2) {
      step = "r2";
      for (;;) {
        if (budget < 2) { more = true; break; }
        const listed = await env.R2.list({ prefix: "p/", limit: 500 }); budget--;
        const keys = (listed.objects || []).map((o) => o.key);
        if (!keys.length) break;
        await env.R2.delete(keys); budget--; n += keys.length;
      }
    }
    const done = !more;
    if (done) { MEM.clear(); PIC.clear(); TGU.clear(); SUBM.clear(); bust(""); await audit(env, A, "wipe.complete", { n }); }
    return J({ ok: true, done, n, step });
  }
  if (p === "/api/exam/del" && (FULL.includes(A.r) || A.r === "teacher")) {
    const examId = String(body.id || "").trim();
    if (!examId) return bad("معرّف الامتحان مطلوب");
    const ex0 = await fget(env, "exm", examId);
    if (!ex0) return bad("الامتحان غير موجود", 404);
    if (A.r === "teacher" && (ex0.by !== A.c || !(await canEditEx(env, A, ex0)))) return bad("يمكنك حذف الامتحانات التي أنشأتها لمجموعتك فقط", 403);
    try { const cleaned = await purgeExamData(env, examId, ex0); await fdel(env, "exm", examId); await audit(env, A, "exam.delete", { exam: examId, cleaned }); bust("exams"); return J({ ok: true, cleaned }); }
    catch (e) { await audit(env, A, "exam.delete.failed", { exam: examId, error: String(e.message).slice(0, 200) }); return bad("تعذّر تنظيف بيانات الامتحان بالكامل: " + String(e.message).slice(0, 160), 500); }
  }

