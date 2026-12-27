// ============================================================================
// 2) تحدي الـ 100 ثانية — البقاء للتركيز (Ministerial Blitz)
// ============================================================================

if (p === "/api/blitz/start" && req.method === "POST") {
  if (!ipRate("bls|" + A.c, 20, 60000)) return bad("طلبات كثيرة", 429);
  const subject = String(body.subject || "شامل وزاري").trim().slice(0, 60);
  const pool = await _getCurriculumTrapPool(env, subject);
  if(!pool.length)return bad("لا أسئلة لهذه المادة");
  const recent=(await fget(env,"recent",A.c))?.ids||[];
  const priority=q=>recent.includes(q.id)?recent.length-recent.indexOf(q.id):0;
  const qs=shuffleIds(pool).sort((x,y)=>priority(x)-priority(y)).slice(0,30);
  await fset(env,"recent",A.c,{ids:[...new Set([qs[0].id,...recent])].slice(0,60)});
  const now = Date.now();
  const id = "blz-" + genCode(8).toLowerCase();
  const u = await fget(env, "usr", A.c, ["name", "prov"]).catch(() => null);
  const session = {
    id,
    code: A.c,
    name: String(u?.name || A.n || A.c).slice(0, 60),
    prov: String(u?.prov || "العراق").slice(0, 40),
    subject,
    startsAt: now,
    endsAt: now + 100000,
    score: 0,
    streak: 0,
    maxStreak: 0,
    correctCount: 0,
    wrongCount: 0,
    idx: 0,
    finished: false,
    qs,
  };
  await fset(env, "blitz", id, session);
  const firstQ = qs[0] ? {
    id: qs[0].id,
    type: qs[0].type || "mcq",
    kind: qs[0].kind || qs[0].type || "mcq",
    subject: qs[0].subject || "",
    t: qs[0].t,
    opts: qs[0].opts || [],
  } : null;
  return J({
    sessionId: id,
    startsAt: session.startsAt,
    endsAt: session.endsAt,
    timeLeftMs: 100000,
    score: 0,
    streak: 0,
    multiplier: 1,
    question: firstQ,
  });
}

if (p === "/api/blitz/answer" && req.method === "POST") {
  if (!ipRate("bla|" + A.c, 90, 60000)) return bad("طلبات كثيرة", 429);
  const sessionId = String(body.sessionId || "").trim();
  const questionId = String(body.questionId || "").trim();
  const answer = body.answer;
  if (!sessionId || !questionId) return bad("معرف الجلسة والسؤال مطلوبان");

  const lk = "bla:" + sessionId;
  if (QLOCK.has(lk)) return bad("حاول مرة أخرى بعد لحظة", 429);
  QLOCK.add(lk);
  try {
  const snapshot=await versionedDoc(env,"blitz",sessionId);
  const session=snapshot.value;
  if (!session) return bad("الجلسة غير موجودة", 404);
  if (!sameCode(session.code, A.c)) return bad("غير مصرح", 403);

  const now = Date.now();
  if (session.finished || now >= Number(session.endsAt || 0)) {
    session.finished = true;
    if(!await snapshot.save(session))return bad("أُرسلت الإجابة مسبقاً",409);
    return J({
      finished: true,
      timeLeftMs: 0,
      score: session.score,
      streak: session.streak,
      maxStreak: session.maxStreak,
      correctCount: session.correctCount,
      wrongCount: session.wrongCount,
      nextQuestion: null,
    });
  }

  const qs = Array.isArray(session.qs) ? session.qs : [];
  const cur = qs[Number(session.idx || 0)];
    const q = cur && cur.id === questionId ? cur : null; // السؤال الحالي فقط: يمنع تكرار سؤال لرفع النقاط
  if (!q) return bad("السؤال غير موجود", 404);

  const grade = gradeTournamentQuestion(q, answer);
  const deltaPoints=grade.correct?5:-5;
  session.score+=deltaPoints;
  session.streak=grade.correct?session.streak+1:0;
  session.maxStreak=Math.max(session.streak,session.maxStreak);
  if(grade.correct)session.correctCount++;else session.wrongCount++;

  session.idx = (Number(session.idx || 0) + 1) % Math.max(1, qs.length);
  const timeLeftMs = Math.max(0, Number(session.endsAt) - now);
  if (timeLeftMs === 0) session.finished = true;
  if(!await snapshot.save(session))return bad("أُرسلت الإجابة مسبقاً",409);

  await recordRound(env,A,1,+grade.correct,deltaPoints);
    // تحديث سجل أفضل رقم للاعب في لوحة الشرف
  const lbKey = String(A.c || "").trim().toLowerCase();
  for(let i=0;i<5;i++) {
    const best=await versionedDoc(env,"blitz_lb_"+seasonKeys(now).month,lbKey);
    if(best.value && Number(best.value.score)>=session.score) break;
    if(await best.save({code:lbKey,name:session.name,prov:session.prov,
        score:session.score,maxStreak:session.maxStreak,updatedAt:now})) break;
  }

  const nq = !session.finished && qs[session.idx] ? {
    id: qs[session.idx].id,
    type: qs[session.idx].type || "mcq",
    kind: qs[session.idx].kind || qs[session.idx].type || "mcq",
    subject: qs[session.idx].subject || "",
    t: qs[session.idx].t,
    opts: qs[session.idx].opts || [],
  } : null;

  if(nq){
    const ids=(await fget(env,"recent",A.c))?.ids||[];
    await fset(env,"recent",A.c,{ids:[...new Set([nq.id,...ids])].slice(0,60)});
  }
  return J({
    correct: grade.correct,
    half: !!grade.half,
    deltaPoints,
    finished: session.finished,
    timeLeftMs,
    score: session.score,
    streak: session.streak,
    maxStreak: session.maxStreak,
    
    correctCount: session.correctCount,
    wrongCount: session.wrongCount,
    exp: q.exp || "",
    nextQuestion: nq,
  });
  } finally { QLOCK.delete(lk); }
}

if (p === "/api/blitz/leaderboard" && req.method === "GET") {
  const rows = await seasonTop(env,"blitz_lb_"+seasonKeys().month,"score",-100000).catch(() => []);
  rows.sort((a, b) => Number(b.score || 0) - Number(a.score || 0));
  return J({
    leaderboard: rows.slice(0, 20).map((r) => ({
      name: r.name,
      prov: r.prov || "العراق",
      score: Number(r.score || 0),
      maxStreak: Number(r.maxStreak || 0),
    })),
  });
}

