// ============================================================================
// نظام البطولات الكبرى بالمخطط الإقصائي (فردي · ثنائي · رباعي) + توقيت كل دور من المدير
// ============================================================================

if (p === "/api/tournament/active" && req.method === "GET") {
  const reqId = String(url.searchParams.get("id") || "").trim();
  const list=await memo("recent:trn",2500,()=>boundedQuery(env,"trn",{orderBy:[{field:{fieldPath:"createdAt"},direction:"DESCENDING"}]},10));
  const trn=reqId?await fget(env,"trn",reqId):list[0]||null;
  return J({
    tournament: trn ? publicTournamentView(trn, A.c, A.r) : null,
    tournaments: list.slice(0, 10).map((t) => ({
      id: t.id,
      title: t.title,
      mode: t.mode,
      stage: t.stage,
      teamCount: Array.isArray(t.teams) ? t.teams.length : 0,
      maxTeams: Number(t.maxTeams || 32),
    })),
  });
}

if (p === "/api/tournament/create" && req.method === "POST") {
  if (!ADM.includes(A.r)) return bad("غير مصرح بإنشاء البطولات", 403);
  if (!ipRate("trc|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const now = Date.now();
  const modeInfo = normalizeTournamentMode(body.mode);
  const scope = String(body.scope || "national").trim().toLowerCase() === "governorate" ? "governorate" : "national";
  const qualifiersPerGov = Math.max(1, Math.min(4, Number(body.qualifiersPerGov) || 1));
  const title = String(body.title || ((scope === "governorate" ? "باتل المحافظات - " : "بطولة ") + modeInfo.label)).trim().slice(0, 120);
  const subject = String(body.subject || "شامل وزاري").trim().slice(0, 80);
  const maxTeams = Math.max(4, Math.min(128, Number(body.maxTeams) || 32));
  const questionsPerRound = Math.max(1, Math.min(30, Number(body.questionsPerRound) || 15));
  let qs = sanitizeRoyaleQuestions(body.qs);
  if(qs.length<2){
    const mix=[...defaultRoyaleQuestions(),...await curriculumPool(env,req,subject)];
    const pool=mix.filter(q=>subject==="شامل وزاري"||subject.includes(q.subject));
    if(pool.length<2)return bad("لا تتوفر أسئلة كافية لهذه المادة");
    qs=buildBalancedTournamentQuestions(pool,questionsPerRound);
  }

  const id = "trn-" + genCode(8).toLowerCase();
  const trn = {
    id,
    title,
    subject,
    scope,
    qualifiersPerGov,
    drawDone: false,
    drawLog: [],
    mode: modeInfo.key,
    teamSize: modeInfo.teamSize,
    maxTeams,
    questionsPerRound,
    stage: "registration",
    stageSchedule: {
      groups: { startsAt: 0, durationMins: 20, status: "pending", setBy: "" },
      round32: { startsAt: 0, durationMins: 15, status: "pending", setBy: "" },
      round16: { startsAt: 0, durationMins: 15, status: "pending", setBy: "" },
      quarter: { startsAt: 0, durationMins: 15, status: "pending", setBy: "" },
      semi: { startsAt: 0, durationMins: 15, status: "pending", setBy: "" },
      final: { startsAt: 0, durationMins: 15, status: "pending", setBy: "" },
    },
    teams: [],
    bracket: { groups: [], round32: [], round16: [], quarter: [], semi: [], final: [] },
    championTeamId: null,
    startedAt: 0,
    startedBy: null,
    qs,
    createdAt: now,
    createdBy: A.c,
  };
  await fset(env, "trn", id, trn);
  MEM.delete("recent:trn");
  return J({ tournament: publicTournamentView(trn, A.c, A.r) });
}

if (p === "/api/tournament/register" && req.method === "POST") {
  if (!ipRate("trr|" + A.c, 15, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const tournamentId = String(body.tournamentId || "").trim();
  const teamCodeInput = String(body.teamCode || "").trim().toUpperCase();
  const teamNameInput = String(body.teamName || "").trim().slice(0, 50);
  if (!tournamentId) return bad("معرف البطولة مطلوب");

  const lockKey = "trr:" + tournamentId;
  if (QLOCK.has(lockKey)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add(lockKey);
  try {
    const trn = await fget(env, "trn", tournamentId).catch(() => null);
    if (!trn) return bad("البطولة غير موجودة", 404);
    if (trn.stage !== "registration") return bad("انتهت فترة التسجيل في هذه البطولة", 409);

    const teams = Array.isArray(trn.teams) ? trn.teams : [];
    const alreadyInTeam = teams.find((t) =>
      Array.isArray(t.members) && t.members.some((m) => sameCode(m.code, A.c))
    );
    if (alreadyInTeam) {
      return J({ joined: true, alreadyJoined: true, tournament: publicTournamentView(trn, A.c, A.r) });
    }

    const me = await fget(env, "usr", A.c, ["name", "prov", "dream"]).catch(() => null);
    const member = {
      code: A.c,
      name: String(me?.name || A.n || A.c).slice(0, 60),
      prov: String(body.prov || me?.prov || "العراق").trim().slice(0, 40) || "العراق",
      dream: String(me?.dream || "").trim().slice(0, 40),
      isCaptain: !teamCodeInput,
      ready: false,
    };

    if (teamCodeInput) {
      const targetTeam = teams.find((t) => String(t.code || "").toUpperCase() === teamCodeInput);
      if (!targetTeam) return bad("كود الفريق غير صحيح", 404);
      if ((targetTeam.members || []).length >= Number(trn.teamSize || 1)) {
        return bad("اكتمل عدد أعضاء هذا الفريق", 409);
      }
      targetTeam.members.push(member);
    } else {
      if (teams.length >= Number(trn.maxTeams || 32)) {
        return bad("اكتمل عدد الفرق في البطولة", 409);
      }
      const newTeamId = "tm_" + genCode(6).toLowerCase();
      const newTeamCode = genCode(4).toUpperCase();
      const defaultName = Number(trn.teamSize || 1) === 1
        ? member.name
        : (teamNameInput || ("فريق " + member.name));
      teams.push({
        id: newTeamId,
        name: defaultName,
        code: newTeamCode,
        captainCode: A.c,
        prov: member.prov,
        mode: trn.mode,
        members: [member],
        groupIndex: 0,
        groupPoints: 0,
        cheers: 0,
        eliminated: false,
        eliminatedInStage: null,
        defeatedBy: "",
      });
    }

    trn.teams = teams;
    await fset(env, "trn", trn.id, trn);
    return J({ joined: true, tournament: publicTournamentView(trn, A.c, A.r) });
  } finally {
    QLOCK.delete(lockKey);
  }
}

if (p === "/api/tournament/ready" && req.method === "POST") {
  const tournamentId = String(body.tournamentId || "").trim();
  if (!tournamentId) return bad("معرف البطولة مطلوب");
  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  const teams = Array.isArray(trn.teams) ? trn.teams : [];
  const myTeam = teams.find((t) =>
    Array.isArray(t.members) && t.members.some((m) => sameCode(m.code, A.c))
  );
  if (!myTeam) return bad("لست مسجلاً في هذه البطولة", 403);
  const me = myTeam.members.find((m) => sameCode(m.code, A.c));
  if (!me) return bad("عضويتك غير موجودة", 404);
  me.ready = body.ready !== undefined ? Boolean(body.ready) : !me.ready;
  await fset(env, "trn", trn.id, trn);
  return J({ ready: me.ready, tournament: publicTournamentView(trn, A.c, A.r) });
}

if (p === "/api/tournament/rename-team" && req.method === "POST") {
  const tournamentId = String(body.tournamentId || "").trim();
  const teamName = String(body.teamName || "").trim().slice(0, 50);
  if (!tournamentId) return bad("معرف البطولة مطلوب");
  if (teamName.length < 2) return bad("اسم الفريق يجب أن يكون حرفين على الأقل");

  const trn = await fget(env, "trn", tournamentId).catch(() => null);
  if (!trn) return bad("البطولة غير موجودة", 404);
  const teams = Array.isArray(trn.teams) ? trn.teams : [];
  const myTeam = teams.find((t) =>
    Array.isArray(t.members) && t.members.some((m) => sameCode(m.code, A.c))
  );
  if (!myTeam) return bad("لست مسجلاً في هذه البطولة", 403);
  const captainCode = myTeam.captainCode || myTeam.members?.[0]?.code || "";
  if (!sameCode(captainCode, A.c)) {
    return bad("تسمية الفريق من صلاحيات قائد التيم فقط", 403);
  }
  if (A.r === "student" && !teamLabel(teamName)) return bad("اختر اسماً من القائمة",400);
  myTeam.name = teamName;
  await fset(env, "trn", trn.id, trn);
  return J({ renamed: true, tournament: publicTournamentView(trn, A.c, A.r) });
}

