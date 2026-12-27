// ============================================================================
// 3) غزو الخريطة — احتلال المحافظات في المنهج (Iraq Territory Conquest)
// ============================================================================

async function _loadConquestMap(env) {
  const snapshot=await versionedDoc(env,"conquest","iraq_map");
  const adv=advanceConquestState(snapshot.value||defaultConquestState(), Date.now());
  return {state:adv.state,save:snapshot.save,changed:adv.changed};
}

if (p === "/api/conquest/map" && req.method === "GET") {
  const me = await fget(env, "usr", A.c, ["prov"]).catch(() => null);
  const {state,save,changed} = await _loadConquestMap(env);
  if(changed) await save(state);
  return J({ conquest: publicConquestView(state, A.c, me?.prov || "") });
}

if (p === "/api/conquest/launch" && req.method === "POST") {
  if (!ipRate("cql|" + A.c, 8, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const targetProv = String(body.targetProv || "").trim();
  const subject = String(body.subject || "الفيزياء").trim().slice(0, 60);
  const slot=conquestWindow();
  if(!slot.open)return bad("الغارة المقبلة عند بداية فترة الثلاث ساعات",409);
  if(A.r!=="student")return bad("للطلاب فقط",403);

  if (!IRAQ_GOVERNORATES.includes(targetProv)) {
    return bad("المحافظة المستهدفة غير صالحة");
  }

  const me = await fget(env, "usr", A.c, ["name", "prov"]).catch(() => null);
  let attackerProv = String(me?.prov || "").trim();
  if (!IRAQ_GOVERNORATES.includes(attackerProv)) {
    return bad("يجب تحديد محافظتك أولاً لشن الغزو العلمي");
  }
  if(body.attackerProv&&body.attackerProv!==attackerProv)return bad("المحافظة لا تطابق الحساب",403);

  const lockKey = "cql:iraq_map";
  if (QLOCK.has(lockKey)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add(lockKey);
  try {
    const {state,save} = await _loadConquestMap(env);
    const ter = state.territories[targetProv];
    const reclaim=attackerProv===targetProv;
    if(reclaim&&ter?.controllerProv!==targetProv)attackerProv=ter.controllerProv;
    if(state.history.some(h=>h.targetProv===targetProv&&h.start===slot.start))return bad("انتهت غارة هذه الفترة",409);
    if (!reclaim && ter && ter.controllerProv === attackerProv || attackerProv===targetProv) {
      return bad("محافظتك تسيطر على هذه المحافظة بالفعل!", 409);
    }
    if (state.activeInvasions.some((i) => i.targetProv === targetProv && i.status === "active")) {
      return bad("هذه المحافظة تحت الهجوم حالياً!", 409);
    }

    const pool = await _getCurriculumTrapPool(env, subject);
    if(!pool.length||Date.now()>=slot.end)return bad("لا تتوفر غارة الآن",409);
    const qs = buildBalancedTournamentQuestions(pool, 10);
    const now = Date.now();
    const invId = "inv-" + genCode(8).toLowerCase();
    const inv = {
      id: invId,
      attackerProv,
      attackerName: reclaim ? "حامية "+attackerProv : String(me?.name || A.n || attackerProv).slice(0, 50),
      targetProv,
      subject,
      attackerScore: 0,
      defenderScore: 0,
      fighters: [],
      qs,
      status: "active",
      createdAt: now,
      start:slot.start, endsAt:slot.end,
    };
    state.activeInvasions.push(inv);
    if(!await save(state))return bad("تغيّرت الخريطة، أعد المحاولة",409);

    if (body.notify !== false) {
      try {
        await sendPushToTopic(
          env,
          "students_conquest_"+IRAQ_GOVERNORATES.indexOf(targetProv),
          `🚨 ${targetProv} تحت الهجوم في ${subject}!`,
          `فريق ${attackerProv} يشن غزواً علمياً على ${targetProv} — ادخل الآن للدفاع عن علم محافظتك!`,
          { type: "conquest", invasionId: invId, targetProv, attackerProv, subject }
        );
      } catch (_) {}
    }

    return J({ launched: true, invasionId: invId, conquest: publicConquestView(state, A.c, me.prov) });
  } finally {
    QLOCK.delete(lockKey);
  }
}

if (p === "/api/conquest/fight" && req.method === "POST") {
  if (!ipRate("cqf|" + A.c, 25, 60000)) return bad("طلبات كثيرة", 429);
  const invasionId = String(body.invasionId || "").trim();
  const answers = body.answers && typeof body.answers === "object" ? body.answers : {};
  if (!invasionId) return bad("معرف الغزو مطلوب");

  const lockKey = "cqf:" + invasionId;
  if (QLOCK.has(lockKey)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add(lockKey);
  try {
    const me = await fget(env, "usr", A.c, ["name", "prov"]).catch(() => null);
    const myProv = String(me?.prov || "").trim();
    const {state,save} = await _loadConquestMap(env);
    const inv = state.activeInvasions.find((i) => i.id === invasionId);
    if (!inv || inv.status !== "active") {
      return bad("هذه المعركة غير نشطة أو انتهى وقتها", 409);
    }

    if (Array.isArray(inv.fighters) && inv.fighters.some((f) => sameCode(f.code, A.c))) {
      return bad("شاركت في هذه المعركة مسبقاً", 409);
    }

    if(A.r!=="student"||![inv.targetProv,inv.attackerProv].includes(myProv))return bad("شارك مع محافظتك فقط",403);
    const side=myProv===inv.targetProv?"defender":"attacker";
    if(body.side&&body.side!==side)return bad("لا يمكن تغيير الفريق",403);
    let score = 0;
    for (const q of (inv.qs || [])) {
      const g = gradeTournamentQuestion(q, answers[q.id]);
      score += g.pts;
    }

    if (side === "attacker") {
      inv.attackerScore = Number(inv.attackerScore || 0) + score;
    } else {
      inv.defenderScore = Number(inv.defenderScore || 0) + score;
    }
    inv.fighters = Array.isArray(inv.fighters) ? inv.fighters : [];
    inv.fighters.push({
      code: A.c,
      name: String(me?.name || A.n || A.c).slice(0, 50),
      prov: myProv,
      side,
      score,
    });

    if(!await save(state))return bad("تغيّرت الخريطة، أعد المحاولة",409);
    await recordRound(env,A,inv.qs.filter(x=>answers[x.id]!=null).length,inv.qs.filter(x=>gradeTournamentQuestion(x,answers[x.id]).correct).length,score);
    return J({ score, side, conquest: publicConquestView(state, A.c, myProv) });
  } finally {
    QLOCK.delete(lockKey);
  }
}

if (p === "/api/conquest/resolve" && req.method === "POST") {
  if (!ADM.includes(A.r)) return bad("حسم المعركة إدارياً للمدير والمالك فقط", 403);
  const invasionId = String(body.invasionId || "").trim();
  const {state,save} = await _loadConquestMap(env);
  const inv = state.activeInvasions.find((i) => i.id === invasionId);
  if (!inv) return bad("المعركة غير موجودة", 404);
  inv.endsAt = Date.now() - 1;
  const adv = advanceConquestState(state, Date.now());
  if(!await save(adv.state))return bad("تغيّرت الخريطة",409);
  return J({ resolved: true, conquest: publicConquestView(adv.state, A.c, "") });
}

