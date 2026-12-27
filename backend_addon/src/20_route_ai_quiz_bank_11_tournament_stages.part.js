async function _activateTournamentStage(env, trn, stage, startsAt, durationMins, actorCode, notifyFlag) {
  const now = Date.now();
  trn.stageSchedule = trn.stageSchedule || {};
  for (const s of ["groups", "round32", "round16", "quarter", "semi", "final"]) {
    if (trn.stageSchedule[s] && trn.stageSchedule[s].status === "active" && s !== stage) {
      trn.stageSchedule[s].status = "completed";
    }
  }
  trn.stageSchedule[stage] = {
    startsAt,
    durationMins,
    status: "active",
    setBy: actorCode,
    updatedAt: now,
  };

  const teams = Array.isArray(trn.teams) ? trn.teams : [];
  trn.bracket = trn.bracket || { groups: [], round32: [], round16: [], quarter: [], semi: [], final: [] };

  const aliveSorted = teams
    .filter((t) => !t.eliminated)
    .sort((a, b) => Number(b.groupPoints || 0) - Number(a.groupPoints || 0));

  const markNonQualifiers = (qualifiedIds, fromStage) => {
    const qSet = new Set(qualifiedIds);
    for (const t of teams) {
      if (!qSet.has(t.id) && !t.eliminated) {
        t.eliminated = true;
        t.eliminatedInStage = fromStage;
        t.defeatedBy = "لم يتأهل من " + (fromStage === "groups" ? "المجموعات" : fromStage);
      }
    }
  };

  const getGovQualifiersDrawn = (limit) => {
    const qPerGov = Math.max(1, Number(trn.qualifiersPerGov || 1));
    const grpList = Array.isArray(trn.bracket.groups) ? trn.bracket.groups : [];
    const teamMap = Object.fromEntries(teams.map((t) => [t.id, t]));
    const picked = [];
    for (const g of grpList) {
      const gTeams = (g.teamIds || [])
        .map((id) => teamMap[id])
        .filter((t) => t && !t.eliminated)
        .sort((a, b) => Number(b.groupPoints || 0) - Number(a.groupPoints || 0));
      for (const t of gTeams.slice(0, qPerGov)) {
        picked.push(t.id);
      }
    }
    const drawn = shuffleIds(picked).slice(0, limit);
    trn.drawDone = true;
    trn.drawLog = [];
    for (let i = 0; i < drawn.length; i += 2) {
      const a = teamMap[drawn[i]];
      const b = drawn[i + 1] ? teamMap[drawn[i + 1]] : null;
      if (a) {
        trn.drawLog.push({
          matchNo: Math.floor(i / 2) + 1,
          teamA: a.name + " (" + (a.prov || "العراق") + ")",
          teamB: b ? (b.name + " (" + (b.prov || "العراق") + ")") : "تأهل مباشر (Bye)",
        });
      }
    }
    return drawn;
  };

  if (stage === "groups") {
    trn.bracket.groups = trn.scope === "governorate"
      ? buildGovernorateGroups(teams)
      : buildGroupStageFromTeams(teams);
  } else if (stage === "round32") {
    const ids = (trn.scope === "governorate" && trn.stage === "groups")
      ? getGovQualifiersDrawn(32)
      : aliveSorted.slice(0, 32).map((t) => t.id);
    markNonQualifiers(ids, trn.stage === "groups" ? "groups" : "registration");
    trn.bracket.round32 = buildKnockoutMatches("round32", ids);
  } else if (stage === "round16") {
    const prev = (trn.scope === "governorate" && trn.stage === "groups")
      ? getGovQualifiersDrawn(16)
      : (Array.isArray(trn.bracket.round32) && trn.bracket.round32.length
          ? trn.bracket.round32.map((m) => m.winnerId || m.teamAId).filter(Boolean)
          : aliveSorted.slice(0, 16).map((t) => t.id));
    markNonQualifiers(prev, trn.stage === "groups" ? "groups" : "round32");
    trn.bracket.round16 = buildKnockoutMatches("round16", prev);
  } else if (stage === "quarter") {
    const prev = (trn.scope === "governorate" && trn.stage === "groups")
      ? getGovQualifiersDrawn(8)
      : (Array.isArray(trn.bracket.round16) && trn.bracket.round16.length
          ? trn.bracket.round16.map((m) => m.winnerId || m.teamAId).filter(Boolean)
          : aliveSorted.slice(0, 8).map((t) => t.id));
    markNonQualifiers(prev, trn.stage === "groups" ? "groups" : "round16");
    trn.bracket.quarter = buildKnockoutMatches("quarter", prev);
  } else if (stage === "semi") {
    const qMatches = Array.isArray(trn.bracket.quarter) ? trn.bracket.quarter : [];
    const semiTeamIds = (trn.scope === "governorate" && trn.stage === "groups")
      ? getGovQualifiersDrawn(4)
      : (qMatches.length
          ? qMatches.map((m) => m.winnerId || m.teamAId).filter(Boolean)
          : aliveSorted.slice(0, 4).map((t) => t.id));
    if (trn.scope === "governorate" && trn.stage === "groups") {
      markNonQualifiers(semiTeamIds, "groups");
    }
    trn.bracket.semi = buildKnockoutMatches("semi", semiTeamIds);
  } else if (stage === "final") {
    const sMatches = Array.isArray(trn.bracket.semi) ? trn.bracket.semi : [];
    const finalTeamIds = (trn.scope === "governorate" && trn.stage === "groups")
      ? getGovQualifiersDrawn(2)
      : (sMatches.length
          ? sMatches.map((m) => m.winnerId || m.teamAId).filter(Boolean)
          : aliveSorted.slice(0, 2).map((t) => t.id));
    if (trn.scope === "governorate" && trn.stage === "groups") {
      markNonQualifiers(finalTeamIds, "groups");
    }
    trn.bracket.final = buildKnockoutMatches("final", finalTeamIds);
  }

  if (!trn.startedAt) trn.startedAt = now;
  if (!trn.startedBy) trn.startedBy = actorCode;
  trn.stage = stage;
  await fset(env, "trn", trn.id, trn);

  if (notifyFlag !== false) {
    const stageNames = {
      groups: "دور المجموعات",
      round32: "دور الـ 32",
      round16: "دور الـ 16",
      quarter: "ربع النهائي",
      semi: "نصف النهائي",
      final: "النهائي الكبير",
    };
    const pushTitle = trn.stage === "groups" || trn.startedAt === now
      ? `🔥 بدأت بطولة ${trn.title}!`
      : `🏆 تحديد موعد ${stageNames[stage] || stage}`;
    const pushBody = `تم تفعيل ${stageNames[stage] || stage} (${durationMins} دقيقة) · اضغط للدخول المباشر والمشاهدة 👀`;
    try {
      await sendPushToTopic(env, "students_tournament", pushTitle, pushBody, {
        type: "tournament",
        tournamentId: trn.id,
        stage,
        spectate: "1",
      });
    } catch (_) {}
  }
}

