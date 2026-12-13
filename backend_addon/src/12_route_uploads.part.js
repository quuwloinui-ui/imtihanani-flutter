// @ts-check
  if (p === "/api/dl" && req.method === "POST" && isStaff) {
    if (!ipRate("dl|" + A.c, 10, 600000)) return bad("طلبات كثيرة", 429);
    if ((Number(req.headers.get("content-length")) || 0) > 12000000) return bad("حجم الملف غير مناسب", 413);
    const buf = await req.arrayBuffer();
    if (buf.byteLength < 8 || buf.byteLength > 12000000) return bad("حجم الملف غير مناسب");
    if (new TextDecoder().decode(new Uint8Array(buf, 0, 4)) !== "%PDF") return bad("الملف ليس PDF");
    const id = genCode(20), name = String(url.searchParams.get("n") || "results.pdf").replace(/[\\/:*?"<>|\r\n]+/g, "_").slice(0, 120), at = Date.now();
    let saved = false;
    if (env.R2) { try { await env.R2.put("dl/" + id, buf, { httpMetadata: { contentType: "application/pdf" }, customMetadata: { at: String(at), name, c: A.c } }); saved = true; } catch (x) { /* non-fatal */ } }
    if (!saved) { // بديل بدون R2: أجزاء 450KB في Firestore
      try {
        const CH = 450000, n = Math.ceil(buf.byteLength / CH);
        for (let k = 0; k < n; k++) await fset(env, "dlc", id + "_" + k, { d: b64std(new Uint8Array(buf, k * CH, Math.min(CH, buf.byteLength - k * CH))) });
        await fset(env, "dlm", id, { n, name, at });
        saved = true;
      } catch (x) { console.error("dl " + (x && x.message)); return bad("تعذّر حفظ الملف مؤقتاً", 500); }
    }
    try { // تنظيف المؤقتات الأقدم من ساعة
      const M = await fq(env, "dlm", null, 50);
      for (const m of M.filter((m) => Date.now() - Number(m.at || 0) > 3600000)) { for (let k = 0; k < (m.n || 0); k++) await fdel(env, "dlc", m.id + "_" + k); await fdel(env, "dlm", m.id); }
      if (env.R2) { const L = await env.R2.list({ prefix: "dl/", limit: 200, include: ["customMetadata"] }); const old = L.objects.filter((o) => Date.now() - Number((o.customMetadata || {}).at || 0) > 3600000).map((o) => o.key); if (old.length) await env.R2.delete(old); }
    } catch (x) { /* non-fatal */ }
    return J({ id });
  }
  if (p === "/api/sendimg" && req.method === "POST" && A.r === "grader") {
    const e = String(url.searchParams.get("e") || ""), c = lc(url.searchParams.get("c")), i = parseInt(url.searchParams.get("i"), 10) || 0;
    if (!e || !(await canGradeSubmission(env, A, e, c))) return bad("غير مسموح", 403);
    if ((Number(req.headers.get("content-length")) || 0) > 4000000) return bad("الصورة كبيرة", 413);
    const u = await fget(env, "usr", c);
    if (!u || !u.tgid) return J({ ok: false });
    if (!ipRate("si|" + A.c, 20, 60000)) return bad("طلبات كثيرة", 429);
    const buf = await req.arrayBuffer();
    if (buf.byteLength > 4000000) return bad("الصورة كبيرة");
    { const h = new Uint8Array(buf.slice(0, 3)); if (buf.byteLength < 100 || h[0] !== 0xff || h[1] !== 0xd8 || h[2] !== 0xff) return bad("الصورة غير صالحة (JPEG فقط)"); }
    const fd = new FormData();
    fd.append("chat_id", u.tgid); fd.append("caption", "✏️ صفحة " + (i + 1) + " بعد التصحيح");
    fd.append("photo", new Blob([buf], { type: "image/jpeg" }), "p.jpg");
    if (!env.BOT_TOKEN) return J({ ok: false });
    const r = await fetchWithTimeout("https://api.telegram.org/bot" + env.BOT_TOKEN + "/sendPhoto", { method: "POST", body: fd }, 10000).catch(() => ({ ok: false }));
    return J({ ok: r.ok });
  }
  if (p === "/api/upload" && req.method === "POST" && A.r === "student") {
    if (!ipRate("upl|" + A.c, 40, 60000)) return bad("طلبات رفع كثيرة، انتظر قليلاً", 429);
    const e = String(url.searchParams.get("e") || ""), k = lc(url.searchParams.get("k"));
    if (!/^[A-Za-z0-9_-]{1,40}$/.test(e) || !/^[a-z0-9_-]{8,40}$/.test(k)) return bad("طلب غير صالح");
    if ((Number(req.headers.get("content-length")) || 0) > MAXB + 2000) return bad("الصورة كبيرة جداً", 413);
    const ex = await examGet(env, A, e);
    if (!ex || !isOpen(ex, Date.now())) return bad("الامتحان غير مفتوح الآن", 403);
    const u = await memo("ug:" + A.c, 30000, () => fget(env, "usr", A.c));
    if (!u || isLocked(u)) return bad("الحساب غير متاح", 403);
    const id = sid(ex.id, A.c);
    const st = await subState(env, id);
    if (st.done) return bad("تم إنهاء التسليم مسبقاً", 403);
    if (st.uq.has(k)) return J({ ok: true, dup: true, n: st.uq.size });
    if (st.uq.size >= MAXP) return bad("وصلت للحد الأقصى من الصفحات (" + MAXP + ")", 409);
    const buf = await req.arrayBuffer();
    if (buf.byteLength > MAXB) return bad("الصورة كبيرة جداً", 413);
    const hd = new Uint8Array(buf.slice(0, 3));
    if (buf.byteLength < 2000 || hd[0] !== 0xff || hd[1] !== 0xd8 || hd[2] !== 0xff) return bad("الصورة غير صالحة (JPEG فقط)");
    let ref;
    try { ref = await putPage(env, ex.id, A.c, k, buf); } catch (x) { console.error("putPage " + x.message); return bad("تعذّر حفظ الصورة، أعد المحاولة", 503); }
    const at = Date.now();
    let appended = false;
    try { appended = await fappendOnce(env, id, { exam: ex.id, code: A.c, name: u.name }, [ref + "|0|" + at + "|" + k], id + "__" + k); }
    catch (x) { console.error("upload " + x.message); return bad("تعذّر تسجيل الصفحة، أعد المحاولة", 503); }
    if (!appended) {
      if (ref.startsWith("p/") && env.R2) await env.R2.delete(ref).catch(() => {});
      else if (ref.startsWith("f/")) await fdel(env, "pgi", ref.slice(2)).catch(() => {});
      return J({ ok: true, dup: true, n: st.uq.size });
    }
    st.uq.add(k); SUBM.delete(id); bust("sub:" + id); bust("pg:" + id);
    return J({ ok: true, n: st.uq.size });
  }
  if (p === "/api/replace" && req.method === "POST" && A.r === "student") { // استبدال صورة مرفوعة بصورة أخرى حتى نهاية وقت الامتحان فقط
    if (!ipRate("rpl|" + A.c, 25, 60000)) return bad("طلبات استبدال كثيرة، انتظر قليلاً", 429);
    const e = String(url.searchParams.get("e") || ""), k = lc(url.searchParams.get("k")), i = parseInt(url.searchParams.get("i"), 10);
    if (!/^[A-Za-z0-9_-]{1,40}$/.test(e) || !/^[a-z0-9_-]{8,40}$/.test(k) || !(i >= 0)) return bad("طلب غير صالح");
    if ((Number(req.headers.get("content-length")) || 0) > MAXB + 2000) return bad("الصورة كبيرة جداً", 413);
    const ex = await examGet(env, A, e);
    if (!ex || !isOpen(ex, Date.now())) return bad("انتهى وقت الامتحان، لا يمكن استبدال الصور الآن", 403);
    const u = await memo("ug:" + A.c, 30000, () => fget(env, "usr", A.c));
    if (!u || isLocked(u)) return bad("الحساب غير متاح", 403);
    const id = sid(ex.id, A.c);
    const s0 = await fget(env, "sub", id, ["pages", "done"]);
    if (s0 && s0.done) return bad("تم إنهاء التسليم مسبقاً", 403);
    const arr0 = (s0 && s0.pages) || [];
    if (i >= arr0.length) return bad("الصفحة غير موجودة", 404);
    const same = (x) => String(x).split("|");
    if (arr0.some((x) => (same(x)[3] || same(x)[0]) === k)) return J({ ok: true, dup: true });
    const buf = await req.arrayBuffer();
    if (buf.byteLength > MAXB) return bad("الصورة كبيرة جداً", 413);
    const hd = new Uint8Array(buf.slice(0, 3));
    if (buf.byteLength < 2000 || hd[0] !== 0xff || hd[1] !== 0xd8 || hd[2] !== 0xff) return bad("الصورة غير صالحة (JPEG فقط)");
    let ref;
    try { ref = await putPage(env, ex.id, A.c, k, buf); } catch (x) { console.error("putPage " + x.message); return bad("تعذّر حفظ الصورة، أعد المحاولة", 503); }
    const old = arr0[i], oa = same(old);
    try {
      const s1 = await fget(env, "sub", id, ["pages"]); // قراءة ثانية قبل الكتابة لتقليل التعارض مع رفع متزامن
      const arr = ((s1 && s1.pages) || []).slice(); const j = arr.indexOf(old);
      if (j < 0) {
        if (ref.startsWith("p/") && env.R2) await env.R2.delete(ref).catch(() => {});
        else if (ref.startsWith("f/")) await fdel(env, "pgi", ref.slice(2)).catch(() => {});
        return bad("تغيّرت الصفحات، حدّث الصفحة وأعد المحاولة", 409);
      }
      arr[j] = ref + "|0|" + (oa[2] || Date.now()) + "|" + k + "|" + Date.now();
      await fupd(env, "sub", id, { pages: arr });
    } catch (x) {
      if (ref.startsWith("p/") && env.R2) await env.R2.delete(ref).catch(() => {});
      else if (ref.startsWith("f/")) await fdel(env, "pgi", ref.slice(2)).catch(() => {});
      console.error("replace " + x.message); return bad("تعذّر استبدال الصورة، أعد المحاولة", 503);
    }
    SUBM.delete(id); bust("sub:" + id); bust("pg:" + id); bust("subs:" + ex.id);
    try { // حذف الصورة القديمة لتوفير المساحة (اختياري)
      const of = oa[0];
      if (of.startsWith("p/") && env.R2) await env.R2.delete(of);
      else if (of.startsWith("f/")) await fdel(env, "pgi", of.slice(2));
    } catch (x) { /* اختياري */ }
    return J({ ok: true });
  }
  const body = req.method === "POST" ? await req.json().catch(() => ({})) : {};
  if (req.method === "POST" && !bodyShapeOk(body)) return bad("جسم الطلب غير صالح", 400);

