if (p === "/api/tournament/cheer" && req.method === "POST") {
  if (!ipRate("trch|" + A.c, 40, 60000)) return bad("طلبات كثيرة، هدئ قليلاً", 429);
  const tournamentId = String(body.tournamentId || "").trim();
  const teamId = String(body.teamId || "").trim();
  const matchId = String(body.matchId || "").trim();
  if (!tournamentId || !teamId) return bad("معرف البطولة والفريق مطلوبان");

  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  const teams = Array.isArray(trn.teams) ? trn.teams : [];
  const team = teams.find((t) => t.id === teamId);
  if (!team) return bad("الفريق غير موجود", 404);

  team.cheers = Number(team.cheers || 0) + 1;

  if (matchId) {
    const activeStage = trn.stage;
    const matches = Array.isArray(trn.bracket?.[activeStage]) ? trn.bracket[activeStage] : [];
    const match = matches.find((m) => m.matchId === matchId);
    if (match) {
      match.predictedBy = match.predictedBy || {};
      const key = String(A.c).toUpperCase();
      const prevPick = match.predictedBy[key];
      if (!prevPick) {
        if (match.teamAId === teamId) {
          match.predictionsA = Number(match.predictionsA || 0) + 1;
          match.predictedBy[key] = teamId;
        } else if (match.teamBId === teamId) {
          match.predictionsB = Number(match.predictionsB || 0) + 1;
          match.predictedBy[key] = teamId;
        }
      }
    }
  }

  await fset(env, "trn", trn.id, trn);
  return J({ cheers: team.cheers, tournament: publicTournamentView(trn, A.c, A.r) });
}

if (p === "/api/tournament/wildcard" && req.method === "POST") {
  if (!ADM.includes(A.r)) return bad("بطاقة الإنقاذ من صلاحيات المدير والمالك فقط", 403);
  const tournamentId = String(body.tournamentId || "").trim();
  const teamId = String(body.teamId || "").trim();
  if (!tournamentId) return bad("معرف البطولة مطلوب");

  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  const teams = Array.isArray(trn.teams) ? trn.teams : [];
  const eliminated = teams.filter((t) => t.eliminated && !t.wildcardUsed);
  if (eliminated.length === 0) return bad("لا توجد فرق مقصاة مؤهلة لبطاقة الإنقاذ", 409);

  eliminated.sort((a, b) => Number(b.groupPoints || 0) - Number(a.groupPoints || 0));
  const target = teamId ? eliminated.find((t) => t.id === teamId) : eliminated[0];
  if (!target) return bad("الفريق غير مؤهل لبطاقة الإنقاذ", 404);

  target.eliminated = false;
  target.eliminatedInStage = null;
  target.defeatedBy = "";
  target.wildcardUsed = true;

  // ملء أول مقعد شاغر (bye) في الدور الإقصائي الحالي إن وُجد
  const activeStage = trn.stage;
  const matches = Array.isArray(trn.bracket?.[activeStage]) ? trn.bracket[activeStage] : [];
  const byeMatch = matches.find((m) => m.status === "bye" && m.teamAId && !m.teamBId);
  if (byeMatch) {
    byeMatch.teamBId = target.id;
    byeMatch.winnerId = null;
    byeMatch.status = "pending";
  }

  await fset(env, "trn", trn.id, trn);
  return J({ revivedTeamId: target.id, revivedTeamName: target.name, tournament: publicTournamentView(trn, A.c, A.r) });
}

if (p === "/api/tournament/substitute" && req.method === "POST") {
  const tournamentId = String(body.tournamentId || "").trim();
  const studentCode = String(body.studentCode || "").trim();
  const replaceCode = String(body.replaceCode || "").trim();
  if (!tournamentId || !studentCode) return bad("معرف البطولة وكود اللاعب الاحتياطي مطلوبان");

  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  if (!["registration", "groups"].includes(trn.stage)) {
    return bad("التبديل الاحتياطي متاح قبل انطلاق الأدوار الإقصائية فقط", 409);
  }

  const teams = Array.isArray(trn.teams) ? trn.teams : [];
  const myTeam = teams.find((t) =>
    Array.isArray(t.members) && t.members.some((m) => sameCode(m.code, A.c))
  );
  if (!myTeam) return bad("لست مسجلاً في هذه البطولة", 403);
  const captainCode = myTeam.captainCode || myTeam.members?.[0]?.code || "";
  if (!sameCode(captainCode, A.c)) {
    return bad("التبديل الاحتياطي من صلاحيات قائد الفريق فقط", 403);
  }

  const alreadyInAny = teams.find((t) =>
    Array.isArray(t.members) && t.members.some((m) => sameCode(m.code, studentCode))
  );
  if (alreadyInAny) return bad("هذا الطالب مسجل بالفعل في البطولة", 409);

  const normStudentCode = studentCode.toLowerCase();
  const stu = await fget(env, "usr", normStudentCode, ["name", "prov", "dream", "role"]).catch(() => null);
  if (!stu || stu.role !== "student") return bad("لم يتم العثور على الطالب بهذا الكود", 404);

  const subMember = {
    code: normStudentCode,
    name: String(stu?.name || body.studentName || studentCode).slice(0, 60),
    prov: String(stu?.prov || myTeam.prov || "العراق").slice(0, 40),
    dream: String(stu?.dream || "").slice(0, 40),
    isCaptain: false,
    ready: true,
    isReserve: !replaceCode,
  };

  if (replaceCode) {
    const idx = (myTeam.members || []).findIndex((m) => sameCode(m.code, replaceCode));
    if (idx === -1) return bad("العضو المراد استبداله غير موجود في فريقك", 404);
    if (sameCode(replaceCode, captainCode)) return bad("لا يمكن استبدال قائد الفريق", 409);
    myTeam.members[idx] = { ...subMember, isReserve: false };
  } else {
    myTeam.reserve = subMember;
  }

  await fset(env, "trn", trn.id, trn);
  return J({ substituted: true, tournament: publicTournamentView(trn, A.c, A.r) });
}