if (p === "/api/tournament/start" && req.method === "POST") {
  if (A.r !== "owner") return bad("بدء البطولة حصري للمالك فقط", 403);
  const tournamentId = String(body.tournamentId || "").trim();
  if (!tournamentId) return bad("معرف البطولة مطلوب");
  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  if (trn.stage !== "registration") return bad("البطولة بدأت بالفعل", 409);

  const stage = ["groups", "round32", "round16", "quarter", "semi", "final"].includes(String(body.stage || ""))
    ? String(body.stage)
    : "groups";
  const now = Date.now();
  const startsAt = Number(body.startsAt) > 0 ? Number(body.startsAt) : now;
  const durationMins = Math.max(5, Math.min(180, Number(body.durationMins) || 20));

  await _activateTournamentStage(env, trn, stage, startsAt, durationMins, A.c, body.notify !== false);
  return J({ started: true, tournament: publicTournamentView(trn, A.c, A.r) });
}

if (p === "/api/tournament/gov-draw" && req.method === "POST") {
  if (!ADM.includes(A.r)) return bad("إجراء قرعة نهائيات العراق من صلاحيات المدير فقط", 403);
  const tournamentId = String(body.tournamentId || "").trim();
  if (!tournamentId) return bad("معرف البطولة مطلوب");
  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  if (trn.scope !== "governorate") return bad("هذه البطولة ليست بنظام باتل المحافظات", 409);
  if (trn.stage !== "groups") return bad("تُجرى القرعة بعد دور تصفيات المحافظات", 409);

  const grpCount = Array.isArray(trn.bracket?.groups) ? trn.bracket.groups.length : 0;
  const totalQualifiers = grpCount * Math.max(1, Number(trn.qualifiersPerGov || 1));
  const nextStage =
    totalQualifiers <= 2 ? "final" :
    totalQualifiers <= 4 ? "semi" :
    totalQualifiers <= 8 ? "quarter" :
    totalQualifiers <= 16 ? "round16" : "round32";

  const now = Date.now();
  const startsAt = Number(body.startsAt) > 0 ? Number(body.startsAt) : now;
  const durationMins = Math.max(5, Math.min(180, Number(body.durationMins) || 15));
  await _activateTournamentStage(env, trn, nextStage, startsAt, durationMins, A.c, body.notify !== false);
  return J({ drawn: true, nextStage, drawLog: trn.drawLog || [], tournament: publicTournamentView(trn, A.c, A.r) });
}

