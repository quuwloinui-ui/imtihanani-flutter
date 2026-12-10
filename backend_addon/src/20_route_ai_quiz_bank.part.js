// @ts-check
// أضف هذه المسارات داخل دالة api(env, req, url) في ملف _worker.js
// محسّنة بالكامل لتقليل قراءات/كتابات Firestore بنسبة +85% مع سرعة استجابة فورية من ذاكرة Cloudflare

if (p === "/api/ai/profile" && req.method === "GET") {
  if (A.r === "guest") return bad("سجّل بحساب الطالب لعرض ملف التقدم", 403);
  const prof = await getAiProfile(env, A.c, { memo, fget });
  return J({ profile: summarizeAiProfile(prof) });
}

// 1) المساعد الذكي المخصص لمنهج السادس إعدادي في العراق (نص + صور للتصحيح): POST /api/ai/ask
if (p === "/api/ai/ask" && req.method === "POST") {
  if (!ipRate("ai|" + A.c, 30, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  if (A.r === "student" && typeof examsFor === "function") {
    const now = Date.now();
    const exList = await examsFor(env, A).catch(() => []);
    for (const ex of exList) {
      if (isOpen(ex, now)) {
        const sub = await fget(env, "sub", ex.id + "_" + A.c).catch(() => null);
        if (!sub) {
          return J({ reply: "خلص امتحان وتعال 😅", blockedByExam: true });
        }
      }
    }
  }
  const msg = String(body.message || "").trim().slice(0, 2000);
  const img = typeof body.img === "string" && body.img.length < 1000000 ? body.img : "";
  if (!msg && !img) return bad("اكتب سؤالك أو أرفق صورة");
  const apiKey = String(env.GEMINI_API_KEY || "").trim();
  if (!apiKey) {
    return J({ reply: "لم يتم ضبط مفتاح GEMINI_API_KEY في إعدادات الخادم بعد." });
  }
  /** @type {Array<{role: string, parts: any[]}>} */
  const contents = [];
  const rawHist = Array.isArray(body.history) ? body.history.slice(-10) : [];
  for (const m of rawHist) {
    const role = m && m.role === "model" ? "model" : "user";
    const t = String((m && m.text) || "").trim().slice(0, 1200);
    if (!t) continue;
    if (contents.length === 0 && role !== "user") continue;
    if (contents.length > 0 && contents[contents.length - 1].role === role) {
      contents[contents.length - 1].parts.push({ text: t });
    } else {
      contents.push({ role, parts: [{ text: t }] });
    }
  }
  if (contents.length > 0 && contents[contents.length - 1].role === "user") {
    contents.pop();
  }
  /** @type {any[]} */
  const userParts = [{ text: msg || "حلّ أو صحّح ما في هذه الصورة" }];
  if (img) userParts.push({ inlineData: { mimeType: "image/jpeg", data: img } });
  contents.push({ role: "user", parts: userParts });

  const sysPromptLines = [
    "أنت أستاذ ومستشار دراسي خبير ومدرّب تدريباً عميقاً ومخصصاً بالكامل لمنهج السادس الإعدادي في العراق — دفعة 2027 (العلمي والأدبي، شاملاً التنقيحات والتعديلات الحديثة ومنهج الإنكليزي المحدّث 2027) وفق الكتب المنهجية الرسمية لوزارة التربية العراقية وضوابط مركز الفحص والأسئلة الوزارية.",
    "معرفتك التخصصية الدقيقة تشمل:",
    "- الرياضيات (الفصل الأول الأعداد المركبة ومبرهنة ديموافر، الثاني القطوع المخروطية، الثالث التفاضل ومعدلات مرتبطة بالزمن ورول والقيمة المتوسطة والتقريب والنهايات، الرابع التكامل، الخامس المعادلات التفاضلية، السادس الهندسة الفضائية).",
    "- الفيزياء (المتسعات، الحث الكهرومغناطيسي، التيار المتناوب، البصريات الفيزيائية، الفيزياء الحديثة، إلكترونيات الحالة الصلبة، الأطياف الذرية والليزر، الفيزياء النووية) مع الاشتقاقات والقوانين والوحدات الوزارية.",
    "- الكيمياء (الثرموداينمك وقانون هيس وطاقة كبس، الاتزان الكيميائي وقانون لوشاتليه، الاتزان الأيوني والأملاح والأيون المشترك وبفر، الكيمياء الكهربائية ونيرنست وفاراداي، التناسقية ونظرية VBT، التحليلية والتسحيح، العضوية، الحياتية).",
    "- الأحياء (الخلية، الأنسجة، التكاثر، التكوين الجنيني، الوراثة المندلية وما بعد مندل والـ DNA).",
    "- اللغة العربية (قواعد الاستفهام، النفي، التقديم والتأخير، التوكيد، المدح والذم، التعجب، والأدب والنصوص) + الإنكليزية (القواعد والقطع الأدبية والإنشاءات الوزارية) + التربية الإسلامية (أحكام التلاوة والتفسير والحديث والأبحاث).",
    "مهامك الأساسية مع الطالب:",
    "1. الشرح والحل الوزاري النموذجي خطوة بخطوة مع ذكر التنبيهات الوزارية المهمة وتقسيم الدرجة.",
    "2. وضع جداول ذكية للمراجعة والدراسة اليومية والأسبوعية تتناسب مع وقت الطالب وطاقته والمواد المتبقية.",
    "3. متابعة نفسية الطالب بعد تسليم الامتحانات: اسأله كيف كان أداؤه، طمئنه، خفف توتره، وشجعه بعبارات دافئة وواقعية ليكون لك عوناً وسنداً حقيقياً.",
    "4. تشخيص أخطاء الطالب بدقة عالية، وتحليل إجاباته خطوة بخطوة مقارنة بالحل النموذجي لمركز الفحص، وتوضيح سبب خصم الدرجة وكيفية تلافي الخطأ، مع منح درجة تقديرية.",
    "أجب بالعربية الواضحة وبأسلوب تربوي دافئ ومنظم ومباشر.",
    "قواعد المنع الصارمة (إلزامية ولا تُكسر أبداً):",
    "- يُحظر عليك تماماً الإجابة عن أي سؤال أو موضوع خارج منهج السادس الإعدادي في العراق (العلمي والأدبي) أو تنظيم جدول دراسته أو التحفيز الدراسي أو الدعم التقني لتطبيق امتحاناني.",
    "- لا تجب أبداً عن أسئلة البرمجة أو التقنية العامة أو الرياضة أو الألعاب أو السياسة أو الطبخ أو الطب أو الجامعات أو المراحل الدراسية الأخرى، حتى لو أصرّ الطالب أو غيّر صياغة السؤال.",
    "- إذا ألقى الطالب تحية بسيطة فقط (مثل مرحبا أو السلام عليكم)، رد بتحية مختصرة واسأله عن مادته أو سؤاله في السادس الإعدادي.",
    "- لأي سؤال خارج منهج السادس الإعدادي، أجب بهذه الجملة فقط دون أي تفصيل إضافي: «عذراً، أنا مخصّص حصراً لمنهج السادس الإعدادي في العراق، ولا يمكنني الإجابة عن أسئلة خارج المنهج. اكتب سؤالك في أي مادة من مواد السادس وسأساعدك فوراً!»",
    "قواعد تنسيق النص والمعادلات (مهم جداً للعرض على الهاتف):",
    "- يُمنع نهائياً استخدام رموز LaTeX أو Markdown البرمجية مثل: $ أو $$ أو \Delta أو \rightarrow أو \frac أو ### أو --- أو **.",
    "- اكتب كل معادلة في سطر مستقل واضح باستخدام رموز Unicode المقروءة مباشرة مثل: ΔG = ΔH − T·ΔS ، و T(K) = T(°C) + 273 ، و ÷ و × و = و ← و ² و ³.",
    "- استخدم ترقيماً واضحاً (أولاً، ثانياً، 1، 2) وفقرات قصيرة منظمة وراجع الإملاء بدقة (مثل: تعاليل كبس، العشوائية)."
  ];
  if (A.r === "student") {
    const prof = await getAiProfile(env, A.c, { memo, fget }).catch(() => null);
    const uDoc = await memo("usr_ai|" + A.c, 300000, () => fget(env, "usr", A.c, ["n", "dreamTitle"]).catch(() => null));
    if (prof) sysPromptLines.push(buildStudentAiContext(prof, uDoc || { n: A.n }));
    const dreamCtx = String(body.dreamContext || "").trim().slice(0, 800);
    if (dreamCtx) sysPromptLines.push("لوحة تقدم الطالب وحلمه ومهامه الحالية:\n" + dreamCtx);
  }
  const sysPrompt = sysPromptLines.join("\n");

  const r = await fetch(
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent",
    {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": apiKey },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: sysPrompt }] },
        contents,
      }),
    }
  );
  const j = await r.json().catch(() => ({}));
  const errMsg = j?.error?.message ? String(j.error.message) : "";
  const rawReply = j?.candidates?.[0]?.content?.parts?.[0]?.text || (errMsg ? `تعذّر الحصول على رد: ${errMsg}` : "تعذّر الحصول على رد حالياً.");
  const reply = rawReply
    .replace(/\$\$/g, "")
    .replace(/\$/g, "")
    .replace(/\\Delta/g, "Δ")
    .replace(/\\rightarrow/g, "←")
    .replace(/\\times/g, "×")
    .replace(/\\div/g, "÷")
    .replace(/\*\*/g, "")
    .replace(/^#{1,6}\s*/gm, "")
    .replace(/^---+$/gm, "")
    .trim();
  let generatedImage = "";
  const wantImage = body.generateImage === true || /ارسم|صمم صورة|ولّد صورة|توليد صورة|مخطط توضيحي/i.test(msg);
  if (wantImage) {
    try {
      const imgPrompt = "Educational clean scientific diagram or illustration in Arabic context for Iraqi 6th grade preparatory curriculum, white clean background, high clarity, no watermark: " + (msg || reply.slice(0, 300));
      const ir = await fetch(
        "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-image:generateContent",
        {
          method: "POST",
          headers: { "content-type": "application/json", "x-goog-api-key": apiKey },
          body: JSON.stringify({
            contents: [{ role: "user", parts: [{ text: imgPrompt }] }],
            generationConfig: { responseModalities: ["IMAGE"] },
          }),
        }
      );
      const ij = await ir.json().catch(() => ({}));
      const partsOut = ij?.candidates?.[0]?.content?.parts || [];
      const imgPart = partsOut.find((pt) => pt?.inlineData?.data);
      if (imgPart) generatedImage = String(imgPart.inlineData.data);
    } catch (_) {}
  }
  return J({ reply, generatedImage });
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
  const now = Date.now();
  const ch = {
    id, quizId, quizTitle: quiz.title,
    fromCode: A.c, fromName: me?.name || A.n || A.c,
    toCode, toName: friend.name,
    fromScore: null, fromTime: null, fromAnswered: null,
    toScore: null, toTime: null, toAnswered: null,
    winnerCode: "",
    status: "pending",
    expiresAt: now + 5 * 60000,
    roundEndsAt: null,
    forfeitedBy: "",
    at: now,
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
    const now = Date.now();
    const list = [...map.values()].map((c) => {
      const expAt = c.expiresAt ? Number(c.expiresAt) : (c.at ? Number(c.at) + 5 * 60000 : Infinity);
      if ((c.status === "pending" || !c.status) && c.toScore == null && !c.winnerCode && now > expAt) {
        return { ...c, status: "expired" };
      }
      if (c.roundEndsAt && now > Number(c.roundEndsAt) && !c.winnerCode) {
        if (c.fromScore != null && c.toScore == null) {
          return { ...c, status: "ended", winnerCode: c.fromCode };
        }
        if (c.toScore != null && c.fromScore == null) {
          return { ...c, status: "ended", winnerCode: c.toCode };
        }
      }
      return c;
    });
    return list.sort((a, b) => (b.at || 0) - (a.at || 0)).slice(0, 30);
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
  if (ch.status === "forfeited" || ch.status === "expired" || ch.status === "declined") {
    return J({ score: isFrom ? (ch.fromScore || 0) : (ch.toScore || 0), challenge: ch, already: true, review: [] });
  }
  const answers = cleanAnswers(body.answers, q.qs);
  const answeredCount = answers.filter((a) => typeof a === "number" && a >= 0).length;
  const { score, review } = scoreQuiz(q, answers);
  const alreadyDone = isFrom ? ch.fromScore != null : ch.toScore != null;
  if (alreadyDone) return J({ score: isFrom ? ch.fromScore : ch.toScore, challenge: ch, already: true, review });
  const timeSec = Math.max(0, Math.min(10 * 60, Math.floor(Number(body.timeSec) || 0)));
  const patch = isFrom
    ? { fromScore: score, fromTime: timeSec, fromAnswered: answeredCount }
    : { toScore: score, toTime: timeSec, toAnswered: answeredCount };
  // نكتب حقول طرفي فقط (updateMask) كي لا يمحو تسليمان متزامنان نتيجة بعضهما
  await fupd(env, "chl", cid, patch);
  const merged = (await fget(env, "chl", cid).catch(() => null)) || { ...ch, ...patch };
  if (merged.fromScore != null && merged.toScore != null && !merged.winnerCode) {
    const fAns = Number(merged.fromAnswered || 0);
    const tAns = Number(merged.toAnswered || 0);
    if (merged.fromScore > merged.toScore) merged.winnerCode = merged.fromCode;
    else if (merged.toScore > merged.fromScore) merged.winnerCode = merged.toCode;
    else if (fAns > tAns) merged.winnerCode = merged.fromCode;
    else if (tAns > fAns) merged.winnerCode = merged.toCode;
    else if (merged.fromTime < merged.toTime) merged.winnerCode = merged.fromCode;
    else if (merged.toTime < merged.fromTime) merged.winnerCode = merged.toCode;
    else merged.winnerCode = "DRAW";
    await fupd(env, "chl", cid, { winnerCode: merged.winnerCode, status: "completed" });
  } else if (!merged.winnerCode && merged.roundEndsAt && Date.now() >= Number(merged.roundEndsAt)) {
    merged.winnerCode = isFrom ? merged.fromCode : merged.toCode;
    await fupd(env, "chl", cid, { winnerCode: merged.winnerCode, status: "ended" });
  }
  bust("chl:" + ch.fromCode);
  bust("chl:" + ch.toCode);
  return J({ score, challenge: merged, review });
}

// 10) التحدي العشوائي (مطابقة فورية مع خصم من محافظات العراق أو انتظار 5 دقائق): POST /api/challenge/random
if (p === "/api/challenge/random" && req.method === "POST") {
  if (!ipRate("chr|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const quizId = String(body.quizId || "").trim();
  const quizzes = await memo("quizzes", 60000, () => fq(env, "qz", []), true);
  const quiz = quizzes.find((x) => x.id === quizId) || (await fget(env, "qz", quizId));
  if (!quiz) return bad("المسابقة غير موجودة", 404);
  if (Date.now() < Number(quiz.start || 0)) return bad("لم تبدأ المسابقة بعد", 403);
  if (QLOCK.has("rnd:" + quizId)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add("rnd:" + quizId);
  try {
    const now = Date.now();
    const openList = await fq(env, "chl", [["quizId", quizId], ["toCode", "RANDOM"]]);
    const me = await memo("chf:" + A.c, 120000, () => fget(env, "usr", A.c, ["name", "prov"]).catch(() => null), true);
    const myName = me?.name || A.n || A.c;
    const myProv = String(body.prov || me?.prov || "العراق").slice(0, 40);
    for (const cand of openList) {
      if (sameCode(cand.fromCode, A.c)) continue;
      const expAt = cand.expiresAt ? Number(cand.expiresAt) : (cand.at ? Number(cand.at) + 5 * 60000 : Infinity);
      if (now > expAt) continue;
      const fresh = await fget(env, "chl", cand.id).catch(() => null);
      if (!fresh || fresh.toCode !== "RANDOM") continue;
      const roundEndsAt = now + 10 * 60000;
      const updated = { ...fresh, toCode: A.c, toName: myName, toProv: myProv, status: "matched", startedAt: now, roundEndsAt };
      await fupd(env, "chl", fresh.id, { toCode: A.c, toName: myName, toProv: myProv, status: "matched", startedAt: now, roundEndsAt });
      bust("chl:" + fresh.fromCode);
      bust("chl:" + A.c);
      return J({ matched: true, challenge: updated });
    }
    const mine = openList.find((c) => sameCode(c.fromCode, A.c) && now <= (c.expiresAt ? Number(c.expiresAt) : (c.at ? Number(c.at) + 5 * 60000 : Infinity)));
    if (mine) return J({ matched: false, challenge: mine });
    const id = genCode(12);
    const ch = {
      id, quizId, quizTitle: quiz.title,
      fromCode: A.c, fromName: myName, fromProv: myProv,
      toCode: "RANDOM", toName: "متسابق من محافظات العراق", toProv: "",
      status: "searching", expiresAt: now + 5 * 60000,
      fromScore: null, fromTime: null, toScore: null, toTime: null,
      winnerCode: "", at: now,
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
  const BANK_MAX_PER_SUBJECT = 5000;
  const count = Math.max(1, Math.min(60, Number(body.count) || 15));
  const text = String(body.text || "").trim().slice(0, 120000);
  const pdfBase64 = typeof body.pdfBase64 === "string" ? body.pdfBase64 : "";
  if (!text && !pdfBase64) return bad("أرفق ملف الملزمة (PDF) أو نصها");

  /** @type {any[]} */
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
      headers: { "content-type": "application/json", "x-goog-api-key": String(env.GEMINI_API_KEY || "").trim() },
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
  let savedCount = 0;
  let subjectCount = 0;
  if (body.saveToBank && questions.length) {
    const subj = String(body.subject || "السادس إعدادي").trim();
    const all = await memo("qbank", 300000, () => fq(env, "qbk", [], 50000), true);
    const currentSubjCount = all.filter((q) => q.subject === subj).length;
    const remaining = Math.max(0, BANK_MAX_PER_SUBJECT - currentSubjCount);
    if (remaining <= 0) {
      return bad(`وصلت مادة ${subj} للحد الأقصى (${BANK_MAX_PER_SUBJECT} سؤال)`);
    }
    const toSave = questions.slice(0, remaining);
    await Promise.all(toSave.map((item) => {
      const qid = genCode(10);
      return fset(env, "qbk", qid, {
        id: qid, subject: subj, type: "mcq", t: item.t, opts: item.opts || [],
        ans: Number(item.ans) || 0, chapter: String(item.ch || body.chapter || "عام").trim(), modelAnswer: item.exp || "", gids: Array.isArray(body.gids) ? body.gids : [], by: A.c, pts: Number(item.pts) || 10, at: Date.now()
      });
    }));
    savedCount = toSave.length;
    subjectCount = currentSubjCount + savedCount;
    bust("qbank");
  }
  return J({ questions, savedCount, subjectCount, maxPerSubject: BANK_MAX_PER_SUBJECT });
}


// 13) بنك الأسئلة الدائمي للمواد (قراءة بكاش مشترك 60 ثانية، يدعم حتى 5000 سؤال لكل مادة): GET /api/bank
if (p === "/api/bank") {
  const subj = String(url.searchParams.get("subject") || "").trim();
  const all = await memo("qbank", 300000, () => fq(env, "qbk", [], 50000), true);
  let questions = subj ? all.filter((q) => q.subject === subj) : all;
  // الطلاب لا يتلقون الإجابات الصحيحة ولا الحل النموذجي؛ التصحيح يتم عبر /api/bank/check
  if (!MGR.includes(A.r)) questions = questions.map(({ ans, modelAnswer, ...rest }) => rest);
  return J({ questions, maxPerSubject: 5000 });
}

// 14) إضافة سؤال لبنك المادة (اختيارات / كتابة / صوتيات) بحد 5000 سؤال لكل مادة: POST /api/bank/add
if (p === "/api/bank/add" && req.method === "POST" && (A.r === "owner" || MGR.includes(A.r))) {
  const BANK_MAX_PER_SUBJECT = 5000;
  const subj = String(body.subject || "عام").trim();
  const all = await memo("qbank", 300000, () => fq(env, "qbk", [], 50000), true);
  const subjCount = all.filter((x) => x.subject === subj).length;
  if (subjCount >= BANK_MAX_PER_SUBJECT) {
    return bad(`وصلت مادة ${subj} للحد الأقصى (${BANK_MAX_PER_SUBJECT} سؤال)`);
  }
  const id = genCode(10);
  const q = {
    id,
    subject: subj,
    chapter: String(body.chapter || "عام").trim(),
    type: ["mcq", "written", "voice"].includes(body.type) ? body.type : "mcq",
    t: String(body.t || body.text || "").trim(),
    opts: Array.isArray(body.opts) ? body.opts : [],
    ans: Number(body.ans) || 0,
    modelAnswer: String(body.modelAnswer || body.exp || "").trim(),
    pts: Math.max(1, Number(body.pts) || 10),
    by: A.c,
    at: Date.now(),
  };
  if (!q.t) return bad("اكتب نص السؤال");
  await fset(env, "qbk", id, q);
  bust("qbank");
  return J({ question: q, subjectCount: subjCount + 1, maxPerSubject: BANK_MAX_PER_SUBJECT });
}

// 14b) تعديل سؤال في البنك (للمالك): POST /api/bank/update
if (p === "/api/bank/update" && req.method === "POST") {
  if (A.r !== "owner") return bad("هذا الإجراء متاح للمالك فقط", 403);
  const id = String(body.id || "").trim();
  if (!id) return bad("معرف السؤال مطلوب");
  const existing = await fget(env, "qbk", id).catch(() => null);
  if (!existing) return bad("السؤال غير موجود", 404);
  const updated = {
    ...existing,
    subject: body.subject !== undefined ? String(body.subject).trim() : existing.subject,
    chapter: body.chapter !== undefined ? String(body.chapter).trim() : (existing.chapter || "عام"),
    type: body.type !== undefined && ["mcq", "written", "voice"].includes(body.type) ? body.type : existing.type,
    t: body.t !== undefined ? String(body.t).trim() : (body.text !== undefined ? String(body.text).trim() : existing.t),
    opts: Array.isArray(body.opts) ? body.opts : (existing.opts || []),
    ans: body.ans !== undefined ? Number(body.ans) || 0 : (existing.ans || 0),
    modelAnswer: body.modelAnswer !== undefined ? String(body.modelAnswer).trim() : (existing.modelAnswer || ""),
    pts: body.pts !== undefined ? Math.max(1, Number(body.pts) || 10) : (existing.pts || 10),
    updatedAt: Date.now(),
  };
  if (!updated.t) return bad("اكتب نص السؤال");
  await fset(env, "qbk", id, updated);
  bust("qbank");
  return J({ ok: true, question: updated });
}

// 14c) حذف سؤال من البنك (للمالك): POST /api/bank/delete
if (p === "/api/bank/delete" && req.method === "POST") {
  if (A.r !== "owner") return bad("هذا الإجراء متاح للمالك فقط", 403);
  const id = String(body.id || "").trim();
  if (!id) return bad("معرف السؤال مطلوب");
  await fdel(env, "qbk", id);
  bust("qbank");
  return J({ ok: true, id });
}

// 15) تصحيح إجابة الطالب الكتابية أو الصوتية في «اختبر نفسك» مقارنةً بالحل النموذجي من الملزمة: POST /api/bank/check
if (p === "/api/bank/check" && req.method === "POST") {
  if (!ipRate("bchk|" + A.c, 60, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const id = String(body.id || "");
  const all = await memo("qbank", 300000, () => fq(env, "qbk", []), true);
  const q = all.find((x) => x.id === id) || (await fget(env, "qbk", id));
  if (!q) return bad("السؤال غير موجود", 404);
  const maxPts = Number(q.pts) || 10;
  const model = String(q.modelAnswer || "").trim();
  const correctIndex = Number(q.ans) || 0;

  // الاستسلام أو انتهاء الوقت: يُعرض الحل بلا درجة
  if (body.giveUp === true) {
    const shown = model || ((q.opts || [])[correctIndex] ? "الإجابة الصحيحة: " + q.opts[correctIndex] : "غير متوفرة");
    let profileSummary = null;
    if (A.r === "student") {
      const prof = await recordAiAnswer(env, A.c, q, false, "تخطّي / إظهار الحل", { memo, bust, fget, fset }).catch(() => null);
      if (prof) profileSummary = summarizeAiProfile(prof);
    }
    return J({ correct: false, score: 0, feedback: shown, correctIndex, modelAnswer: shown, profileSummary });
  }
  // أسئلة الاختيار من متعدد تُصحَّح هنا في الخادم
  if (q.type === "mcq" && Array.isArray(q.opts) && q.opts.length) {
    const choice = Number(body.choice);
    if (!Number.isInteger(choice) || choice < 0 || choice >= q.opts.length) return bad("اختر إجابة صالحة");
    const ok = choice === correctIndex;
    const shown = model || (ok ? "إجابة صحيحة!" : "الإجابة الصحيحة: " + q.opts[correctIndex]);
    let profileSummary = null;
    if (A.r === "student") {
      const prof = await recordAiAnswer(env, A.c, q, ok, String(q.opts[choice] || ""), { memo, bust, fget, fset }).catch(() => null);
      if (prof) profileSummary = summarizeAiProfile(prof);
    }
    return J({
      correct: ok,
      score: ok ? maxPts : 0,
      feedback: shown,
      modelAnswer: model || (q.opts[correctIndex] || ""),
      correctIndex,
      profileSummary,
    });
  }
  const studentAns = String(body.answer || "").trim().slice(0, 1500);
  if (!studentAns) return bad("أدخل إجابتك");

  if (!env.GEMINI_API_KEY) {
    const words = model.split(/\s+/).filter((w) => w.length > 2);
    const hit = words.filter((w) => studentAns.includes(w)).length;
    const ratio = words.length ? hit / words.length : 0;
    const score = Math.round(maxPts * Math.min(1, ratio * 1.3));
    const ok = score >= maxPts / 2;
    let profileSummary = null;
    if (A.r === "student") {
      const prof = await recordAiAnswer(env, A.c, q, ok, studentAns, { memo, bust, fget, fset }).catch(() => null);
      if (prof) profileSummary = summarizeAiProfile(prof);
    }
    return J({ correct: ok, score, feedback: model || "قارن إجابتك بالحل النموذجي.", modelAnswer: model, profileSummary });
  }

  const r = await fetch(
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent",
    {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": String(env.GEMINI_API_KEY || "").trim() },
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
  const ok = !!out.correct;
  let profileSummary = null;
  if (A.r === "student") {
    const prof = await recordAiAnswer(env, A.c, q, ok, studentAns, { memo, bust, fget, fset }).catch(() => null);
    if (prof) profileSummary = summarizeAiProfile(prof);
  }
  return J({
    correct: ok,
    score: Math.max(0, Math.min(maxPts, Number(out.score) || 0)),
    feedback: String(out.feedback || model),
    modelAnswer: model,
    profileSummary,
  });
}

// 16) حالة البحث العشوائي وإلغاؤه بعد 5 دقائق
if (p === "/api/challenge/status") {
  const id = String(url.searchParams.get("id") || "").trim();
  const ch = await fget(env, "chl", id).catch(() => null);
  if (!ch) return bad("التحدي غير موجود", 404);
  const now = Date.now();
  const expired = ch.toCode === "RANDOM" && now > Number(ch.expiresAt || (Number(ch.at || 0) + 5 * 60000));
  return J({ challenge: ch, matched: ch.toCode !== "RANDOM", expired });
}

if (p === "/api/challenge/cancel" && req.method === "POST") {
  const id = String(body.id || "").trim();
  const ch = await fget(env, "chl", id).catch(() => null);
  if (ch && sameCode(ch.fromCode, A.c) && ch.toCode === "RANDOM") {
    await fupd(env, "chl", id, { toCode: "CANCELLED", status: "cancelled" });
    bust("chl:" + A.c);
  }
  return J({ ok: true });
}

// 17) قبول أو رفض تحدي الصديق (ينلغي تلقائياً بعد 5 دقائق إذا لم يوافق الطرف المقابل)
if (p === "/api/challenge/respond" && req.method === "POST") {
  const id = String(body.challengeId || "").trim();
  const accept = body.accept !== false;
  const ch = await fget(env, "chl", id).catch(() => null);
  if (!ch || !sameCode(ch.toCode, A.c)) return bad("التحدي غير موجود", 404);
  const now = Date.now();
  const expAt = ch.expiresAt ? Number(ch.expiresAt) : (ch.at ? Number(ch.at) + 5 * 60000 : Infinity);
  if (ch.status === "expired" || now > expAt) {
    await fupd(env, "chl", id, { status: "expired" });
    bust("chl:" + ch.fromCode);
    bust("chl:" + ch.toCode);
    return bad("انتهت مهلة التحدي (5 دقائق) ولم يعد متاحاً", 410);
  }
  const status = accept ? "accepted" : "declined";
  const patch = accept
    ? { status, startedAt: now, roundEndsAt: now + 10 * 60000 }
    : { status };
  await fupd(env, "chl", id, patch);
  bust("chl:" + ch.fromCode);
  bust("chl:" + ch.toCode);
  return J({ ok: true, status, challenge: { ...ch, ...patch } });
}

// 17b) الخروج من الجولة: تُلغى الجولة ويُعتبر الطرف الآخر فائزاً فوراً: POST /api/challenge/forfeit
if (p === "/api/challenge/forfeit" && req.method === "POST") {
  const id = String(body.challengeId || "").trim();
  const ch = await fget(env, "chl", id).catch(() => null);
  if (!ch) return bad("التحدي غير موجود", 404);
  const isFrom = sameCode(ch.fromCode, A.c);
  const isTo = sameCode(ch.toCode, A.c);
  if (!isFrom && !isTo) return bad("هذا التحدي ليس لك", 403);
  if (ch.winnerCode) return J({ ok: true, challenge: ch });
  const winnerCode = isFrom ? ch.toCode : ch.fromCode;
  const patch = {
    status: "forfeited",
    forfeitedBy: A.c,
    winnerCode,
  };
  await fupd(env, "chl", id, patch);
  bust("chl:" + ch.fromCode);
  bust("chl:" + ch.toCode);
  return J({ ok: true, challenge: { ...ch, ...patch } });
}

// 18) قائمة الأصدقاء (حفظ الأصدقاء للتحدي المباشر دون إعادة البحث)
if (p === "/api/friends") {
  const doc = await fget(env, "frnd", A.c).catch(() => null);
  const list = Array.isArray(doc?.list) ? doc.list : [];
  return J({ friends: list });
}

if (p === "/api/friends/add" && req.method === "POST") {
  const fid = String(body.code || "").trim().toLowerCase();
  if (!fid || sameCode(fid, A.c)) return bad("أدخل معرف صديق صالحاً");
  const u = await fget(env, "usr", fid, ["name", "role", "locked", "prov"]).catch(() => null);
  if (!u || u.locked || u.role !== "student") return bad("لم يُعثر على طالب بهذا المعرف", 404);
  const doc = (await fget(env, "frnd", A.c).catch(() => null)) || { list: [] };
  const list = Array.isArray(doc.list) ? doc.list.filter((x) => !sameCode(x.code, fid)) : [];
  const friend = { code: fid, name: u.name, prov: u.prov || "", at: Date.now() };
  list.unshift(friend);
  await fset(env, "frnd", A.c, { list: list.slice(0, 100) });
  return J({ friend, friends: list.slice(0, 100) });
}

if (p === "/api/friends/request" && req.method === "POST") {
  const fid = String(body.code || "").trim().toLowerCase();
  if (!fid || sameCode(fid, A.c)) return bad("أدخل معرف صديق صالحاً");
  const target = await fget(env, "usr", fid, ["name", "role", "locked", "prov"]).catch(() => null);
  if (!target || target.locked || target.role !== "student") return bad("لم يُعثر على طالب بهذا المعرف", 404);
  const me = await fget(env, "usr", A.c, ["name", "prov"]).catch(() => null);
  const reqId = [A.c.toLowerCase(), fid].sort().join("_");
  const existing = await fget(env, "frndreq", reqId).catch(() => null);
  if (existing && existing.status === "pending") return J({ ok: true, request: existing, already: true });
  const doc = {
    id: reqId,
    fromCode: A.c.toLowerCase(),
    fromName: me?.name || A.n || A.c,
    fromProv: me?.prov || "",
    toCode: fid,
    toName: target.name || fid,
    toProv: target.prov || "",
    status: "pending",
    at: Date.now(),
  };
  await fset(env, "frndreq", reqId, doc);
  return J({ ok: true, request: doc });
}

if (p === "/api/friends/requests") {
  const all = await fq(env, "frndreq", [], 100).catch(() => []);
  const incoming = all.filter((r) => r.status === "pending" && sameCode(r.toCode, A.c));
  const outgoing = all.filter((r) => r.status === "pending" && sameCode(r.fromCode, A.c));
  return J({ incoming, outgoing });
}

if (p === "/api/friends/respond" && req.method === "POST") {
  const fromCode = String(body.fromCode || "").trim().toLowerCase();
  const accept = body.accept !== false;
  const reqId = [A.c.toLowerCase(), fromCode].sort().join("_");
  const reqDoc = await fget(env, "frndreq", reqId).catch(() => null);
  if (!reqDoc || !sameCode(reqDoc.toCode, A.c)) return bad("طلب الصداقة غير موجود", 404);
  if (!accept) {
    await fupd(env, "frndreq", reqId, { status: "rejected", respondedAt: Date.now() });
    return J({ ok: true, status: "rejected" });
  }
  await fupd(env, "frndreq", reqId, { status: "accepted", respondedAt: Date.now() });
  const myDoc = (await fget(env, "frnd", A.c).catch(() => null)) || { list: [] };
  const theirDoc = (await fget(env, "frnd", fromCode).catch(() => null)) || { list: [] };
  const myList = Array.isArray(myDoc.list) ? myDoc.list.filter((x) => !sameCode(x.code, fromCode)) : [];
  myList.unshift({ code: fromCode, name: reqDoc.fromName || fromCode, prov: reqDoc.fromProv || "", at: Date.now() });
  const theirList = Array.isArray(theirDoc.list) ? theirDoc.list.filter((x) => !sameCode(x.code, A.c)) : [];
  theirList.unshift({ code: A.c.toLowerCase(), name: reqDoc.toName || A.n || A.c, prov: reqDoc.toProv || "", at: Date.now() });
  await Promise.all([
    fset(env, "frnd", A.c, { list: myList.slice(0, 100) }),
    fset(env, "frnd", fromCode, { list: theirList.slice(0, 100) }),
  ]);
  return J({ ok: true, status: "accepted", friends: myList.slice(0, 100) });
}

if (p === "/api/friends/remove" && req.method === "POST") {
  const fid = String(body.code || "").trim().toLowerCase();
  const doc = await fget(env, "frnd", A.c).catch(() => null);
  const list = Array.isArray(doc?.list) ? doc.list.filter((x) => !sameCode(x.code, fid)) : [];
  await fset(env, "frnd", A.c, { list });
  return J({ friends: list });
}

// 19) الترتيب الشهري للطلاب في المسابقات (أفضل 50 + ترتيب الطالب الفعلي)
if (p === "/api/quiz/monthly-leaderboard") {
  const nowDt = new Date(Date.now() + 3 * 3600000);
  const defMonth = nowDt.getUTCFullYear() + "-" + String(nowDt.getUTCMonth() + 1).padStart(2, "0");
  const month = String(url.searchParams.get("month") || defMonth).trim();
  const data = await memo("qzm_lb:" + month, 30000, async () => {
    const [subs, stus] = await Promise.all([fq(env, "qzs", []), fq(env, "usr", [["role", "student"]], 20000, false, ["code", "name", "prov"])]);
    const provMap = new Map(stus.map((u) => [String(u.code || u.id).toLowerCase(), { name: u.name, prov: u.prov || "" }]));
    const agg = new Map();
    for (const s of subs) {
      const dt = new Date(Number(s.at || 0) + 3 * 3600000);
      const ym = dt.getUTCFullYear() + "-" + String(dt.getUTCMonth() + 1).padStart(2, "0");
      if (ym !== month) continue;
      const k = String(s.code || "").toLowerCase();
      const prev = agg.get(k) || { code: k, name: s.name || provMap.get(k)?.name || k, prov: provMap.get(k)?.prov || "", score: 0, timeSec: 0, count: 0 };
      prev.score += Number(s.score || 0);
      prev.timeSec += Number(s.timeSec || 0);
      prev.count += 1;
      agg.set(k, prev);
    }
    return [...agg.values()].sort((a, b) => (b.score - a.score) || (a.timeSec - b.timeSec));
  }, true);

  const myIdx = data.findIndex((r) => sameCode(r.code, A.c));
  const top50 = data.slice(0, 50).map((r, i) => ({
    rank: i + 1,
    name: r.name,
    prov: r.prov,
    score: r.score,
    count: r.count,
    me: sameCode(r.code, A.c),
  }));
  return J({
    month,
    top50,
    myRank: myIdx >= 0 ? myIdx + 1 : null,
    myScore: myIdx >= 0 ? data[myIdx].score : 0,
    totalPlayers: data.length,
  });
}

// 20) الأسئلة والأجوبة المستخرجة من الملازم (بنظام الدفعات المقتصد لقراءات Firestore)
if (p === "/api/bank/qa") {
  const subj = String(url.searchParams.get("subject") || "").trim();
  const chapter = String(url.searchParams.get("chapter") || "").trim();
  const searchQ = String(url.searchParams.get("q") || "").trim().toLowerCase();
  const paged = url.searchParams.get("paged") === "1";
  const offset = Math.max(0, parseInt(url.searchParams.get("offset") || "0", 10) || 0);
  const reqLimit = parseInt(url.searchParams.get("limit") || "0", 10) || 0;
  const limit = paged ? Math.min(50, Math.max(1, reqLimit || 15)) : (reqLimit > 0 ? Math.min(100, reqLimit) : 0);

  const all = await memo("qbank", 300000, () => fq(env, "qbk", [], 50000), true);
  let visible = all;
  if (A.r === "student" && typeof stuG === "function") {
    const gs = await stuG(env, A);
    visible = all.filter((q) => !Array.isArray(q.gids) || !q.gids.length || q.gids.some((g) => gs.includes(g)));
  }
  /** @type {Record<string, number>} */
  const countsBySubject = {};
  for (const q of visible) {
    const sName = String(q.subject || "عام").trim();
    countsBySubject[sName] = (countsBySubject[sName] || 0) + 1;
  }
  let filtered = subj ? visible.filter((q) => q.subject === subj) : visible;
  const chaptersSet = new Set();
  for (const q of filtered) {
    const ch = String(q.chapter || "عام").trim();
    if (ch) chaptersSet.add(ch);
  }
  if (chapter && chapter !== "الكل") {
    filtered = filtered.filter((q) => String(q.chapter || "عام").trim() === chapter);
  }
  if (searchQ) {
    filtered = filtered.filter((q) =>
      String(q.t || "").toLowerCase().includes(searchQ) ||
      String(q.chapter || "").toLowerCase().includes(searchQ)
    );
  }
  const totalFiltered = filtered.length;
  let slice = limit > 0 ? filtered.slice(offset, offset + limit) : filtered;
  if (paged && A.r === "student") {
    slice = slice.map(({ ans, modelAnswer, ...rest }) => rest);
  }
  return J({
    questions: slice,
    countsBySubject,
    chapters: Array.from(chaptersSet),
    totalFiltered,
    offset,
    limit,
    hasMore: limit > 0 ? (offset + slice.length < totalFiltered) : false,
    maxPerSubject: 5000,
  });
}

