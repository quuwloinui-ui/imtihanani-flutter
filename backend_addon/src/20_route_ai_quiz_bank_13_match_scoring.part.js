async function _getCurriculumTrapPool(env, subjectFilter = "",chapter="") {
  const bankItems = await fq(env, "bank", []).catch(() => []);
  const sanitizedBank = sanitizeRoyaleQuestions(
    bankItems.map((b) => ({
      id: b.id,type:b.type,modelAnswer:b.modelAnswer,
      subject: b.subject || "",
      ch: b.ch || "",
      t: b.t || b.q || "",
      opts: b.opts || [],
      ans: Number(b.ans),
      exp: b.exp || "",
    }))
  );
  const pool = [...sanitizedBank, ...defaultRoyaleQuestions(),...await curriculumPool(env,req,subjectFilter,chapter)];
  const seen = new Set();
  const unique = [];
  for (const q of pool) {
    if (!q || !q.id || seen.has(q.id)) continue;
    if (subjectFilter && subjectFilter !== "شامل وزاري" && q.subject!==subjectFilter) {
      continue;
    }
    seen.add(q.id);
    unique.push(q);
  }
  return unique;
}

if (p === "/api/tournament/trap-candidates" && req.method === "GET") {
  const tournamentId = String(url.searchParams.get("tournamentId") || "").trim();
  const trn = tournamentId ? await fget(env, "trn", tournamentId).catch(() => null) : null;
  const subj = String(url.searchParams.get("subject") || trn?.subject || "").trim();
  const pool = await _getCurriculumTrapPool(env, subj);
  return J({
    candidates: pool.slice(0, 20).map((q) => ({
      id: q.id,
      subject: q.subject || "شامل وزاري",
      ch: q.ch || "",
      t: q.t,
      opts: q.opts,
    })),
  });
}

if (p === "/api/tournament/set-trap" && req.method === "POST") {
  const tournamentId = String(body.tournamentId || "").trim();
  const questionId = String(body.questionId || "").trim();
  if (!tournamentId || !questionId) {
    return bad("يجب اختيار سؤال الفخ من بنك أسئلة المنهج حصراً");
  }
  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  const stage = trn.stage;
  if (!["round32", "round16", "quarter", "semi", "final"].includes(stage)) {
    return bad("زرع الفخاخ متاح في الأدوار الإقصائية فقط", 409);
  }

  const teams = Array.isArray(trn.teams) ? trn.teams : [];
  const myTeam = teams.find((t) =>
    Array.isArray(t.members) && t.members.some((m) => sameCode(m.code, A.c))
  );
  if (!myTeam) return bad("لست مسجلاً في هذه البطولة", 403);
  if (myTeam.eliminated) return bad("تم إقصاء فريقك", 403);

  const matches = Array.isArray(trn.bracket?.[stage]) ? trn.bracket[stage] : [];
  const match = matches.find((m) => m.teamAId === myTeam.id || m.teamBId === myTeam.id);
  if (!match) return bad("لا توجد مباراة لفريقك في هذا الدور", 404);

  // التحقق الصارم أن السؤال من المنهج حصرياً (لا يُقبل أي نص مخصص)
  const pool = await _getCurriculumTrapPool(env, "");
  const pickedQ = pool.find((q) => q.id === questionId);
  if (!pickedQ) {
    return bad("السؤال المختار غير موجود في المنهج المعتمد", 400);
  }

  const trapPayload = {
    id: "trap_" + pickedQ.id,
    sourceId: pickedQ.id,
    subject: pickedQ.subject || "",
    ch: pickedQ.ch || "",
    t: pickedQ.t,
    opts: pickedQ.opts,
    ans: pickedQ.ans,
    fromTeam: myTeam.name,
  };

  if (match.teamAId === myTeam.id) {
    if (match.trapForB) return bad("تم زرع فخ لخصمك في هذه المباراة مسبقاً", 409);
    match.trapForB = trapPayload;
  } else {
    if (match.trapForA) return bad("تم زرع فخ لخصمك في هذه المباراة مسبقاً", 409);
    match.trapForA = trapPayload;
  }

  await fset(env, "trn", trn.id, trn);
  return J({ trapSet: true, tournament: publicTournamentView(trn, A.c, A.r) });
}

