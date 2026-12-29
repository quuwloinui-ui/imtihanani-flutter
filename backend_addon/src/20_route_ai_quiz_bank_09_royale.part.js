// ============================================================================
// الباتل رويال الوزاري (معركة الـ 100 طالب الحية — إقصاء فوري + حرب المحافظات)
// ============================================================================

async function royaleSnapshot(env,id){
  const current=id||(await _loadOrCreateActiveRoyale(env))?.id;
  if(!current)return {value:null,save:async(_value)=>false};
  return versionedDoc(env,"royale",current);
}
async function currentRoyaleRoom(env,id){
  for(let i=0;i<4;i++){
    const state=await versionedDoc(env,"royale",id);
    const room=state.value;
    if(!room || !advanceRoyaleRoom(room,Date.now()).changed || await state.save(room))return room;
  }
  return fget(env,"royale",id);
}
async function _loadOrCreateActiveRoyale(env) {
  const now = Date.now();
  // A single indexed query for current rooms, shared only while in flight.
  // Check the most recent historical result only if no active room exists.
  const active = await F(env,"POST",":runQuery",{structuredQuery:{
    from:[{collectionId:"royale"}],
    where:{fieldFilter:{field:{fieldPath:"status"},op:"IN",value:enc(["live","lobby"])}}
  }});
  if (!active.ok) throw Error("active royale " + active.status);
  const list = (await active.json()).filter(row=>row.document).map(row=>toDoc(row.document));
  let room = list.sort((a,b)=>Number(b.createdAt||0)-Number(a.createdAt||0))[0];
  if (!room) {
    const latest = await F(env,"POST",":runQuery",{structuredQuery:{
      from:[{collectionId:"royale"}],
      orderBy:[{field:{fieldPath:"createdAt"},direction:"DESCENDING"}],limit:1
    }});
    if(!latest.ok)throw Error("latest royale " + latest.status);
    room = toDoc((await latest.json())[0]?.document);
  }
  if (room) {
    const adv = advanceRoyaleRoom(room, now);
    if (adv.changed) {
      room=await currentRoyaleRoom(env,room.id);
      if(!room)return null;
    }
    if (room.status === "lobby" || room.status === "live") {
      return room;
    }
    // إذا كانت آخر غرفة منتهية منذ أقل من 15 دقيقة نعرضها للنتائج، وإلا ننشئ غرفة اليوم
    if (room.status === "finished" && now - Number(room.finishedAt || now) < 15 * 60000) {
      return room;
    }
  }

  // إنشاء غرفة يومية تلقائية للساعة 9 مساءً بتوقيت بغداد
  const id = "daily-" + baghdadDateKey(now) + "-" + genCode(4).toLowerCase();
  let sampled = [];
  try {
    const bankItems = await fq(env, "bank", []).catch(() => []);
    const mcqPool = bankItems.filter((b) => Array.isArray(b.opts) && b.opts.length >= 2 && Number.isInteger(Number(b.ans)));
    if (mcqPool.length >= 4) {
      const shuffled = [...mcqPool].sort(() => Math.random() - 0.5).slice(0, 8);
      sampled = sanitizeRoyaleQuestions(shuffled.map((b) => ({
        id: b.id,
        subject: b.subject || "",
        ch: b.ch || "",
        t: b.t || b.q,
        opts: b.opts,
        ans: Number(b.ans),
        exp: b.exp || "",
      })));
    }
  } catch (_) {}
  if (sampled.length < 4) {
    sampled = shuffleIds([...defaultRoyaleQuestions().filter(q=>q.type!=="written"),...await curriculumPool(env,req,"")]).slice(0,10);
  }

  room = {
    id,
    title: "الباتل رويال الوزاري المسائي",
    subject: "شامل وزاري (فيزياء · كيمياء · أحياء · رياضيات)",
    maxPlayers: 100,
    status: "lobby",
    startsAt: nextBaghdad9PmMs(now),
    roundIndex: 0,
    roundSecs: 20,
    roundEndsAt: 0,
    qs: sampled,
    players: [],
    govScores: [],
    winners: [],
    createdAt: now,
  };
  await fset(env, "royale", id, room);
  return room;
}

if (p === "/api/royale/active" && req.method === "GET") {
  // Share only concurrent GET work. Never retain the room or a student's response.
  const room = await shareCurrentRead("royaleActive",()=>_loadOrCreateActiveRoyale(env));
  return J({ room: publicRoyaleView(room, A.c) });
}

