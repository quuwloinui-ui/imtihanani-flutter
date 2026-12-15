// @ts-check
  if (p === "/api/rooms") {
    const gl = await groups(env); const out = [];
    if (STAFF.includes(A.r)) {
      out.push({ id: "staff", name: "فريق العمل", w: true });
      const ids = new Set(await myGroupIds(env, A));
      gl.filter((g) => ids.has(g.id)).forEach((g) => out.push({ id: "g_" + g.id, name: "مجموعة: " + g.name, w: true }));
      (await usersOf(env, A, "student")).slice().sort((a, b) => String(a.name || "").localeCompare(String(b.name || ""), "ar"))
        .forEach((u) => out.push({ id: "d_" + u.id, name: u.name || u.id, k: "d", w: true }));
    } else {
      const u = await fget(env, "usr", A.c); const myg = gl.filter((x) => sg(u).includes(x.id));
      const gid = (u && u.grd) || (myg.length && myg[0].graders[0]) || "";
      const gu = gid ? (await usersOf(env, A, "grader")).find((x) => x.id === gid) : null;
      out.push({ id: "d_" + A.c, name: "💬 المصحح" + (gu && gu.name ? ": " + gu.name : ""), k: "d0", w: true });
      myg.forEach((g) => out.push({ id: "g_" + g.id, name: "مجموعة: " + g.name, w: false }));
    }
    return J({ rooms: out });
  }
  if (p === "/api/chat/unread") {   // عدّاد رسائل الطلاب لكل محادثة (للفريق فقط، ولطلابهم الظاهرين لهم فقط)
    if (!STAFF.includes(A.r)) return J({ u: {} });
    const ids = new Set((await usersOf(env, A, "student")).map((x) => x.id));
    const L = await memo("unr", 4000, () => fq(env, "rmu", null, 5000));
    const u = {};
    L.forEach((d) => { if (/^d_/.test(d.id) && ids.has(d.id.slice(2))) u[d.id] = { n: Number(d.su) || 0, at: Number(d.at) || 0 }; });
    return J({ u });
  }
  if (p === "/api/chat") {
    const room = nroom(url.searchParams.get("room")); const acc = await roomAcc(env, A, room);
    if (!acc) return bad("غير مسموح", 403);
    const L = await memo("chat:" + room, 2000, async () => (await fq(env, "msg", [["room", room]], 60, true)).reverse());
    const v = L.length + ":" + (L.length ? L[0].id + ":" + L[L.length - 1].id : "") + ":" + L.reduce((a, m) => Math.max(a, m.up || 0), 0);
    if (url.searchParams.get("v") === v) return J({ same: true, v });
    const view = (m) => {
      const rx = {}; let my = "";
      for (const k of RX) { const a = m["x_" + k]; if (Array.isArray(a) && a.length) { rx[k] = a.length; if (a.includes(A.c)) my = k; } }
      return { id: m.id, n: m.n, r: m.r, c: m.c, t: m.t || "", at: m.at, img: m.img || "", ed: m.ed || 0, rx, my };
    };
    return J({ v, w: acc.w, msgs: L.map(view), now: Date.now() });
  }
  if (p === "/api/chat/send" && req.method === "POST") {
    const room = nroom(body.room), t = String(body.t || "").trim().slice(0, 1000), d = typeof body.img === "string" ? body.img : "";
    if (!t && !d) return bad("اكتب رسالة أو اختر صورة");
    const acc = await roomAcc(env, A, room);
    if (!acc) return bad("غير مسموح", 403);
    if (!acc.w) return bad("هذه المجموعة للقراءة فقط", 403);
    if (!ipRate("msg|" + A.c, A.r === "student" ? 60 : 120, 60000)) return bad("رسائل كثيرة، انتظر قليلاً", 429);
    let img = "";
    if (d) {
      if (d.length < 100 || d.length > 900000 || !d.startsWith("/9j/") || !/^[A-Za-z0-9+/=]+$/.test(d)) return bad("الصورة غير صالحة أو كبيرة");
      img = "c" + pid(); await fset(env, "cimg", img, { room, by: A.c, d, at: Date.now() });
    }
    const id = pid(); await fset(env, "msg", id, { room, n: A.n, r: A.r, c: A.c, t, at: Date.now(), img: img || undefined }); bust("chat:" + room);
    if (A.r === "student" && /^d_/.test(room)) { // عدّاد رسائل الطالب لإظهار شارة «رسائل جديدة» عند المصحح/المدير
      try { await fcommit(env, [(root) => ({ update: { name: root + "rmu/" + eid(room), fields: encF({ at: Date.now() }) }, updateMask: { fieldPaths: ["at"] }, updateTransforms: [{ fieldPath: "su", increment: { integerValue: "1" } }] })]); bust("unr"); } catch (e) { /* اختياري */ }
      await sendPushToStaff(env, "💬 رسالة جديدة من طالب", A.n + ": " + (t ? t.slice(0, 100) : "📷 صورة جديدة"), { type: "chat", room }).catch(() => {});
    } else if (STAFF.includes(A.r) && /^d_/.test(room)) {
      await sendPushToStudent(env, room.slice(2), "💬 رسالة جديدة من " + A.n, t ? t.slice(0, 120) : "📷 أرسل صورة جديدة", { type: "chat", room }).catch(() => {});
    } else if (STAFF.includes(A.r) && /^g_/.test(room)) {
      await sendPushToTopic(env, "group_" + room.slice(2), "💬 رسالة جديدة في المجموعة", "افتح التطبيق لقراءة الرسالة الجديدة.", { type: "chat", room }).catch(() => {});
    }
    return J({ ok: true });
  }
  if (p === "/api/chat/edit" && req.method === "POST") {   // التعديل لصاحب الرسالة فقط، ويُحفظ النص السابق ليراه الطرفان
    const m = await fget(env, "msg", String(body.id || ""));
    if (!m) return bad("الرسالة غير موجودة", 404);
    const acc = await roomAcc(env, A, m.room);
    if (!acc) return bad("غير مسموح", 403);
    if (m.c !== A.c) return bad("يمكنك تعديل رسائلك فقط", 403);
    if (!acc.w) return bad("لا يمكن التعديل في مجموعة للقراءة فقط", 403);
    const t = String(body.t || "").trim().slice(0, 1000);
    if (!t && !m.img) return bad("الرسالة فارغة");
    if (t === (m.t || "")) return J({ ok: true });
    const now = Date.now();
    const h = [...(Array.isArray(m.h) ? m.h : []), { t: m.t || "", at: m.ed || m.at }].slice(-20);
    try { await fcommit(env, [wUpd("msg", m.id, { t, h, ed: now, up: now })]); } catch (e) { return bad("الرسالة غير موجودة", 404); }
    bust("chat:" + m.room); return J({ ok: true });
  }
  if (p === "/api/chat/hist") {
    const m = await fget(env, "msg", String(url.searchParams.get("id") || ""));
    if (!m) return bad("الرسالة غير موجودة", 404);
    if (!(await roomAcc(env, A, m.room))) return bad("غير مسموح", 403);
    return J({ t: m.t || "", ed: m.ed || 0, at: m.at, h: (Array.isArray(m.h) ? m.h : []).map((x) => ({ t: x.t || "", at: x.at || 0 })) });
  }
  if (p === "/api/chat/react" && req.method === "POST") { // تفاعل واحد لكل مستخدم على الرسالة؛ k فارغ = إزالة التفاعل
    const id = String(body.id || ""), k = String(body.k || "");
    if (k && !RX.includes(k)) return bad("تفاعل غير معروف");
    const m = await fget(env, "msg", id, ["room"]);
    if (!m) return bad("الرسالة غير موجودة", 404);
    if (!(await roomAcc(env, A, m.room))) return bad("غير مسموح", 403);
    const tr = RX.map((x) => ({ fieldPath: "x_" + x, [x === k ? "appendMissingElements" : "removeAllFromArray"]: { values: [enc(A.c)] } }));
    try { await fcommit(env, [wUpd("msg", id, { up: Date.now() }, tr)]); } catch (e) { return bad("الرسالة غير موجودة", 404); }
    bust("chat:" + m.room); return J({ ok: true });
  }
  if (p === "/api/chat/del" && req.method === "POST") {    // الحذف للمدرس/المصحح/المساعد/المدير فقط، لا للطالب
    if (!MGR.includes(A.r)) return bad("الحذف الكامل للمدير والمدرس فقط", 403);
    const id = String(body.id || ""), m = await fget(env, "msg", id);
    if (!m) return J({ ok: true });
    if (!(await roomAcc(env, A, m.room))) return bad("غير مسموح", 403);
    if (m.room === "staff" && !ADM.includes(A.r) && m.c !== A.c) return bad("غير مسموح", 403);
    await fdel(env, "msg", id); if (m.img) await fdel(env, "cimg", m.img);
    bust("chat:" + m.room); return J({ ok: true });
  }
  if (p === "/api/chat/clear" && req.method === "POST") {  // حذف المحادثة كاملة (على دفعات؛ more=true يعني كرّر الطلب)
    if (!MGR.includes(A.r)) return bad("الحذف الكامل للمدير والمدرس فقط", 403);
    const room = nroom(body.room);
    if (room === "staff" ? !FULL.includes(A.r) : !(await roomAcc(env, A, room))) return bad("غير مسموح", 403);
    const ms = await fq(env, "msg", [["room", room]], 500, false, ["room"]);
    if (ms.length) await fcommit(env, ms.map((x) => (root) => ({ delete: root + "msg/" + eid(x.id) })));
    const im = await fq(env, "cimg", [["room", room]], 60, false, ["room"]);
    for (let i = 0; i < im.length; i += 6) await fcommit(env, im.slice(i, i + 6).map((x) => (root) => ({ delete: root + "cimg/" + eid(x.id) })));
    bust("chat:" + room);
    if (/^d_/.test(room)) bust("unr");
    return J({ ok: true, more: ms.length >= 500 || im.length >= 60 });
  }
  if (p === "/api/cpic") {
    const d = await fget(env, "cimg", String(url.searchParams.get("id") || "x"));
    if (!d || !d.d) return new Response("not found", { status: 404 });
    if (!(await roomAcc(env, A, d.room))) return new Response("forbidden", { status: 403 });
    try { return new Response(b64bytes(d.d), { headers: { "content-type": "image/jpeg", "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer" } }); } catch (_) { return new Response("not found", { status: 404 }); }
  }
  if (p === "/api/news") {
    try { const L = await memo("news", 15000, () => fq(env, "nw", null, 30, true)); const v = L.length + ":" + (L.length ? L[0].id : ""); if (url.searchParams.get("v") === v) return J({ same: true, v }); return J({ v, news: L.map((x) => ({ id: x.id, t: x.t, at: x.at, by: x.by })) }); }
    catch (e) { return J({ news: [], err: String(e.message).slice(0, 200) }); }
  }
  if (p === "/api/news/add" && ADM.includes(A.r)) {
    const t = String(body.t || "").trim().slice(0, 1500); if (!t) return bad("اكتب نص التبليغ");
    await fset(env, "nw", pid(), { t, at: Date.now(), by: A.n }); bust("news"); await sendPushToTopic(env, "students", "📢 تبليغ جديد", t.slice(0, 140), { type: "news" }).catch(() => {}); return J({ ok: true });
  }
  if (p === "/api/news/del" && FULL.includes(A.r)) { const id = String(body.id || "").trim(); if (!id || id.includes("/")) return bad("معرّف التبليغ مطلوب"); await fdel(env, "nw", id); bust("news"); return J({ ok: true }); }