if (p === "/api/tournament/submit-match" && req.method === "POST") {
  if (!ipRate("trs|" + A.c, 20, 60000)) return bad("طلبات كثيرة", 429);
  const tournamentId = String(body.tournamentId || "").trim();
  const answers = body.answers && typeof body.answers === "object" ? body.answers : {};
  if (!tournamentId) return bad("معرف البطولة مطلوب");

  const lockKey = "trs:" + tournamentId;
  if (QLOCK.has(lockKey)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add(lockKey);
  try {
    const trn = await fget(env, "trn", tournamentId).catch(() => null);
    if (!trn) return bad("البطولة غير موجودة", 404);
    const stage = trn.stage;
    if (!["groups", "round32", "round16", "quarter", "semi", "final"].includes(stage)) {
      return bad("لا يوجد دور نشط للتسليم حالياً", 409);
    }

    const teams = Array.isArray(trn.teams) ? trn.teams : [];
    const myTeam = teams.find((t) =>
      Array.isArray(t.members) && t.members.some((m) => sameCode(m.code, A.c))
    );
    if (!myTeam) return bad("لست مسجلاً في هذه البطولة", 403);
    if (myTeam.eliminated) return bad("تم إقصاء فريقك في دور سابق", 403);

    const qLimit = Math.max(1, Math.min(30, Number(trn.questionsPerRound) || 15));
    const qs = (Array.isArray(trn.qs) ? trn.qs : []).slice(0, qLimit);
    let score = 0;
    for (const q of qs) {
      const tp = String(q.type || "mcq");
      if (tp === "written" || tp === "fill") {
        const stu = normArSimple(answers[q.id]);
        const target = normArSimple(q.modelAnswer || q.exp || "");
        if (!stu || !target) continue;
        if (stu === target || (target.includes(stu) && stu.length >= Math.max(3, target.length * 0.6))) {
          score += 100;
        } else {
          const words = target.split(" ").filter((w) => w.length > 2);
          const hit = words.filter((w) => stu.includes(w)).length;
          const ratio = words.length ? hit / words.length : 0;
          if (ratio >= 0.65) score += 100;
          else if (ratio >= 0.35) score += 50;
        }
      } else {
        const picked = Number(answers[q.id]);
        if (Number.isInteger(picked) && picked === Number(q.ans)) {
          score += 100;
        }
      }
    }
    if (stage !== "groups") {
      const stMatches = Array.isArray(trn.bracket?.[stage]) ? trn.bracket[stage] : [];
      const curM = stMatches.find((m) => m.teamAId === myTeam.id || m.teamBId === myTeam.id);
      const incomingTrap = curM ? (curM.teamAId === myTeam.id ? curM.trapForA : curM.trapForB) : null;
      if (incomingTrap && incomingTrap.id) {
        const pickedTrap = Number(answers[incomingTrap.id]);
        if (Number.isInteger(pickedTrap) && pickedTrap === Number(incomingTrap.ans)) {
          score += 100;
        }
      }
    }

    // تسجيل اللاعبين الحاضرين والغائبين في الفريق (يلعب الفريق بدون الغائب)
    const callerMember = myTeam.members.find((m) => sameCode(m.code, A.c));
    const playedName = callerMember ? callerMember.name : A.n;
    const absentNames = (myTeam.members || [])
      .filter((m) => !sameCode(m.code, A.c))
      .map((m) => m.name);

    // تتبع نجم الجولة (Round MVP) حسب أعلى درجة ثم الأسرع تسليماً
    const nowTs = Date.now();
    trn.roundMvps = trn.roundMvps || {};
    const curMvp = trn.roundMvps[stage];
    if (!curMvp || score > Number(curMvp.score || 0) || (score === Number(curMvp.score || 0) && nowTs < Number(curMvp.submittedAt || Infinity))) {
      trn.roundMvps[stage] = {
        code: A.c,
        name: playedName,
        teamName: myTeam.name,
        prov: myTeam.prov || "العراق",
        score,
        submittedAt: nowTs,
      };
    }

    if (stage === "groups") {
      myTeam.groupPoints = Number(myTeam.groupPoints || 0) + score;
    } else {
      const matches = Array.isArray(trn.bracket?.[stage]) ? trn.bracket[stage] : [];
      const match = matches.find((m) => m.teamAId === myTeam.id || m.teamBId === myTeam.id);
      if (!match) return bad("لا توجد مباراة مخصصة لفريقك في هذا الدور", 404);

      if (match.teamAId === myTeam.id) {
        if (match.submittedA) return bad("تم تسليم نتيجة فريقك لهذه المباراة مسبقاً", 409);
        match.scoreA = score;
        match.submittedA = true;
        match.playedByA = [playedName];
        match.absentA = absentNames;
      } else {
        if (match.submittedB) return bad("تم تسليم نتيجة فريقك لهذه المباراة مسبقاً", 409);
        match.scoreB = score;
        match.submittedB = true;
        match.playedByB = [playedName];
        match.absentB = absentNames;
      }

      if ((match.submittedA && match.submittedB) || !match.teamBId || !match.teamAId) {
        const sA = Number(match.scoreA ?? -1);
        const sB = Number(match.scoreB ?? -1);
        let winId = sA >= sB ? match.teamAId : match.teamBId;
        if (sA === sB && match.teamAId && match.teamBId) {
          winId = Math.random() < 0.5 ? match.teamAId : match.teamBId;
        }
        const loseId = winId === match.teamAId ? match.teamBId : match.teamAId;
        match.winnerId = winId;
        match.loserId = loseId || null;
        match.status = "completed";
        const winPlayerName = winId === match.teamAId ? (match.playedByA?.[0] || "") : (match.playedByB?.[0] || "");
        const winScore = winId === match.teamAId ? sA : sB;
        if (winPlayerName) {
          match.mvp = { name: winPlayerName, score: winScore };
        }

        const winTeam = teams.find((t) => t.id === winId);
        const loseTeam = loseId ? teams.find((t) => t.id === loseId) : null;
        if (loseTeam) {
          loseTeam.eliminated = true;
          loseTeam.eliminatedInStage = stage;
          loseTeam.defeatedBy = winTeam ? winTeam.name : "";
        }
        if (stage === "final" && winTeam) {
          trn.championTeamId = winTeam.id;
          trn.stage = "finished";
          if (trn.stageSchedule?.final) trn.stageSchedule.final.status = "completed";
        }
      }
    }

    await fset(env, "trn", trn.id, trn);
    await recordRound(env,A,qs.filter(x=>answers[x.id]!=null).length,qs.filter(x=>gradeTournamentQuestion(x,answers[x.id]).correct).length,score);
    return J({ score, playedBy: playedName, absentMembers: absentNames, tournament: publicTournamentView(trn, A.c, A.r) });
  } finally {
    QLOCK.delete(lockKey);
  }
}