async function _selectRoyaleQuestionsFromBank(env, subject, chapter, questionIds, count = 10) {
  const bankItems = await fq(env, "bank", []).catch(() => []);
  const bankQs = sanitizeRoyaleQuestions(
    bankItems.map((b) => ({
      id: b.id,
      type: b.type || "mcq",
      kind: b.kind || "",
      subject: b.subject || "",
      ch: b.ch || "",
      t: b.t || b.q || "",
      opts: b.opts || [],
      ans: Number(b.ans),
      modelAnswer: b.modelAnswer || b.exp || "",
      exp: b.exp || "",
    }))
  );
  let filtered=[...bankQs,...defaultRoyaleQuestions(),...await curriculumPool(env,req,subject,chapter)].filter(q=>q.type!=="written"&&
    (!subject||subject==="شامل وزاري"||q.subject===subject)&&
    (!chapter||chapter==="كل الفصول"||q.ch?.includes(chapter)));
  if(Array.isArray(questionIds)&&questionIds.length>=2)filtered=filtered.filter(q=>questionIds.includes(q.id));
  if(filtered.length<2)return [];
  return buildBalancedTournamentQuestions(filtered, Math.max(2, Math.min(30, Number(count) || 10)));
}

if (p === "/api/royale/bank-questions" && req.method === "GET") {
  if (!MGR.includes(A.r)) return bad("مقفول للمدير والقائد فقط", 403);
  const subject = String(url.searchParams.get("subject") || "").trim();
  const chapter = String(url.searchParams.get("chapter") || "").trim();
  const bankItems = await fq(env, "bank", []).catch(() => []);
  let list = sanitizeRoyaleQuestions(
    bankItems.map((b) => ({
      id: b.id,
      type: b.type || "mcq",
      subject: b.subject || "",
      ch: b.ch || "",
      t: b.t || b.q || "",
      opts: b.opts || [],
      ans: Number(b.ans),
    }))
  );
  if (!list.length) list = defaultRoyaleQuestions();
  if (subject && subject !== "شامل وزاري") {
    const s = list.filter((q) => q.subject && q.subject.includes(subject));
    list = s;
  }
  if (chapter && chapter !== "كل الفصول") {
    const c = list.filter((q) => q.ch && q.ch.includes(chapter));
    list = c;
  }
  return J({
    questions: list.slice(0, 60).map((q) => ({
      id: q.id,
      subject: q.subject || "",
      ch: q.ch || "",
      t: q.t,
    })),
  });
}

