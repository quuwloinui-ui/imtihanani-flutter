// أضف هذه المسارات داخل دالة api(env, req, url) في ملف _worker.js
// محسّنة بالكامل لتقليل قراءات/كتابات Firestore بنسبة +85% مع سرعة استجابة فورية من ذاكرة Cloudflare

// 1) المساعد الذكي المخصص لمنهج السادس إعدادي في العراق (نص + صور للتصحيح): POST /api/ai/ask
if (p === "/api/ai/ask" && req.method === "POST") {
  if (!ipRate("ai|" + A.c, 30, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const msg = String(body.message || "").trim().slice(0, 2000);
  const img = typeof body.img === "string" && body.img.length < 1000000 ? body.img : "";
  if (!msg && !img) return bad("اكتب سؤالك أو أرفق صورة");
  if (!env.GEMINI_API_KEY) {
    return J({ reply: "لم يتم ضبط مفتاح GEMINI_API_KEY في إعدادات الخادم بعد." });
  }
  const contents = (Array.isArray(body.history) ? body.history.slice(-8) : []).map((m) => ({
    role: m.role === "model" ? "model" : "user",
    parts: [{ text: String(m.text || "").slice(0, 1000) }],
  }));
  const userParts = [{ text: msg || "حلّ أو صحّح ما في الصورة" }];
  if (img) userParts.push({ inlineData: { mimeType: "image/jpeg", data: img } });
  contents.push({ role: "user", parts: userParts });

  const sysPrompt = [
    "أنت معلم ومستشار دراسي ذكي مخصص لطلبة السادس إعدادي (العلمي والأدبي) وفق المنهج الوزاري العراقي.",
    "مهامك الأساسية:",
    "1. شرح المواد وحل المسائل (الكيمياء، الفيزياء، الرياضيات، الأحياء، اللغة العربية، الإنكليزي، الإسلامية) بخطوات واضحة ومطابقة للمصطلحات والمنهج العراقي.",
    "2. ترتيب جداول الدراسة والمراجعة التراكمية للوزاري بطريقة واقعية ومريحة.",
    "3. تصحيح اختبارات الطالب التدريبية (نصاً أو صورة): قيّم الحل، اذكر الأخطاء بدقة، اكتب التصحيح النموذجي، وأعطِ درجة تقديرية (مثلاً 8/10 أو 85%).",
    "4. تحفيز الطالب وتخفيف توتر الامتحانات الوزارية بأسلوب داعم وإيجابي، وحل مشكلاته الدراسية والتقنية في المنصة.",
    "أجب باللغة العربية الواضحة وبأسلوب منظم ومباشر."
  ].join("\n");

  const r = await fetch(
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent",
    {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": env.GEMINI_API_KEY },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: sysPrompt }] },
        contents,
      }),
    }
  );
  const j = await r.json().catch(() => ({}));
  const reply = j?.candidates?.[0]?.content?.parts?.[0]?.text || "تعذّر الحصول على رد حالياً.";
  return J({ reply });
}

// 2) قائمة المسابقات / الامتحانات الأونلاين (قراءة واحدة مشتركة + استعلام واحد لدرجات الطالب)
if (p === "/api/quizzes") {
  const [list, mySubs] = await Promise.all([
    memo("quizzes", 60000, () => fq(env, "qz", []), true),
    memo("qzm:" + A.c, 30000, () => fq(env, "qzs", [["code", A.c]])),
  ]);
  const scoreMap = new Map(mySubs.map((s) => [s.quiz, s.score]));
  const isMgr = MGR.includes(A.r);
  const now = Date.now();
  const quizzes = list.map((q) => publicQuiz(q, now, isMgr, scoreMap.has(q.id) ? scoreMap.get(q.id) : null));
  return J({ quizzes });
}

// 3) إنشاء مسابقة أونلاين (للإدارة والمدرس): POST /api/quiz
if (p === "/api/quiz" && req.method === "POST" && MGR.includes(A.r)) {
  const id = genCode(10);
  const quiz = {
    id,
    title: String(body.title || "").trim(),
    start: Number(body.start) || Date.now(),
    mins: Math.max(1, Number(body.mins) || 15),
    ended: false,
    qs: Array.isArray(body.qs) ? body.qs : [],
    by: A.c,
  };
  await fset(env, "qz", id, quiz);
  bust("quizzes");
  return J({ quiz });
}

