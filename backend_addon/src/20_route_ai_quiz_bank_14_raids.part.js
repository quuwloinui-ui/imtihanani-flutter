// ============================================================================
// 1) غارات الفصول — إسقاط الزعيم الوزاري (Chapter Boss Raids)
// ============================================================================

if (p === "/api/raid/active" && req.method === "GET") {
  const reqId = String(url.searchParams.get("id") || "").trim();
  const list=await memo("recent:raid",2500,()=>boundedQuery(env,"raid",{orderBy:[{field:{fieldPath:"createdAt"},direction:"DESCENDING"}]},10));
  const raid=reqId?await fget(env,"raid",reqId):list[0]||null;
  return J({
    raid: raid ? publicRaidView(raid, A.c) : null,
    raids: list.slice(0, 10).map((r) => ({
      id: r.id,
      title: r.title,
      subject: r.subject,
      chapter: r.chapter,
      bossHp: Math.max(0, Number(r.bossHp || 0)),
      bossMaxHp: Number(r.bossMaxHp || 5000),
      status: r.bossHp <= 0 ? "defeated" : r.status,
    })),
  });
}

if (p === "/api/raid/create" && req.method === "POST") {
  if (!MGR.includes(A.r)) return bad("إنشاء غارات الفصول للمدير والمالك فقط", 403);
  if (!ipRate("rdc|" + A.c, 10, 60000)) return bad("طلبات كثيرة", 429);
  const now = Date.now();
  const subject = String(body.subject || "الفيزياء").trim().slice(0, 60);
  const chapter = String(body.chapter || "الفصل الأول").trim().slice(0, 80);
  const title = String(body.title || (`غارة إسقاط: ${subject} — ${chapter}`)).trim().slice(0, 120);
  const scope = ["solo", "squad", "iraq"].includes(String(body.scope || "")) ? String(body.scope) : "iraq";
  const bossMaxHp = Math.max(300, Math.min(1000000, Number(body.bossMaxHp) || (scope === "iraq" ? 50000 : 5000)));
  const durationMins = Math.max(5, Math.min(180, Number(body.durationMins) || 30));

  let qs = sanitizeRoyaleQuestions(body.qs);
  if (qs.length < 2) {
    const pool = await _getCurriculumTrapPool(env, subject,chapter);
    const chapterPool=pool.filter(q=>!chapter||chapter==="كل الفصول"||q.ch?.includes(chapter));
    if(!chapterPool.length)return bad("لا توجد أسئلة لهذا الفصل");
    qs = buildBalancedTournamentQuestions(chapterPool, 10);
  }

  const id = "raid-" + genCode(8).toLowerCase();
  const raid = {
    id,
    title,
    subject,
    chapter,
    scope,
    status: "active",
    bossHp: bossMaxHp,
    bossMaxHp,
    attackers: [],
    qs,
    createdAt: now,
    endsAt: now + durationMins * 60000,
    createdBy: A.c,
  };
  await fset(env, "raid", id, raid);
  MEM.delete("recent:raid");
  if (body.notify !== false) {
    try {
      await sendPushToTopic(env, "students_raid", `⚔️ غارة فصل جديدة: ${subject}`, `${title} — ساهم في إسقاط الزعيم الآن!`, {
        type: "raid",
        raidId: id,
      });
    } catch (_) {}
  }
  return J({ raid: publicRaidView(raid, A.c) });
}

if (p === "/api/raid/attack" && req.method === "POST") {
  if (!ipRate("rda|" + A.c, 45, 60000)) return bad("طلبات كثيرة", 429);
  const raidId = String(body.raidId || "").trim();
  const questionId = String(body.questionId || "").trim();
  const answer = body.answer;
  if (!raidId || !questionId) return bad("معرف الغارة والسؤال مطلوبان");

  const lockKey = "rda:" + raidId+":"+A.c;
  if (QLOCK.has(lockKey)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add(lockKey);
  try {
    for(let attempt=0;attempt<5;attempt++){
    const state=await versionedDoc(env,"raid",raidId);
    const raid=state.value;
    if (!raid) return bad("الغارة غير موجودة", 404);
    const now = Date.now();
    if (raid.bossHp <= 0 || raid.status === "defeated") {
      return bad("تم إسقاط هذا الزعيم بالفعل!", 409);
    }
    if (Number(raid.endsAt || 0) > 0 && now >= Number(raid.endsAt)) {
      raid.status = "expired";
      if(!await state.save(raid))continue;
      return bad("انتهى وقت هذه الغارة", 409);
    }

    const qs = Array.isArray(raid.qs) ? raid.qs : [];
    const q = qs.find((x) => x.id === questionId);
    if (!q) return bad("السؤال غير موجود في هذه الغارة", 404);

    const attackers = Array.isArray(raid.attackers) ? raid.attackers : [];
    let me = attackers.find((a) => sameCode(a.code, A.c));
    if (!me) {
      const u = await fget(env, "usr", A.c, ["name", "prov"]).catch(() => null);
      me = {
        code: A.c,
        name: String(u?.name || A.n || A.c).slice(0, 60),
        prov: String(u?.prov || "العراق").slice(0, 40),
        damage: 0,
        combo: 0,
      };
      attackers.push(me);
    }

    const grade = gradeTournamentQuestion(q, answer);
    me.tried=me.tried||{};const first=!me.tried[q.id];me.tried[q.id]=true;
    let damage = 0;
    me.seen = me.seen || {};
    const repeat = !!me.seen[q.id]; // كل سؤال يُحتسب مرة واحدة لكل طالب
    if (repeat) { damage = 0; } else if (grade.correct || grade.half) {
      me.seen[q.id] = Date.now(); // تُسجَّل الإجابة الصحيحة فقط، فتبقى إعادة المحاولة بعد الخطأ متاحة
      me.combo = Number(me.combo || 0) + 1;
      const mult = Math.min(4, 1 + Math.floor((me.combo - 1) / 2));
      damage = grade.pts * mult;
      me.damage = Number(me.damage || 0) + damage;
      raid.bossHp = Math.max(0, Number(raid.bossHp || 0) - damage);
      if (raid.bossHp === 0) {
        raid.status = "defeated";
        raid.defeatedAt = now;
      }
    } else {
      me.combo = 0;
    }

    raid.attackers = attackers;
    if(!repeat && !await state.save(raid))continue;
    if(!repeat)bust("recent:raid");
    if(first)await recordRound(env,A,1,+grade.correct,damage);
    return J({
      correct: grade.correct,
      half: !!grade.half,
      damage,
      combo: me.combo,
      multiplier: Math.min(4, 1 + Math.floor(Math.max(0, me.combo - 1) / 2)),
      exp: q.exp || "",
      raid: publicRaidView(raid, A.c),
    });
    }
    return bad("ازدحام مؤقت، حاول مرة أخرى",409);
  } finally {
    QLOCK.delete(lockKey);
  }
}