if (p === "/api/royale/create" && req.method === "POST") {
  if (!MGR.includes(A.r)) return bad("غير مصرح بإنشاء معركة الباتل رويال", 403);
  if (!ipRate("ryc|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const now = Date.now();
  const title = String(body.title || "الباتل رويال الوزاري").trim().slice(0, 120) || "الباتل رويال الوزاري";
  const subject = String(body.subject || "شامل وزاري").trim().slice(0, 80) || "شامل وزاري";
  const chapter = String(body.chapter || "كل الفصول").trim().slice(0, 80) || "كل الفصول";
  const maxPlayers = Math.max(2, Math.min(500, Number(body.maxPlayers) || 400));
  const roundSecs = Math.max(10, Math.min(45, Number(body.roundSecs) || 20));
  const qCount = Math.max(2, Math.min(30, Number(body.questionCount) || 10));
  const openNow = body.openNow !== false;
  const startsAt = Number(body.startsAt) > now ? Number(body.startsAt) : now + Math.max(10, Number(body.startsInSecs) || 120) * 1000;
  let qs = sanitizeRoyaleQuestions(body.qs).filter(q=>q.type!=="written");
  if (qs.length < 2) {
    qs = await _selectRoyaleQuestionsFromBank(env, subject, chapter, body.questionIds, qCount);
  }

  if(qs.length<2)return bad("اختر نطاقاً فيه سؤالان على الأقل");
  const id = "ry-" + genCode(10).toLowerCase();
  const room = {
    id,
    title,
    subject,
    chapter,
    maxPlayers,
    status: openNow ? "lobby" : "draft",
    startsAt,
    roundIndex: 0,
    roundSecs,
    roundEndsAt: 0,
    qs,
    players: [],
    govScores: [],
    winners: [],
    createdAt: now,
    createdBy: A.c,
  };
  await fset(env, "royale", id, room);
  if (openNow && body.notify !== false) {
    try {
      await sendPushToTopic(
        env,
        "students_royale",
        "🔥 معركة الباتل رويال الوزاري!",
        `${title} (${subject} - ${chapter}) مفتوحة الآن — السعة ${maxPlayers} طالب.`,
        { type: "royale", roomId: id }
      );
    } catch (_) {}
  }
  return J({ room: publicRoyaleView(room, A.c) });
}

if (p === "/api/royale/open" && req.method === "POST") {
  if (!MGR.includes(A.r)) return bad("الفتح للطلاب صلاحية المدير والقائد فقط", 403);
  const roomId = String(body.roomId || "").trim();
  const state=await royaleSnapshot(env,roomId);
  const room=state.value;
  if (!room) return bad("الغرفة غير موجودة", 404);
  const now = Date.now();
  if(["live","finished"].includes(room.status))return bad("لا يمكن إعادة فتح معركة بدأت بالفعل",409);
  room.status = "lobby";
  room.startsAt = Number(body.startsAt) > now ? Number(body.startsAt) : now + Math.max(15, Number(body.startsInSecs) || 120) * 1000;
  if(!await state.save(room))return bad("تغيّرت الغرفة. حدّث الصفحة",409);
  try {
    await sendPushToTopic(
      env,
      "students_royale",
      "🔓 فُتحت قاعة الباتل رويال!",
      `${room.title} (${room.subject} - ${room.chapter || "كل الفصول"}) مفتوحة الآن حتى ${room.maxPlayers} طالب!`,
      { type: "royale", roomId: room.id }
    );
  } catch (_) {}
  return J({ opened: true, room: publicRoyaleView(room, A.c) });
}

if (p === "/api/royale/start-now" && req.method === "POST") {
  if (!MGR.includes(A.r)) return bad("بدء الجولة صلاحية المدير والقائد فقط", 403);
  const roomId = String(body.roomId || "").trim();
  const state=await royaleSnapshot(env,roomId);
  const room=state.value;
  if (!room) return bad("الغرفة غير موجودة", 404);
  if (!Array.isArray(room.qs) || room.qs.length === 0) return bad("يرجى اختيار أسئلة البطولة أولاً");
  const now = Date.now();
  if(["live","finished"].includes(room.status))return bad("بدأت المعركة بالفعل",409);
  room.status = "live";
  room.startedAt = now;
  room.roundIndex = 0;
  room.roundEndsAt = now + royaleRoundDurationSecs(room.roundSecs, 0) * 1000;
  if(!await state.save(room))return bad("تغيّرت الغرفة. حدّث الصفحة",409);
  return J({ started: true, room: publicRoyaleView(room, A.c) });
}

if (p === "/api/royale/join" && req.method === "POST") {
  if (!ipRate("ryj|" + A.c, 15, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const roomId = String(body.roomId || "").trim();
  const lockKey = "ryj:" + (roomId || "active")+":"+A.c;
  if (QLOCK.has(lockKey)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add(lockKey);
  try {
    for(let attempt=0;attempt<5;attempt++){
    const now = Date.now();
    const state=await royaleSnapshot(env,roomId);
  const room=state.value;
    if (!room) return bad("الغرفة غير موجودة", 404);
    const advanced=advanceRoyaleRoom(room, now).changed;

    if (room.status === "draft") {
      return bad("البطولة مقفولة حالياً حتى يجهزها المدير ويفتحها للطلاب", 403);
    }
    const players = Array.isArray(room.players) ? room.players : [];
    const existing = players.find((pl) => sameCode(pl.code, A.c));
    if (existing) {
      if(advanced && !await state.save(room))continue;
      return J({ joined: true, alreadyJoined: true, room: publicRoyaleView(room, A.c) });
    }
    if (room.status === "finished") return bad("انتهت هذه المعركة بالفعل", 409);
    if (room.status === "live" && Number(room.roundIndex || 0) > 0) {
      return J({ joined: false, spectator: true, message: "بدأت المعركة بالفعل — يمكنك المتابعة كمشاهد", room: publicRoyaleView(room, A.c) });
    }
    const maxP = Number(room.maxPlayers || 100);
    if (players.length >= maxP) {
      return bad("اكتمل العدد الأقصى للغرفة (" + maxP + " طالب)", 409);
    }

    const me = await fget(env, "usr", A.c, ["name", "prov", "dream"]).catch(() => null);
    players.push({
      code: A.c,
      name: String(me?.name || A.n || A.c).slice(0, 60),
      prov: String(body.prov || me?.prov || "العراق").trim().slice(0, 40) || "العراق",
      dream: String(me?.dream || "").trim().slice(0, 40),
      alive: true,
      score: 0,
      joinedAt: now,
      answeredRound: -1,
      eliminatedAtRound: null,
      lastAnswerCorrect: null,
    });
    room.players = players;
    room.govScores = recomputeRoyaleGovScores(players);
    if(!await state.save(room))continue;
    return J({ joined: true, room: publicRoyaleView(room, A.c) });
    }
    return bad("ازدحام مؤقت، حاول مرة أخرى",409);
  } finally {
    QLOCK.delete(lockKey);
  }
}

if (p === "/api/royale/answer" && req.method === "POST") {
  if (!ipRate("rya|" + A.c, 30, 60000)) return bad("طلبات كثيرة", 429);
  const roomId = String(body.roomId || "").trim();
  const roundIndex = Number(body.roundIndex);
  const selectedIndex = Number(body.selectedIndex);
  if (!roomId) return bad("معرف الغرفة مطلوب");
  if (!Number.isInteger(roundIndex) || roundIndex < 0) return bad("رقم الجولة غير صالح");

  const lockKey = "rya:" + roomId+":"+A.c;
  if (QLOCK.has(lockKey)) return bad("حاول مرة أخرى بعد لحظة", 429);
  QLOCK.add(lockKey);
  try {
    for(let attempt=0;attempt<5;attempt++){
    const now = Date.now();
    const state=await royaleSnapshot(env,roomId);
    const room=state.value;
    if (!room) return bad("الغرفة غير موجودة", 404);
    const advanced=advanceRoyaleRoom(room, now).changed;

    if (room.status !== "live") {
      if(advanced && !await state.save(room))continue;
      return bad("المعركة ليست قيد التشغيل حالياً", 409);
    }
    if (roundIndex !== Number(room.roundIndex || 0)) {
      if(advanced && !await state.save(room))continue;
      return bad("انتهت هذه الجولة بالفعل", 409);
    }

    const players = Array.isArray(room.players) ? room.players : [];
    const me = players.find((pl) => sameCode(pl.code, A.c));
    if (!me) return bad("لست مشاركاً في هذه المعركة", 403);
    if (!me.alive) return bad("تم إقصاؤك مسبقاً — تتابع الآن كمشاهد", 403);
    if (Number(me.answeredRound ?? -1) >= roundIndex) {
      return bad("تم تسجيل إجابتك لهذه الجولة مسبقاً", 409);
    }

    const q = Array.isArray(room.qs) ? room.qs[roundIndex] : null;
    if (!q) return bad("السؤال غير موجود", 404);

    if (!Number.isInteger(body.selectedIndex) || selectedIndex<0 || selectedIndex>=(q.opts?.length||0)) return bad("اختيار غير صالح");
    const isCorrect = Number.isInteger(selectedIndex) && selectedIndex === Number(q.ans);
    const totalMs = royaleRoundDurationSecs(room.roundSecs, roundIndex) * 1000;
    const remainingMs = Math.max(0, Number(room.roundEndsAt || now) - now);
    let pointsEarned = 0;

    me.answeredRound = roundIndex;
    if (isCorrect) {
      pointsEarned = 100 + Math.round((remainingMs / Math.max(1000, totalMs)) * 50);
      me.score = Number(me.score || 0) + pointsEarned;
      me.lastAnswerCorrect = true;
    } else {
      me.alive = false;
      me.eliminatedAtRound = roundIndex;
      me.lastAnswerCorrect = false;
    }

    room.govScores = recomputeRoyaleGovScores(players);
    if(!await state.save(room))continue;

    await recordRound(env,A,1,+isCorrect,pointsEarned);
    return J({
      correct: isCorrect,
      eliminated: !isCorrect,
      pointsEarned,
      totalScore: me.score,
      correctAns: q.ans,
      exp: q.exp || "",
      message: isCorrect ? "إجابة صحيحة! تأهلت للجولة التالية 🔥" : "تم إقصاؤك في هذه الجولة — يمكنك البقاء كمشاهد!",
      room: publicRoyaleView(room, A.c),
    });
    }
    return bad("ازدحام مؤقت، حاول مرة أخرى",409);
  } finally {
    QLOCK.delete(lockKey);
  }
}

if (p === "/api/royale/status" && req.method === "GET") {
  const id = String(url.searchParams.get("id") || "").trim();
  const room=await shareCurrentRead("royaleStatus:"+id,()=>id?currentRoyaleRoom(env,id):_loadOrCreateActiveRoyale(env));
  if (!room) return bad("الغرفة غير موجودة", 404);
  return J({ room: publicRoyaleView(room, A.c) });
}

if (p === "/api/royale/leaderboard" && req.method === "GET") {
  const id = String(url.searchParams.get("id") || "").trim();
  const room = id ? await fget(env, "royale", id).catch(() => null) : await _loadOrCreateActiveRoyale(env);
  if (!room) return bad("الغرفة غير موجودة", 404);
  const players = Array.isArray(room.players) ? room.players : [];
  const topPlayers = [...players]
    .sort((a, b) => {
      if (a.alive !== b.alive) return a.alive ? -1 : 1;
      return Number(b.score || 0) - Number(a.score || 0);
    })
    .slice(0, 20)
    .map((pl, idx) => ({
      rank: idx + 1,
      name: pl.name,
      prov: pl.prov || "العراق",
      dream: pl.dream || "",
      score: Number(pl.score || 0),
      alive: !!pl.alive,
      eliminatedAtRound: pl.eliminatedAtRound ?? null,
    }));
  const topGovernorates = recomputeRoyaleGovScores(players);
  return J({
    roomId: room.id,
    title: room.title,
    status: room.status,
    topPlayers,
    topGovernorates,
  });
}