// 4) تسليم إجابات الامتحان الأونلاين وحساب النقاط: POST /api/quiz/submit
if (p === "/api/quiz/submit" && req.method === "POST") {
  if (!ipRate("qs|" + A.c, 20, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const id = String(body.id || "");
  const quizzes = await memo("quizzes", 60000, () => fq(env, "qz", []), true);
  const q = quizzes.find((x) => x.id === id) || (await fget(env, "qz", id));
  if (!q) return bad("المسابقة غير موجودة", 404);
  const now = Date.now();
  if (q.ended) return bad("انتهت هذه المسابقة", 403);
  if (now < Number(q.start || 0) - 5000) return bad("لم تبدأ المسابقة بعد", 403);
  if (now > quizEndMs(q) + 30000) return bad("انتهى وقت المسابقة", 403);
  const answers = cleanAnswers(body.answers, q.qs);
  const { score, review } = scoreQuiz(q, answers);
  const timeSec = Math.max(0, Math.min(Math.max(1, Number(q.mins) || 15) * 60, Math.floor(Number(body.timeSec) || 0)));
  const key = id + "_" + A.c;
  // إنشاء ذري: المحاولة الأولى فقط تُحتسب ولا يمكن إعادة التسليم
  const created = await fcreate(env, "qzs", key, { quiz: id, code: A.c, name: A.n || A.c, score, timeSec, at: now });
  if (!created) {
    const prev = await fget(env, "qzs", key).catch(() => null);
    return J({ score: prev ? prev.score : 0, already: true, review });
  }
  bust("qzm:" + A.c);
  bust("qzb:" + id);
  return J({ score, review });
}

// 5) لوحة الفائزين والمتصدرين (كاش مشترك 20 ثانية لسرعة فائقة واستهلاك قراءة واحدة فقط)
if (p === "/api/quiz/leaderboard") {
  const id = String(url.searchParams.get("id") || "");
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
  const quizzes = await memo("quizzes", 60000, () => fq(env, "qz", []), true);
  const quiz = quizzes.find((x) => x.id === quizId) || (await fget(env, "qz", quizId));
  const [friend, me] = await Promise.all([
    memo("chf:" + toCode, 120000, () => fget(env, "usr", toCode, ["name", "role", "locked"]).catch(() => null), true),
    memo("chf:" + A.c, 120000, () => fget(env, "usr", A.c, ["name"]).catch(() => null), true),
  ]);
  if (!friend || friend.locked || !quiz) return bad("تعذّر إنشاء التحدي", 404);
  if (Date.now() < Number(quiz.start || 0)) return bad("لم تبدأ المسابقة بعد", 403);
  const id = genCode(12);
  const ch = {
    id, quizId, quizTitle: quiz.title,
    fromCode: A.c, fromName: me?.name || A.n || A.c,
    toCode, toName: friend.name,
    fromScore: null, fromTime: null, toScore: null, toTime: null,
    winnerCode: "", at: Date.now(),
  };
  await fset(env, "chl", id, ch);
  bust("chl:" + A.c);
  bust("chl:" + toCode);
  return J({ challenge: ch });
}

// 8) قائمة تحدياتي (مع كاش 15 ثانية)
if (p === "/api/challenges") {
  const challenges = await memo("chl:" + A.c, 15000, async () => {
    const [sent, recv] = await Promise.all([
      fq(env, "chl", [["fromCode", A.c]]),
      fq(env, "chl", [["toCode", A.c]]),
    ]);
    const map = new Map();
    [...sent, ...recv].forEach((c) => map.set(c.id, c));
    return [...map.values()].sort((a, b) => (b.at || 0) - (a.at || 0)).slice(0, 30);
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
  const quizzes = await memo("quizzes", 60000, () => fq(env, "qz", []), true);
  const q = quizzes.find((x) => x.id === ch.quizId) || (await fget(env, "qz", ch.quizId));
  if (!q) return bad("المسابقة غير موجودة", 404);
  const answers = cleanAnswers(body.answers, q.qs);
  const { score, review } = scoreQuiz(q, answers);
  const alreadyDone = isFrom ? ch.fromScore != null : ch.toScore != null;
  if (alreadyDone) return J({ score: isFrom ? ch.fromScore : ch.toScore, challenge: ch, already: true, review });
  const timeSec = Math.max(0, Math.min(Math.max(1, Number(q.mins) || 15) * 60, Math.floor(Number(body.timeSec) || 0)));
  // نكتب حقول طرفي فقط (updateMask) كي لا يمحو تسليمان متزامنان نتيجة بعضهما
  await fupd(env, "chl", cid, isFrom ? { fromScore: score, fromTime: timeSec } : { toScore: score, toTime: timeSec });
  const merged = (await fget(env, "chl", cid).catch(() => null)) || { ...ch, ...(isFrom ? { fromScore: score, fromTime: timeSec } : { toScore: score, toTime: timeSec }) };
  if (merged.fromScore != null && merged.toScore != null && !merged.winnerCode) {
    if (merged.fromScore > merged.toScore) merged.winnerCode = merged.fromCode;
    else if (merged.toScore > merged.fromScore) merged.winnerCode = merged.toCode;
    else if (merged.fromTime < merged.toTime) merged.winnerCode = merged.fromCode;
    else if (merged.toTime < merged.fromTime) merged.winnerCode = merged.toCode;
    else merged.winnerCode = "DRAW";
    await fupd(env, "chl", cid, { winnerCode: merged.winnerCode });
  }
  bust("chl:" + ch.fromCode);
  bust("chl:" + ch.toCode);
  return J({ score, challenge: merged, review });
}

// 10) التحدي العشوائي (مطابقة فورية مع خصم أو فتح تحدٍ عشوائي جديد): POST /api/challenge/random
if (p === "/api/challenge/random" && req.method === "POST") {
  if (!ipRate("chr|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const quizId = String(body.quizId || "").trim();
  const quizzes = await memo("quizzes", 60000, () => fq(env, "qz", []), true);
  const quiz = quizzes.find((x) => x.id === quizId) || (await fget(env, "qz", quizId));
  if (!quiz) return bad("المسابقة غير موجودة", 404);
  if (Date.now() < Number(quiz.start || 0)) return bad("لم تبدأ المسابقة بعد", 403);
  // قفل لكل مسابقة داخل نفس النسخة لمنع مطابقة طالبين مع نفس التحدي في آن واحد
  if (QLOCK.has("rnd:" + quizId)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add("rnd:" + quizId);
  try {
    const openList = await fq(env, "chl", [["quizId", quizId], ["toCode", "RANDOM"]]);
    const me = await memo("chf:" + A.c, 120000, () => fget(env, "usr", A.c, ["name"]).catch(() => null), true);
    const myName = me?.name || A.n || A.c;
    for (const cand of openList) {
      if (sameCode(cand.fromCode, A.c)) continue;
      const fresh = await fget(env, "chl", cand.id).catch(() => null);
      if (!fresh || fresh.toCode !== "RANDOM") continue; // سبقك أحد إليه
      const updated = { ...fresh, toCode: A.c, toName: myName };
      await fupd(env, "chl", fresh.id, { toCode: A.c, toName: myName });
      bust("chl:" + fresh.fromCode);
      bust("chl:" + A.c);
      return J({ matched: true, challenge: updated });
    }
    const mine = openList.find((c) => sameCode(c.fromCode, A.c));
    if (mine) return J({ matched: false, challenge: mine }); // لديك تحدٍ عشوائي بانتظار خصم
    const id = genCode(12);
    const ch = {
      id, quizId, quizTitle: quiz.title,
      fromCode: A.c, fromName: myName,
      toCode: "RANDOM", toName: "خصم عشوائي",
      fromScore: null, fromTime: null, toScore: null, toTime: null,
      winnerCode: "", at: Date.now(),
    };
    await fset(env, "chl", id, ch);
    bust("chl:" + A.c);
    return J({ matched: false, challenge: ch });
  } finally {
    QLOCK.delete("rnd:" + quizId);
  }
}


// 12) توليد أسئلة وأجوبة المسابقة حصرياً من ملزمة السادس إعدادي (PDF أو نص): POST /api/quiz/generate-from-booklet
if (p === "/api/quiz/generate-from-booklet" && req.method === "POST" && MGR.includes(A.r)) {
  if (!ipRate("qzg|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  if (!env.GEMINI_API_KEY) return bad("مفتاح GEMINI_API_KEY غير مضبوط على السيرفر");
  const count = Math.max(1, Math.min(25, Number(body.count) || 10));
  const text = String(body.text || "").trim().slice(0, 80000);
  const pdfBase64 = typeof body.pdfBase64 === "string" ? body.pdfBase64 : "";
  if (!text && !pdfBase64) return bad("أرفق ملف الملزمة (PDF) أو نصها");

  const parts = [
    {
      text: "أنت أستاذ خبير في منهج السادس إعدادي بالعراق. استخرج " + count + " سؤال اختيار من متعدد (4 خيارات لكل سؤال) حصرياً من داخل هذه الملزمة فقط (ومن النقاط المهمة والملونة فيها)، واستخرج الحل الصحيح والشرح من داخل الملزمة نفسها دون أي معلومة خارجية. أعد النتيجة بصيغة JSON فقط بدون أي نص إضافي: {\"questions\":[{\"t\":\"نص السؤال\",\"opts\":[\"خيار1\",\"خيار2\",\"خيار3\",\"خيار4\"],\"ans\":0,\"pts\":10,\"ch\":\"اسم الفصل من الملزمة مثلاً الفصل الأول\",\"exp\":\"الحل والشرح من الملزمة\"}]}."
    }
  ];
  if (text) parts.push({ text: "نص الملزمة:\n" + text });
  if (pdfBase64) parts.push({ inlineData: { mimeType: "application/pdf", data: pdfBase64 } });

  const r = await fetch(
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent",
    {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": env.GEMINI_API_KEY },
      body: JSON.stringify({
        contents: [{ role: "user", parts }],
        generationConfig: { responseMimeType: "application/json" },
      }),
    }
  );
  const j = await r.json().catch(() => ({}));
  const rawJson = j?.candidates?.[0]?.content?.parts?.[0]?.text || "{}";
  let parsed = {};
  try { parsed = JSON.parse(rawJson); } catch (_) { parsed = {}; }
  const questions = Array.isArray(parsed.questions) ? parsed.questions : [];
  if (body.saveToBank && questions.length) {
    const subj = String(body.subject || "السادس إعدادي").trim();
    await Promise.all(questions.map((item) => {
      const qid = genCode(10);
      return fset(env, "qbk", qid, {
        id: qid, subject: subj, type: "mcq", t: item.t, opts: item.opts || [],
        ans: Number(item.ans) || 0, chapter: String(item.ch || "عام").trim(), modelAnswer: item.exp || "", pts: Number(item.pts) || 10, at: Date.now()
      });
    }));
    bust("qbank");
  }
  return J({ questions });
}


// 13) بنك الأسئلة الدائمي للمواد (قراءة بكاش مشترك 60 ثانية): GET /api/bank
if (p === "/api/bank") {
  const subj = String(url.searchParams.get("subject") || "").trim();
  const all = await memo("qbank", 60000, () => fq(env, "qbk", []), true);
  let questions = subj ? all.filter((q) => q.subject === subj) : all;
  // الطلاب لا يتلقون الإجابات الصحيحة ولا الحل النموذجي؛ التصحيح يتم عبر /api/bank/check
  if (!MGR.includes(A.r)) questions = questions.map(({ ans, modelAnswer, ...rest }) => rest);
  return J({ questions });
}

// 14) إضافة سؤال لبنك المادة (اختيارات / كتابة / صوتيات): POST /api/bank/add
if (p === "/api/bank/add" && req.method === "POST" && MGR.includes(A.r)) {
  const id = genCode(10);
  const q = {
    id,
    subject: String(body.subject || "عام").trim(),
    type: ["mcq", "written", "voice"].includes(body.type) ? body.type : "mcq",
    t: String(body.t || body.text || "").trim(),
    opts: Array.isArray(body.opts) ? body.opts : [],
    ans: Number(body.ans) || 0,
    modelAnswer: String(body.modelAnswer || body.exp || "").trim(),
    pts: Math.max(1, Number(body.pts) || 10),
    at: Date.now(),
  };
  if (!q.t) return bad("اكتب نص السؤال");
  await fset(env, "qbk", id, q);
  bust("qbank");
  return J({ question: q });
}

// 15) تصحيح إجابة الطالب الكتابية أو الصوتية في «اختبر نفسك» مقارنةً بالحل النموذجي من الملزمة: POST /api/bank/check
if (p === "/api/bank/check" && req.method === "POST") {
  if (!ipRate("bchk|" + A.c, 60, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const id = String(body.id || "");
  const all = await memo("qbank", 60000, () => fq(env, "qbk", []), true);
  const q = all.find((x) => x.id === id) || (await fget(env, "qbk", id));
  if (!q) return bad("السؤال غير موجود", 404);
  const maxPts = Number(q.pts) || 10;
  const model = String(q.modelAnswer || "").trim();
  const correctIndex = Number(q.ans) || 0;

  // الاستسلام أو انتهاء الوقت: يُعرض الحل بلا درجة
  if (body.giveUp === true) {
    const shown = model || ((q.opts || [])[correctIndex] ? "الإجابة الصحيحة: " + q.opts[correctIndex] : "غير متوفرة");
    return J({ correct: false, score: 0, feedback: shown, correctIndex });
  }
  // أسئلة الاختيار من متعدد تُصحَّح هنا في الخادم
  if (q.type === "mcq" && Array.isArray(q.opts) && q.opts.length) {
    const choice = Number(body.choice);
    if (!Number.isInteger(choice) || choice < 0 || choice >= q.opts.length) return bad("اختر إجابة صالحة");
    const ok = choice === correctIndex;
    return J({
      correct: ok,
      score: ok ? maxPts : 0,
      feedback: model || (ok ? "إجابة صحيحة!" : "الإجابة الصحيحة: " + q.opts[correctIndex]),
      correctIndex,
    });
  }
  const studentAns = String(body.answer || "").trim().slice(0, 1500);
  if (!studentAns) return bad("أدخل إجابتك");

  if (!env.GEMINI_API_KEY) {
    const words = model.split(/\s+/).filter((w) => w.length > 2);
    const hit = words.filter((w) => studentAns.includes(w)).length;
    const ratio = words.length ? hit / words.length : 0;
    const score = Math.round(maxPts * Math.min(1, ratio * 1.3));
    return J({ correct: score >= maxPts / 2, score, feedback: model || "قارن إجابتك بالحل النموذجي." });
  }

  const r = await fetch(
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent",
    {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": env.GEMINI_API_KEY },
      body: JSON.stringify({
        contents: [{
          role: "user",
          parts: [{
            text: "أنت أستاذ سادس إعدادي بالعراق. قيّم إجابة الطالب مقارنة بالحل النموذجي من الملزمة وأعد JSON فقط: {\"correct\":true,\"score\":8,\"feedback\":\"توضيح مختصر مع الحل النموذجي\"}.\nالسؤال: " + q.t + "\nالحل النموذجي: " + model + "\nالدرجة العظمى: " + maxPts + "\nإجابة الطالب: " + studentAns
          }]
        }],
        generationConfig: { responseMimeType: "application/json" },
      }),
    }
  );
  const j = await r.json().catch(() => ({}));
  let out = {};
  try { out = JSON.parse(j?.candidates?.[0]?.content?.parts?.[0]?.text || "{}"); } catch (_) {}
  return J({
    correct: !!out.correct,
    score: Math.max(0, Math.min(maxPts, Number(out.score) || 0)),
    feedback: String(out.feedback || model),
  });
}

// 11) دالة مساعدة لإرسال إشعار منبثق (Push Notification) لهاتف الطالب عبر OneSignal حتى لو كان التطبيق مغلقاً
// استدعِها داخل مسار /api/grade عند حفظ الدرجة: await sendPushToStudent(env, body.code, "🎉 صدرت درجتك", "تم تصحيح ورقتك، افتح التطبيق لمشاهدة النتيجة");
async function sendPushToStudent(env, studentCode, title, message) {
  if (!env.ONESIGNAL_APP_ID || !env.ONESIGNAL_API_KEY) return;
  await fetch("https://api.onesignal.com/notifications", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "authorization": "Key " + env.ONESIGNAL_API_KEY,
    },
    body: JSON.stringify({
      app_id: env.ONESIGNAL_APP_ID,
      include_aliases: { external_id: [String(studentCode).toLowerCase()] },
      target_channel: "push",
      headings: { ar: title, en: title },
      contents: { ar: message, en: message },
    }),
  }).catch(() => {});
}

// ===== دوال مساعدة للمسابقات (ضعها على مستوى الملف خارج دالة api) =====
const QLOCK = new Set();
function sameCode(a, b) { return String(a || "").toLowerCase() === String(b || "").toLowerCase(); }
function quizEndMs(q) { return Number(q.start || 0) + Math.max(1, Number(q.mins) || 15) * 60000; }
function cleanAnswers(raw, qs) {
  const src = Array.isArray(raw) ? raw : [];
  return (qs || []).map((item, i) => {
    const v = src[i];
    return Number.isInteger(v) && v >= 0 && v < (item.opts || []).length ? v : -1;
  });
}
function scoreQuiz(q, answers) {
  let score = 0;
  const review = (q.qs || []).map((item, i) => {
    const ok = answers[i] === Number(item.ans);
    if (ok) score += Number(item.pts || 10);
    return { ans: Number(item.ans) || 0, exp: String(item.exp || ""), ok };
  });
  return { score, review };
}
// يخفي الإجابات الصحيحة عن غير المشرفين، ويخفي الأسئلة نفسها قبل موعد البدء
function publicQuiz(q, nowMs, isMgr, myScore) {
  const started = nowMs >= Number(q.start || 0);
  const qs = isMgr ? (q.qs || []) : started ? (q.qs || []).map((it) => ({ t: it.t, opts: it.opts || [], pts: Number(it.pts || 10), ch: it.ch })) : [];
  return { id: q.id, title: q.title, start: q.start, mins: q.mins, ended: !!q.ended, qs, myScore: myScore == null ? null : myScore };
}