if (p === "/api/tournament/schedule-stage" && req.method === "POST") {
  if (!ADM.includes(A.r)) return bad("تحديد توقيت الأدوار من صلاحيات المدير فقط", 403);
  const tournamentId = String(body.tournamentId || "").trim();
  const stage = String(body.stage || "").trim();
  if (!tournamentId) return bad("معرف البطولة مطلوب");
  if (!["groups", "round32", "round16", "quarter", "semi", "final"].includes(stage)) {
    return bad("الدور غير صالح");
  }

  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  if (trn.stage === "registration" && A.r !== "owner") {
    return bad("بدء البطولة حصري للمالك فقط", 403);
  }

  const now = Date.now();
  const startsAt = Number(body.startsAt) > 0 ? Number(body.startsAt) : now;
  const durationMins = Math.max(5, Math.min(180, Number(body.durationMins) || 15));
  await _activateTournamentStage(env, trn, stage, startsAt, durationMins, A.c, body.notify !== false);
  return J({ tournament: publicTournamentView(trn, A.c, A.r) });
}

if (p === "/api/tournament/manage-members" && req.method === "POST") {
  if (!ADM.includes(A.r)) return bad("إدارة الأعضاء من صلاحيات المدير والمالك فقط", 403);
  const tournamentId = String(body.tournamentId || "").trim();
  const action = String(body.action || "").trim().toLowerCase();
  const studentCode = String(body.studentCode || "").trim();
  const teamId = String(body.teamId || "").trim();
  const teamNameInput = String(body.teamName || "").trim().slice(0, 50);
  if (!tournamentId || !studentCode || !["add", "remove"].includes(action)) {
    return bad("البيانات غير مكتملة (tournamentId / action / studentCode)");
  }

  const lockKey = "trm:" + tournamentId;
  if (QLOCK.has(lockKey)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add(lockKey);
  try {
    const trn = await fget(env, "trn", tournamentId).catch(() => null);
    if (!trn) return bad("البطولة غير موجودة", 404);
    if (!["registration", "groups"].includes(trn.stage)) {
      return bad("يمكن تعديل الأعضاء في مرحلة التسجيل أو دور المجموعات فقط", 409);
    }

    const teams = Array.isArray(trn.teams) ? trn.teams : [];

    if (action === "add") {
      const existing = teams.find((t) =>
        Array.isArray(t.members) && t.members.some((m) => sameCode(m.code, studentCode))
      );
      if (existing) return bad("الطالب مسجل بالفعل في فريق: " + existing.name, 409);

      const normStudentCode = studentCode.toLowerCase();
      const stu = await fget(env, "usr", normStudentCode, ["name", "prov", "dream"]).catch(() => null);
      if (!stu && !body.studentName) return bad("لم يتم العثور على الطالب بهذا الكود", 404);

      const member = {
        code: normStudentCode,
        name: String(stu?.name || body.studentName || studentCode).slice(0, 60),
        prov: String(stu?.prov || body.prov || "العراق").slice(0, 40),
        dream: String(stu?.dream || "").slice(0, 40),
        isCaptain: false,
        ready: false,
      };

      if (teamId) {
        const target = teams.find((t) => t.id === teamId);
        if (!target) return bad("الفريق غير موجود", 404);
        if ((target.members || []).length >= Number(trn.teamSize || 1)) {
          return bad("اكتمل عدد أعضاء هذا الفريق", 409);
        }
        target.members.push(member);
      } else {
        if (teams.length >= Number(trn.maxTeams || 32)) {
          return bad("اكتمل الحد الأقصى للفرق", 409);
        }
        member.isCaptain = true;
        const newTeam = {
          id: "tm_" + genCode(6).toLowerCase(),
          name: teamNameInput || (Number(trn.teamSize || 1) === 1 ? member.name : "فريق " + member.name),
          code: genCode(4).toUpperCase(),
          captainCode: member.code,
          prov: member.prov,
          mode: trn.mode,
          members: [member],
          groupIndex: 0,
          groupPoints: 0,
          cheers: 0,
          eliminated: false,
          eliminatedInStage: null,
          defeatedBy: "",
        };
        teams.push(newTeam);
        if (trn.stage === "groups" && Array.isArray(trn.bracket?.groups) && trn.bracket.groups.length > 0) {
          const minGroup = trn.bracket.groups.slice().sort((a, b) => (a.teamIds?.length || 0) - (b.teamIds?.length || 0))[0];
          newTeam.groupIndex = minGroup.index;
          minGroup.teamIds.push(newTeam.id);
        }
      }
    } else if (action === "remove") {
      const targetIdx = teams.findIndex((t) =>
        (!teamId || t.id === teamId) &&
        Array.isArray(t.members) &&
        t.members.some((m) => sameCode(m.code, studentCode))
      );
      if (targetIdx === -1) return bad("الطالب غير موجود في البطولة", 404);
      const target = teams[targetIdx];
      target.members = (target.members || []).filter((m) => !sameCode(m.code, studentCode));
      if (target.members.length === 0) {
        teams.splice(targetIdx, 1);
        if (Array.isArray(trn.bracket?.groups)) {
          for (const g of trn.bracket.groups) {
            g.teamIds = (g.teamIds || []).filter((id) => id !== target.id);
          }
        }
      } else if (sameCode(target.captainCode, studentCode)) {
        target.captainCode = target.members[0].code;
        target.members[0].isCaptain = true;
      }
    }

    trn.teams = teams;
    await fset(env, "trn", trn.id, trn);
    return J({ ok: true, tournament: publicTournamentView(trn, A.c, A.r) });
  } finally {
    QLOCK.delete(lockKey);
  }
}

if (p === "/api/tournament/eliminate-team" && req.method === "POST") {
  if (!ADM.includes(A.r)) return bad("الإقصاء الإداري من صلاحيات المدير والمالك فقط", 403);
  const tournamentId = String(body.tournamentId || "").trim();
  const teamId = String(body.teamId || "").trim();
  const isRandom = Boolean(body.random);
  const reason = String(body.reason || (isRandom ? "إقصاء عشوائي" : "إقصاء إداري")).trim().slice(0, 60);
  if (!tournamentId) return bad("معرف البطولة مطلوب");

  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  const teams = Array.isArray(trn.teams) ? trn.teams : [];
  const alive = teams.filter((t) => !t.eliminated);
  if (alive.length === 0) return bad("لا توجد فرق نشطة للإقصاء", 409);

  let target = teamId ? alive.find((t) => t.id === teamId) : null;
  if (!target && isRandom) {
    target = alive[Math.floor(Math.random() * alive.length)];
  }
  if (!target) return bad("الفريق غير موجود أو مقصى بالفعل", 404);

  target.eliminated = true;
  target.eliminatedInStage = trn.stage || "groups";
  target.defeatedBy = reason;

  const activeStage = trn.stage;
  const stageMatches = Array.isArray(trn.bracket?.[activeStage]) ? trn.bracket[activeStage] : [];
  for (const m of stageMatches) {
    if (m.status !== "completed" && (m.teamAId === target.id || m.teamBId === target.id)) {
      const oppId = m.teamAId === target.id ? m.teamBId : m.teamAId;
      m.winnerId = oppId || null;
      m.loserId = target.id;
      m.status = "completed";
    }
  }

  await fset(env, "trn", trn.id, trn);
  return J({ eliminatedTeamId: target.id, tournament: publicTournamentView(trn, A.c, A.r) });
}

