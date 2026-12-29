// 6) البحث عن صديق عبر الايدي الخاص به (مع كاش دقيقتين)
if (p === "/api/challenge/find") {
  if (!ipRate("chf|" + A.c, 15, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const fid = String(url.searchParams.get("id") || "").trim().toLowerCase();
  if (!/^[a-z0-9_-]{2,40}$/.test(fid) || fid === A.c.toLowerCase()) return bad("أدخل ايدي صديق صالحاً");
  const u = await memo(
    "chf:" + fid,
    120000,
    () => fget(env, "usr", fid, ["name", "role", "locked"]).catch(() => null),
    true
  );
  if (!u || u.locked || u.role !== "student") return bad("لم يُعثر على طالب بهذا الايدي", 404);
  return J({ friend: { id: fid.toUpperCase(), name: u.name } });
}

// 7) إنشاء تحدي صديق: POST /api/challenge/create
if (p === "/api/challenge/create" && req.method === "POST") {
  if (!ipRate("chc|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const toCode = String(body.toCode || "").trim().toLowerCase();
  const quizId = String(body.quizId || "").trim();
  if (!toCode || sameCode(toCode, A.c)) return bad("لا يمكنك تحدي نفسك");
  let customQs = sanitizeChallengeQuestions(body.qs);
  if (customQs.length > 0) {
    const hasBankIds = customQs.some((q) => q.id);
    if (hasBankIds) {
      const bankAll = await memo("qbank", 300000, () => fq(env, "qbk", [], 50000), true).catch(() => []);
      const bankMap = new Map(bankAll.map((b) => [String(b.id || ""), b]));
      customQs = customQs.map((q) => {
        const b = q.id ? bankMap.get(String(q.id)) : null;
        if (!b) return q;
        return {
          ...q,
          t: String(b.t || q.t),
          opts: Array.isArray(b.opts) && b.opts.length ? b.opts : q.opts,
          ans: b.ans !== undefined ? Number(b.ans) || 0 : q.ans,
          modelAnswer: String(b.modelAnswer || q.modelAnswer || ""),
          pts: Math.max(1, Number(b.pts) || q.pts || 10),
        };
      });
    }
  }
  const hasCustomQs = customQs.length > 0;
  const [quiz, friend, me] = await Promise.all([
    hasCustomQs
      ? Promise.resolve(null)
      : fget(env, "qz", quizId)
          .catch(() => null),
    memo("chf:" + toCode, 120000, () => fget(env, "usr", toCode, ["name", "role", "locked"]).catch(() => null), true),
    memo("chf:" + A.c, 120000, () => fget(env, "usr", A.c, ["name"]).catch(() => null), true),
  ]);
  if (!friend || friend.locked || friend.role !== "student" || (!hasCustomQs && !quiz)) return bad("تعذّر إنشاء التحدي", 404);
  if (quiz && (!(await visibleQuizzes([quiz],A,env,fget,currentQuizUser)).length ||
      !(await visibleQuizzes([quiz],{r:"student",c:toCode},env,fget)).length)) return bad("غير مسموح",403);
  if (quiz && Date.now() < Number(quiz.start || 0)) return bad("لم تبدأ المسابقة بعد", 403);
  const id = genCode(12);
  const now = Date.now();
  const mins = hasCustomQs ? Math.max(3, Math.min(30, Number(body.mins) || 10)) : Math.max(1, Number(quiz.mins) || 10);
  const quizTitle = hasCustomQs
    ? (String(body.quizTitle || "تحدي مخصّص").trim().slice(0, 120) || "تحدي مخصّص")
    : quiz.title;
  const subject = hasCustomQs ? String(body.subject || "").trim().slice(0, 60) : String(quiz.subject || "").trim().slice(0, 60);
  const ch = {
    id,
    quizId: quizId || ("custom_" + id),
    quizTitle,
    ...(subject ? { subject } : {}),
    mins,
    ...(hasCustomQs ? { qs: customQs, questionCount: customQs.length } : {}),
    fromCode: A.c, fromName: me?.name || A.n || A.c,
    toCode, toName: friend.name,
    fromScore: null, fromTime: null, fromAnswered: null,
    toScore: null, toTime: null, toAnswered: null,
    winnerCode: "",
    status: "pending",
    expiresAt: now + 5 * 60000,
    roundEndsAt: null,
    forfeitedBy: "",
    at: now,
  };
  await fset(env, "chl", id, ch);
  bust("chl:" + A.c);
  bust("chl:" + toCode);
  return J({ challenge: publicChallenge(ch) });
}

// 8) قائمة تحدياتي (مع كاش 15 ثانية)
if (p === "/api/challenges") {
  const challenges = await memo("chl:" + A.c, 15000, async () => {
    const [sent, recv] = await Promise.all([
      latestChallenges(env, "fromCode", A.c),
      latestChallenges(env, "toCode", A.c),
    ]);
    const map = new Map();
    [...sent, ...recv].forEach((c) => map.set(c.id, c));
    const now = Date.now();
    const list = [...map.values()].map((c) => {
      const expAt = c.expiresAt ? Number(c.expiresAt) : (c.at ? Number(c.at) + 5 * 60000 : Infinity);
      if ((c.status === "pending" || !c.status) && c.toScore == null && !c.winnerCode && now > expAt) {
        return { ...c, status: "expired" };
      }
      if (c.roundEndsAt && now > Number(c.roundEndsAt) && !c.winnerCode) {
        if (c.fromScore != null && c.toScore == null) {
          return { ...c, status: "ended", winnerCode: c.fromCode };
        }
        if (c.toScore != null && c.fromScore == null) {
          return { ...c, status: "ended", winnerCode: c.toCode };
        }
      }
      return c;
    });
    return list.sort((a, b) => (b.at || 0) - (a.at || 0)).slice(0, 30).map(publicChallenge);
  });
  return J({ challenges });
}

// 9) تسليم نتيجة تحدي صديق وحساب الفائز: POST /api/challenge/submit
if (p === "/api/challenge/submit" && req.method === "POST") {
  if (!ipRate("chs|" + A.c, 20, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const cid = String(body.challengeId || "");
  const ch = await fget(env, "chl", cid);
  if (!ch) return bad("التحدي غير موجود", 404);
  const isFrom = sameCode(ch.fromCode, A.c);
  const isTo = sameCode(ch.toCode, A.c);
  if (!isFrom && !isTo) return bad("هذا التحدي ليس لك", 403);
  if (["forfeited", "expired", "declined", "cancelled"].includes(ch.status)) {
    return J({ score: isFrom ? (ch.fromScore ?? 0) : (ch.toScore ?? 0), challenge: publicChallenge(ch), already: true, review: [] });
  }
  if (ch.toCode === "RANDOM" || ch.status === "searching") return bad("انتظر اكتمال المطابقة أولاً",409);
  const alreadyDoneEarly = isFrom ? ch.fromScore != null : ch.toScore != null;
  if (ch.status && !["accepted", "matched", "searching", "completed", "ended"].includes(ch.status)) {
    return bad("التحدي غير متاح للتسليم", 409);
  }
  const ROUND_GRACE_MS = 30000;
  if (!alreadyDoneEarly && ch.roundEndsAt && Date.now() > Number(ch.roundEndsAt) + ROUND_GRACE_MS) {
    return bad("انتهت جولة التحدي", 410);
  }
  let q = null;
  if (Array.isArray(ch.qs) && ch.qs.length > 0) {
    q = { id: ch.quizId, title: ch.quizTitle, mins: ch.mins || 10, qs: ch.qs, ended: false };
  } else {
    q = await fget(env, "qz", ch.quizId);
  }
  if (!q || !(await visibleQuizzes([q],A,env,fget,currentQuizUser)).length) return bad("المسابقة غير موجودة", 404);
  const answers = cleanAnswers(body.answers, q.qs);
  const answeredCount = answers.filter((a) => (typeof a === "number" && a >= 0) || (typeof a === "string" && a.trim().length > 0)).length;
  const scored = scoreQuiz(q, answers);
  const score = scored.score;
  const review = (Array.isArray(ch.qs) && ch.qs.length > 0) || q.ended || Date.now() > quizEndMs(q) + 30000 ? scored.review : [];
  const alreadyDone = isFrom ? ch.fromScore != null : ch.toScore != null;
  if (alreadyDone) return J({ score: isFrom ? ch.fromScore : ch.toScore, challenge: publicChallenge(ch), already: true, review });
  const maxRoundSec = Math.max(10, Number(ch.mins || q.mins || 10)) * 60;
  const clientTimeSec = Math.max(0, Math.min(maxRoundSec, Math.floor(Number(body.timeSec) || 0)));
  const startedTs = ch.roundStartedAt || ch.startedAt;
  const serverElapsed = startedTs ? Math.max(0, Math.floor((Date.now() - Number(startedTs)) / 1000)) : 0;
  const timeSec = serverElapsed >= 5
    ? Math.max(clientTimeSec, Math.min(maxRoundSec, Math.floor(serverElapsed * 0.8)))
    : clientTimeSec;
  const patch = isFrom
    ? { fromScore: score, fromTime: timeSec, fromAnswered: answeredCount }
    : { toScore: score, toTime: timeSec, toAnswered: answeredCount };
  // بوابة idempotency ذرية لكل طرف تمنع تسليمين متزامنين لنفس التحدي.
  try {
    await fcommit(env, [
      (root) => ({
        update: { name: root + "chsub/" + eid(cid + "_" + A.c), fields: encF({ challengeId: cid, user: A.c, at: Date.now() }) },
        currentDocument: { exists: false },
      }),
      (root) => ({
        update: { name: root + "chl/" + eid(cid), fields: encF(patch) },
        updateMask: { fieldPaths: Object.keys(patch) },
      }),
    ]);
  } catch (e) {
    if (/409|ALREADY_EXISTS|FAILED_PRECONDITION/i.test(String(e?.message || e))) {
      return J({ score: isFrom ? ch.fromScore : ch.toScore, challenge: publicChallenge(ch), already: true, review: [] });
    }
    throw e;
  }
  const merged = (await fget(env, "chl", cid).catch(() => null)) || { ...ch, ...patch };
  if (merged.fromScore != null && merged.toScore != null && !merged.winnerCode) {
    const fAns = Number(merged.fromAnswered || 0);
    const tAns = Number(merged.toAnswered || 0);
    if (Number(merged.fromScore) > Number(merged.toScore)) merged.winnerCode = merged.fromCode;
    else if (Number(merged.toScore) > Number(merged.fromScore)) merged.winnerCode = merged.toCode;
    else if (fAns > tAns) merged.winnerCode = merged.fromCode;
    else if (tAns > fAns) merged.winnerCode = merged.toCode;
    else if (merged.fromTime < merged.toTime) merged.winnerCode = merged.fromCode;
    else if (merged.toTime < merged.fromTime) merged.winnerCode = merged.toCode;
    else merged.winnerCode = "DRAW";
    merged.status = "completed";
    await fupd(env, "chl", cid, { winnerCode: merged.winnerCode, status: "completed" });
  } else if (!merged.winnerCode && merged.roundEndsAt && Date.now() >= Number(merged.roundEndsAt)) {
    merged.winnerCode = isFrom ? merged.fromCode : merged.toCode;
    merged.status = "ended";
    await fupd(env, "chl", cid, { winnerCode: merged.winnerCode, status: "ended" });
  }
  bust("chl:" + ch.fromCode);
  bust("chl:" + ch.toCode);
  await recordRound(env,A,answers.filter(x=>x!==-1&&x!=="").length,scored.review.filter(x=>x.ok).length,score);
    return J({ score, challenge: publicChallenge(merged), review });
}

// 10) التحدي العشوائي (مطابقة فورية مع خصم من محافظات العراق أو انتظار 5 دقائق): POST /api/challenge/random
if (p === "/api/challenge/random" && req.method === "POST") {
  if (!ipRate("chr|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const quizId = String(body.quizId || "").trim();
  const customQs = sanitizeChallengeQuestions(body.qs);
  const hasCustomQs = customQs.length > 0;
  let quiz = null;
  if (!hasCustomQs) {
    quiz = await fget(env, "qz", quizId);
    if (!quiz || !(await visibleQuizzes([quiz],A,env,fget,currentQuizUser)).length) return bad("المسابقة غير موجودة", 404);
    if (Date.now() < Number(quiz.start || 0)) return bad("لم تبدأ المسابقة بعد", 403);
    if (quiz.ended || Date.now()>quizEndMs(quiz)) return bad("انتهت المسابقة",410);
  }
  const isCustomRandom = hasCustomQs || quizId.startsWith("custom");
  const lockKey = "rnd:" + (isCustomRandom ? "custom" : quizId);
  if (QLOCK.has(lockKey)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add(lockKey);
  try {
    const now = Date.now();
    const matchQuizId = quizId || (hasCustomQs ? "custom_random" : "");
    let openList = await fq(env, "chl", [["quizId", matchQuizId], ["toCode", "RANDOM"]]);
    if (isCustomRandom) {
      const hasOtherCandidate = openList.some((cand) => {
        if (sameCode(cand.fromCode, A.c)) return false;
        const expAt = cand.expiresAt ? Number(cand.expiresAt) : (cand.at ? Number(cand.at) + 5 * 60000 : Infinity);
        return now <= expAt;
      });
      if (!hasOtherCandidate) {
        const allRandom = await fq(env, "chl", [["toCode", "RANDOM"]]);
        const customPool = allRandom.filter((cand) =>
          String(cand.quizId || "").startsWith("custom") || (Array.isArray(cand.qs) && cand.qs.length > 0)
        );
        const seenIds = new Set(openList.map((c) => c.id));
        for (const c of customPool) {
          if (!seenIds.has(c.id)) openList.push(c);
        }
      }
    }
    const me = await memo("chf:" + A.c, 120000, () => fget(env, "usr", A.c, ["name", "prov"]).catch(() => null), true);
    const myName = me?.name || A.n || A.c;
    const myProv = String(body.prov || me?.prov || "العراق").slice(0, 40);
    for (const cand of openList) {
      if (sameCode(cand.fromCode, A.c)) continue;
      const expAt = cand.expiresAt ? Number(cand.expiresAt) : (cand.at ? Number(cand.at) + 5 * 60000 : Infinity);
      if (now > expAt) continue;
      const slot=await versionedDoc(env,"chl",cand.id);
      const fresh=slot.value;
      if (!fresh || fresh.toCode !== "RANDOM" || (fresh.status && fresh.status!=="searching") ||
          sameCode(fresh.fromCode,A.c) || (fresh.expiresAt && Date.now()>Number(fresh.expiresAt))) continue;
      const mins = Math.max(3, Math.min(30, Number(fresh.mins) || 10));
      const roundEndsAt = now + mins * 60000;
      const updated = { ...fresh, toCode: A.c, toName: myName, toProv: myProv, status: "matched", startedAt: now, roundEndsAt };
      // Workers do not share QLOCK. Only one can commit this invitation version.
      if (!await slot.save(updated)) continue;
      bust("chl:" + fresh.fromCode);
      bust("chl:" + A.c);
      return J({ matched: true, challenge: publicChallenge(updated) });
    }
    const mine = openList.find((c) => sameCode(c.fromCode, A.c) && now <= (c.expiresAt ? Number(c.expiresAt) : (c.at ? Number(c.at) + 5 * 60000 : Infinity)));
    if (mine) return J({ matched: false, challenge: publicChallenge(mine) });
    const id = genCode(12);
    const mins = hasCustomQs ? Math.max(3, Math.min(30, Number(body.mins) || 10)) : Math.max(1, Number(quiz.mins) || 10);
    const quizTitle = hasCustomQs
      ? (String(body.quizTitle || "تحدي مخصّص").trim().slice(0, 120) || "تحدي مخصّص")
      : quiz.title;
    const subject = hasCustomQs ? String(body.subject || "").trim().slice(0, 60) : String(quiz.subject || "").trim().slice(0, 60);
    const ch = {
      id, quizId: matchQuizId, quizTitle,
      ...(subject ? { subject } : {}),
      mins,
      ...(hasCustomQs ? { qs: customQs, questionCount: customQs.length } : {}),
      fromCode: A.c, fromName: myName, fromProv: myProv,
      toCode: "RANDOM", toName: "متسابق من محافظات العراق", toProv: "",
      status: "searching", expiresAt: now + 5 * 60000,
      fromScore: null, fromTime: null, toScore: null, toTime: null,
      winnerCode: "", at: now,
    };
    await fset(env, "chl", id, ch);
    bust("chl:" + A.c);
    return J({ matched: false, challenge: publicChallenge(ch) });
  } finally {
    QLOCK.delete(lockKey);
  }
}

