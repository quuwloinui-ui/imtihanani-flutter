// 2) قائمة المسابقات / الامتحانات الأونلاين (قراءة واحدة مشتركة + استعلام واحد لدرجات الطالب)
if (p === "/api/quizzes") {
  // One tournament may be needed by a pending duel or a newly opened round.
  if (url.searchParams.has("detail")) {
    const id = url.searchParams.get("detail") || "";
    if (!/^[a-zA-Z0-9_-]{1,128}$/.test(id)) return bad("معرّف غير صالح",400);
    const q = await fget(env,"qz",id);
    if (!q || !(await visibleQuizzes([q],A,env,fget,currentQuizUser)).length) return bad("غير موجود",404);
    return J({ quizzes: [publicQuiz(q,Date.now(),MGR.includes(A.r),null,true)] });
  }
  const [list, mySubs] = await Promise.all([
    memo("qzList",0,()=>fq(env,"qz",[])),
    memo("qzm:" + A.c, 30000, () => fq(env, "qzs", [["code", A.c]])),
  ]);
  const scoreMap = new Map(mySubs.map((s) => [s.quiz, s.score]));
  const isMgr = MGR.includes(A.r);
  const now = Date.now();
  const permitted = await visibleQuizzes(list,A,env,fget,currentQuizUser);
  const quizzes = permitted.map((q) => publicQuiz(q, now, isMgr, scoreMap.has(q.id) ? scoreMap.get(q.id) : null));
  return J({ quizzes });
}

// 3) إنشاء مسابقة أونلاين (للإدارة والمدرس): POST /api/quiz
if (p === "/api/quiz" && req.method === "POST" && MGR.includes(A.r)) {
  const id = genCode(10);
  if (body.gids !== undefined && (!Array.isArray(body.gids) || body.gids.some(g => typeof g !== "string" || !g.trim()))) return bad("مجموعات غير صالحة");
  if (A.r==="teacher" || A.r==="group_admin") {
    const allowed = await myGroupIds(env,A);
    if (!body.gids?.length || !body.gids.every(g=>allowed.includes(g))) return bad("اختر مجموعاتك فقط",403);
  }
  const quiz = {
    id, gids: Array.isArray(body.gids) ? body.gids : [],
    title: String(body.title || "").trim().slice(0,120),
    start: Number(body.start) || Date.now(),
    mins: Math.min(1440,Math.max(1, Number(body.mins) || 15)),
    ended: false,
    qs: sanitizeChallengeQuestions(body.qs),
    by: A.c,
  };
  if(!quiz.qs.length||quiz.qs.length!==body.qs.length)return bad("راجع طول الأسئلة والأجوبة الكتابية أو عدد الأسئلة");
  await fset(env, "qz", id, quiz);
  bust("quizzes"); bust("qzList");
  return J({ quiz });
}

// 4) تسليم إجابات الامتحان الأونلاين وحساب النقاط: POST /api/quiz/submit
if (p === "/api/quiz/submit" && req.method === "POST") {
  if (!ipRate("qs|" + A.c, 20, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const id = String(body.id || "");
  const q = await fget(env, "qz", id);
  if (!q || !(await visibleQuizzes([q],A,env,fget,currentQuizUser)).length) return bad("المسابقة غير موجودة", 404);
  const now = Date.now();
  if (q.ended) return bad("انتهت هذه المسابقة", 403);
  if (now < Number(q.start || 0)) return bad("لم تبدأ المسابقة بعد", 403);
  if (now > quizEndMs(q) + 30000) return bad("انتهى وقت المسابقة", 403);
  const answers = cleanAnswers(body.answers, q.qs);
  const { score, review } = scoreQuiz(q, answers);
  const timeSec = Math.max(0, Math.min(Math.max(1, Number(q.mins) || 15) * 60, Math.floor(Number(body.timeSec) || 0)));
  const key = id + "_" + A.c;
  // إنشاء ذري: المحاولة الأولى فقط تُحتسب ولا يمكن إعادة التسليم
  const created = await fcreate(env, "qzs", key, { quiz: id, code: A.c, name: A.n || A.c, score, timeSec, at: now });
  if (!created) {
    const prev = await fget(env, "qzs", key).catch(() => null);
    if (!prev || prev.code !== A.c || prev.quiz !== id) return bad("تعذر التحقق من التسليم",409);
    return J({ score: prev.score, already: true, review: [] });
  }
  bust("qzm:" + A.c);
  bust("qzb:" + id);
  await recordRound(env,A,answers.filter(x=>x!==-1&&x!=="").length,review.filter(x=>x.ok).length,score);
    return J({ score, review });
}

// 5) لوحة الفائزين والمتصدرين (كاش مشترك 20 ثانية لسرعة فائقة واستهلاك قراءة واحدة فقط)
if (p === "/api/quiz/leaderboard") {
  const id = String(url.searchParams.get("id") || "");
  const quiz = await fget(env,"qz",id);
  if (!quiz || !(await visibleQuizzes([quiz],A,env,fget,currentQuizUser)).length) return bad("غير موجود",404);
  const sorted = await memo("qzb:" + id, 20000, async () => {
    const all = await fq(env, "qzs", [["quiz", id]]);
    all.sort((a, b) => (b.score - a.score) || (a.timeSec - b.timeSec));
    return all.slice(0, 100);
  }, true);
  const rows = sorted.map((r, i) => ({
    rank: i + 1,
    name: r.name,
    score: r.score,
    timeSec: r.timeSec,
    me: r.code === A.c,
  }));
  return J({ rows });
}

