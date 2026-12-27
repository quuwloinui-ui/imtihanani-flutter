// 16) حالة البحث العشوائي وإلغاؤه بعد 5 دقائق
if (p === "/api/challenge/status") {
  const id = String(url.searchParams.get("id") || "").trim();
  const ch = await fget(env, "chl", id).catch(() => null);
  if (!ch) return bad("التحدي غير موجود", 404);
  if (!sameCode(ch.fromCode, A.c) && !sameCode(ch.toCode, A.c) && !MGR.includes(A.r)) {
    return bad("غير مصرح", 403);
  }
  const now = Date.now();
  const expired = ch.toCode === "RANDOM" && now > Number(ch.expiresAt || (Number(ch.at || 0) + 5 * 60000));
  const pub = publicChallenge(ch);
  const revealBoth = Boolean(ch.winnerCode) || (ch.fromScore != null && ch.toScore != null) || ["completed", "ended", "forfeited"].includes(ch.status);
  const challenge = {
    id: ch.id || id,
    status: ch.status || "pending",
    fromCode: ch.fromCode,
    fromName: ch.fromName || "",
    toCode: ch.toCode,
    toName: ch.toName || "",
    title: ch.title || ch.quizTitle || "",
    quizTitle: ch.quizTitle || ch.title || "",
    subject: ch.subject || "",
    mins: ch.mins || 10,
    quizId: ch.quizId || "",
    ...(Array.isArray(pub.qs) ? { qs: pub.qs, questionCount: pub.qs.length } : {}),
    at: ch.at || null,
    expiresAt: ch.expiresAt || null,
    startedAt: ch.startedAt || null,
    roundEndsAt: ch.roundEndsAt || null,
    fromScore: (revealBoth || sameCode(ch.fromCode, A.c)) ? (ch.fromScore ?? null) : null,
    fromTime: (revealBoth || sameCode(ch.fromCode, A.c)) ? (ch.fromTime ?? null) : null,
    toScore: (revealBoth || sameCode(ch.toCode, A.c)) ? (ch.toScore ?? null) : null,
    toTime: (revealBoth || sameCode(ch.toCode, A.c)) ? (ch.toTime ?? null) : null,
    forfeitedBy: ch.forfeitedBy || "",
    winnerCode: ch.winnerCode || null,
  };
  return J({ challenge, matched: ch.toCode !== "RANDOM", expired });
}

if (p === "/api/challenge/cancel" && req.method === "POST") {
  const id = String(body.id || "").trim();
  const ch = await fget(env, "chl", id).catch(() => null);
  if (ch && sameCode(ch.fromCode, A.c)) {
    if (ch.toCode === "RANDOM") {
      await fupd(env, "chl", id, { toCode: "CANCELLED", status: "cancelled" });
      bust("chl:" + A.c);
    } else if (!ch.status || ch.status === "pending") {
      await fupd(env, "chl", id, { status: "cancelled" });
      bust("chl:" + A.c);
      if (ch.toCode) bust("chl:" + ch.toCode);
    }
  }
  return J({ ok: true });
}

// 17) قبول أو رفض تحدي الصديق (ينلغي تلقائياً بعد 5 دقائق إذا لم يوافق الطرف المقابل)
if (p === "/api/challenge/respond" && req.method === "POST") {
  const id = String(body.challengeId || "").trim();
  const accept = body.accept !== false;
  const ch = await fget(env, "chl", id).catch(() => null);
  if (!ch || !sameCode(ch.toCode, A.c)) return bad("التحدي غير موجود", 404);
  const now = Date.now();
  const expAt = ch.expiresAt ? Number(ch.expiresAt) : (ch.at ? Number(ch.at) + 5 * 60000 : Infinity);
  if (ch.status === "expired" || now > expAt) {
    await fupd(env, "chl", id, { status: "expired" });
    bust("chl:" + ch.fromCode);
    bust("chl:" + ch.toCode);
    return bad("انتهت مهلة التحدي (5 دقائق) ولم يعد متاحاً", 410);
  }
  if (ch.status && ch.status !== "pending") {
    return bad("تمت الاستجابة لهذا التحدي مسبقاً", 409);
  }
  const status = accept ? "accepted" : "declined";
  const mins = Math.max(3, Math.min(30, Number(ch.mins) || 10));
  const patch = accept
    ? { status, startedAt: now, roundEndsAt: now + mins * 60000 }
    : { status };
  await fupd(env, "chl", id, patch);
  bust("chl:" + ch.fromCode);
  bust("chl:" + ch.toCode);
  return J({ ok: true, status, challenge: publicChallenge({ ...ch, ...patch }) });
}

// 17b) الخروج من الجولة: تُلغى الجولة ويُعتبر الطرف الآخر فائزاً فوراً: POST /api/challenge/forfeit
if (p === "/api/challenge/forfeit" && req.method === "POST") {
  const id = String(body.challengeId || "").trim();
  const ch = await fget(env, "chl", id).catch(() => null);
  if (!ch) return bad("التحدي غير موجود", 404);
  const isFrom = sameCode(ch.fromCode, A.c);
  const isTo = sameCode(ch.toCode, A.c);
  if (!isFrom && !isTo) return bad("هذا التحدي ليس لك", 403);
  if (ch.winnerCode) return J({ ok: true, challenge: publicChallenge(ch) });
  if (ch.toCode === "RANDOM") {
    const patch = { status: "cancelled", toCode: "CANCELLED", winnerCode: "" };
    await fupd(env, "chl", id, patch);
    bust("chl:" + ch.fromCode);
    return J({ ok: true, challenge: publicChallenge({ ...ch, ...patch }) });
  }
  const winnerCode = isFrom ? ch.toCode : ch.fromCode;
  const patch = {
    status: "forfeited",
    forfeitedBy: A.c,
    winnerCode,
  };
  await fupd(env, "chl", id, patch);
  bust("chl:" + ch.fromCode);
  bust("chl:" + ch.toCode);
  return J({ ok: true, challenge: publicChallenge({ ...ch, ...patch }) });
}

