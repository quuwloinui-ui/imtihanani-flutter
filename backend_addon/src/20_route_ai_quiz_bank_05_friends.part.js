// 18) قائمة الأصدقاء (حفظ الأصدقاء للتحدي المباشر دون إعادة البحث)
if (p === "/api/friends") {
  const _getFrnd = async (c) => {
    const low = String(c || "").toLowerCase();
    const d = await fget(env, "frnd", low).catch(() => null);
    if (d && Array.isArray(d.list)) return d;
    if (c && c !== low) {
      const alt = await fget(env, "frnd", c).catch(() => null);
      if (alt && Array.isArray(alt.list)) return alt;
    }
    return { list: [] };
  };
  const doc = await _getFrnd(A.c);
  const list = Array.isArray(doc?.list) ? doc.list : [];
  return J({ friends: list });
}

if (p === "/api/friends/request" && req.method === "POST" || p === "/api/friends/add" && req.method === "POST") {
  if (!ipRate("frnd|" + A.c, 15, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const meLow = A.c.toLowerCase();
  const fid = String(body.code || "").trim().toLowerCase();
  if (!fid || sameCode(fid, meLow)) return bad("أدخل معرف صديق صالحاً");
  const _getFrnd = async (c) => {
    const low = String(c || "").toLowerCase();
    const d = await fget(env, "frnd", low).catch(() => null);
    if (d && Array.isArray(d.list)) return d;
    if (c && c !== low) {
      const alt = await fget(env, "frnd", c).catch(() => null);
      if (alt && Array.isArray(alt.list)) return alt;
    }
    return { list: [] };
  };
  const [target, myDoc] = await Promise.all([
    fget(env, "usr", fid, ["name", "role", "locked", "prov"]).catch(() => null),
    _getFrnd(A.c),
  ]);
  if (!target || target.locked || target.role !== "student") return ipRate("miss|" + A.c, 20, 86400000) ? bad("لم يُعثر على طالب بهذا المعرف", 404) : bad("تجاوزت حد المحاولات الخاطئة اليوم", 429);
  if (Array.isArray(myDoc.list) && myDoc.list.some((x) => sameCode(x.code, fid))) {
    return J({ ok: true, alreadyFriends: true, friends: myDoc.list });
  }
  const me = await fget(env, "usr", meLow, ["name", "prov"]).catch(() => null);
  const reqId = [meLow, fid].sort().join("_");
  const existing = await fget(env, "frndreq", reqId).catch(() => null);
  if (existing && existing.status === "pending") {
    // إذا كان الصديق قد أرسل طلباً مسبقاً، نقبله تلقائياً ويصبحان صديقين فوراً
    if (sameCode(existing.fromCode, fid) && sameCode(existing.toCode, meLow)) {
      await fupd(env, "frndreq", reqId, { status: "accepted", respondedAt: Date.now() });
      const theirDoc = await _getFrnd(fid);
      const myList = (myDoc.list || []).filter((x) => !sameCode(x.code, fid));
      myList.unshift({ code: fid, name: existing.fromName || target.name || fid, prov: existing.fromProv || target.prov || "", at: Date.now() });
      const theirList = (theirDoc.list || []).filter((x) => !sameCode(x.code, meLow));
      theirList.unshift({ code: meLow, name: me?.name || A.n || meLow, prov: me?.prov || "", at: Date.now() });
      await Promise.all([
        fset(env, "frnd", meLow, { list: myList.slice(0, 100) }),
        fset(env, "frnd", fid, { list: theirList.slice(0, 100) }),
      ]);
      return J({ ok: true, autoAccepted: true, friends: myList.slice(0, 100) });
    }
    return J({ ok: true, request: existing, already: true });
  }
  const doc = {
    id: reqId,
    fromCode: meLow,
    fromName: me?.name || A.n || meLow,
    fromProv: me?.prov || "",
    toCode: fid,
    toName: target.name || fid,
    toProv: target.prov || "",
    status: "pending",
    at: Date.now(),
  };
  await fset(env, "frndreq", reqId, doc);
  return J({ ok: true, request: doc });
}

if (p === "/api/friends/requests") {
  const meLow = A.c.toLowerCase();
  const [inList, outList] = await Promise.all([
    fq(env, "frndreq", [["toCode", meLow], ["status", "pending"]], 100).catch(() => []),
    fq(env, "frndreq", [["fromCode", meLow], ["status", "pending"]], 100).catch(() => []),
  ]);
  const incoming = inList.filter((r) => r.status === "pending");
  const outgoing = outList.filter((r) => r.status === "pending");
  return J({ incoming, outgoing });
}

if (p === "/api/friends/respond" && req.method === "POST") {
  const meLow = A.c.toLowerCase();
  const fromCode = String(body.fromCode || "").trim().toLowerCase();
  const accept = body.accept !== false;
  const reqId = [meLow, fromCode].sort().join("_");
  const pending=await versionedDoc(env,"frndreq",reqId);
  const reqDoc=pending.value;
  if (!reqDoc || reqDoc.status!=="pending" || !sameCode(reqDoc.toCode, meLow)) return bad("طلب الصداقة غير موجود", 404);
  const _getFrnd = async (c) => {
    const low = String(c || "").toLowerCase();
    const d = await fget(env, "frnd", low).catch(() => null);
    if (d && Array.isArray(d.list)) return d;
    if (c && c !== low) {
      const alt = await fget(env, "frnd", c).catch(() => null);
      if (alt && Array.isArray(alt.list)) return alt;
    }
    return { list: [] };
  };
  if (!accept) {
    if(!await pending.save({...reqDoc,status:"rejected",respondedAt:Date.now()}))return bad("تغيّرت حالة الطلب",409);
    return J({ ok: true, status: "rejected" });
  }
  if(!await pending.save({...reqDoc,status:"accepted",respondedAt:Date.now()}))return bad("تغيّرت حالة الطلب",409);
  const [myDoc, theirDoc] = await Promise.all([_getFrnd(A.c), _getFrnd(fromCode)]);
  const myList = Array.isArray(myDoc.list) ? myDoc.list.filter((x) => !sameCode(x.code, fromCode)) : [];
  myList.unshift({ code: fromCode, name: reqDoc.fromName || fromCode, prov: reqDoc.fromProv || "", at: Date.now() });
  const theirList = Array.isArray(theirDoc.list) ? theirDoc.list.filter((x) => !sameCode(x.code, meLow)) : [];
  theirList.unshift({ code: meLow, name: reqDoc.toName || A.n || meLow, prov: reqDoc.toProv || "", at: Date.now() });
  await Promise.all([
    fset(env, "frnd", meLow, { list: myList.slice(0, 100) }),
    fset(env, "frnd", fromCode, { list: theirList.slice(0, 100) }),
  ]);
  return J({ ok: true, status: "accepted", friends: myList.slice(0, 100) });
}

if (p === "/api/friends/remove" && req.method === "POST") {
  const meLow = A.c.toLowerCase();
  const fid = String(body.code || "").trim().toLowerCase();
  const _getFrnd = async (c) => {
    const low = String(c || "").toLowerCase();
    const d = await fget(env, "frnd", low).catch(() => null);
    if (d && Array.isArray(d.list)) return d;
    if (c && c !== low) {
      const alt = await fget(env, "frnd", c).catch(() => null);
      if (alt && Array.isArray(alt.list)) return alt;
    }
    return { list: [] };
  };
  const doc = await _getFrnd(A.c);
  const list = Array.isArray(doc?.list) ? doc.list.filter((x) => !sameCode(x.code, fid)) : [];
  if(list.length===doc.list.length)return bad("الصديق غير موجود",404);
  const other=await _getFrnd(fid);
  await fcommit(env,[wSet("frnd",meLow,{list}),wSet("frnd",fid,{list:other.list.filter(x=>!sameCode(x.code,meLow))})]);
  return J({ friends: list });
}


if(p==="/api/friends/cancel"&&req.method==="POST"){
  const id=[A.c.toLowerCase(),String(body.code||"").toLowerCase()].sort().join("_");
  const doc=await versionedDoc(env,"frndreq",id);
  if(doc.value?.status!=="pending"||!sameCode(doc.value.fromCode,A.c))return bad("الطلب غير موجود",404);
  if(!await doc.save({...doc.value,status:"cancelled"}))return bad("تغيّرت حالة الطلب",409);
  return J({ok:true});
}
