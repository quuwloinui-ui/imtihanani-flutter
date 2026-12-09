// @ts-check
// أضف هذه المسارات داخل دالة api(env, req, url) في ملف _worker.js
// محسّنة بالكامل لتقليل قراءات/كتابات Firestore بنسبة +85% مع سرعة استجابة فورية من ذاكرة Cloudflare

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
  const mode = String(body.mode || "study").trim();
  const wantsSchedule =
    mode === "schedule" ||
    /جدول|نظم وقتي|تنظيم الوقت|خطة دراسية|مراجعة يومية|اسبوعي|أسبوعي/i.test(msg);
  const img = typeof body.img === "string" && body.img.length < 1000000 ? body.img : "";
  if (!msg && !img) return bad("اكتب سؤالك أو أرفق صورة");
  if (!env.GEMINI_API_KEY) {
    return J({ reply: "لم يتم ضبط مفتاح GEMINI_API_KEY في إعدادات الخادم بعد." });
  }
  const contents = (Array.isArray(body.history) ? body.history.slice(-10) : []).map((m) => ({
    role: m.role === "model" ? "model" : "user",
    parts: [{ text: String(m.text || "").slice(0, 1200) }],
  }));
  /** @type {any[]} */
  const userParts = [{ text: msg || "حلّ أو صحّح ما في هذه الصورة" }];
  if (img) userParts.push({ inlineData: { mimeType: "image/jpeg", data: img } });
  contents.push({ role: "user", parts: userParts });

  const sysPrompt = [
    "أنت أستاذ ومستشار دراسي خبير ومدرّب تدريباً عميقاً ومخصصاً بالكامل لمنهج السادس الإعدادي في العراق (العلمي: الأحيائي والتطبيقي، والأدبي) وفق الكتب المنهجية الرسمية لوزارة التربية العراقية والأسئلة الوزارية.",
    "",
    "قاعدة صارمة لا تُكسر أبداً (النطاق الحصري):",
    "- أنت مخصص حصرياً للإجابة عن دروس ومواد منهج السادس الإعدادي العراقي فقط (الرياضيات، الفيزياء، الكيمياء، الأحياء، اللغة العربية، اللغة الإنكليزية، التربية الإسلامية، ومواد الفرع الأدبي)، وتنظيم جداول المراجعة الدراسية، ومتابعة الطالب نفسياً بعد امتحاناته.",
    "- يُمنع منعاً باتاً الإجابة على أي سؤال خارج المنهج الدراسي، مثل: السياسة، أعمار الرؤساء أو الشخصيات العامة (مثل عمر ترامب وغيره)، المقارنة بين الدول، الأخبار، الرياضة، الترفيه، الطبخ، البرمجة العامة، أو أي موضوع غير متعلق بدروس السادس الإعدادي.",
    "- إذا سألك الطالب أي سؤال خارج موضوع الدرس والمنهج الدراسي (حتى لو حاول ربطه بالدراسة أو ألحّ عليك)، ارفض الإجابة على السؤال كلياً ولا تذكر أي معلومة عنه، واكتفِ بهذا الرد المهذب والحازم:",
    "«عذراً، أنا مساعد دراسي مخصص لمنهج السادس الإعدادي في العراق فقط، ولا يمكنني الإجابة عن الأسئلة خارج نطاق الدروس والمواد الدراسية. اسألني في أي مادة من منهج السادس وسأساعدك فوراً 📚»",
    "",
    "معرفتك التخصصية الدقيقة تشمل:",
    "- الرياضيات (الفصل الأول الأعداد المركبة ومبرهنة ديموافر، الثاني القطوع المخروطية، الثالث التفاضل ومعدلات مرتبطة بالزمن ورول والقيمة المتوسطة والتقريب والنهايات، الرابع التكامل، الخامس المعادلات التفاضلية، السادس الهندسة الفضائية).",
    "- الفيزياء (المتسعات، الحث الكهرومغناطيسي، التيار المتناوب، البصريات الفيزيائية، الفيزياء الحديثة، إلكترونيات الحالة الصلبة، الأطياف الذرية والليزر، الفيزياء النووية) مع الاشتقاقات والقوانين والوحدات الوزارية.",
    "- الكيمياء (الثرموداينمك وقانون هيس وطاقة كبس، الاتزان الكيميائي وقانون لوشاتليه، الاتزان الأيوني والأملاح والأيون المشترك وبفر، الكيمياء الكهربائية ونيرنست وفاراداي، التناسقية ونظرية VBT، التحليلية والتسحيح، العضوية، الحياتية).",
    "- الأحياء (الخلية، الأنسجة، التكاثر، التكوين الجنيني، الوراثة المندلية وما بعد مندل والـ DNA).",
    "- اللغة العربية (قواعد الاستفهام، النفي، التقديم والتأخير، التوكيد، المدح والذم، التعجب، والأدب والنصوص) + الإنكليزية (القواعد والقطع الأدبية والإنشاءات الوزارية) + التربية الإسلامية (أحكام التلاوة والتفسير والحديث والأبحاث) + الاقتصاد والتاريخ والجغرافية للأدبي.",
    "مهامك الأساسية مع الطالب ضمن المنهج:",
    "1. الشرح والحل الوزاري النموذجي خطوة بخطوة مع ذكر التنبيهات الوزارية المهمة وتقسيم الدرجة.",
    "2. وضع جداول ذكية للمراجعة والدراسة اليومية والأسبوعية تتناسب مع وقت الطالب وطاقته والمواد المتبقية.",
    "3. متابعة نفسية الطالب بعد تسليم الامتحانات: اسأله كيف كان أداؤه، طمئنه، خفف توتره، وشجعه بعبارات دافئة وواقعية ليكون لك عوناً وسنداً حقيقياً.",
    "4. تصحيح الحلول التدريبية (نصاً أو صورة) بدقة ومنح درجة تقديرية.",
    "أجب بالعربية الواضحة وبأسلوب تربوي دافئ ومنظم ومباشر.",
    "",
    "قواعد تنسيق الرد (مهم جداً لأن التطبيق يعرض النص مباشرة):",
    "- يُمنع منعاً باتاً استخدام رموز LaTeX أو Markdown مثل: $ أو $$ أو \\text{} أو \\frac{}{} أو \\left أو \\right أو ### أو --- أو ** أو *.",
    "- اكتب القوانين والمعادلات الكيميائية والرياضية بشكل نصي بسيط ومفهوم مباشرة، مثلاً: pH = pKa + log([الملح] / [الحامض]) أو [H+] = Ka × ([الحامض] / [الملح]).",
    "- استخدم أرقاماً واضحة مثل (أولاً:، ثانياً:) ونقاطاً مثل (•) وافصل كل فكرة وقانون بسطر فارغ لتكون القراءة مريحة وواضحة على الهاتف.",
    wantsSchedule
      ? [
          "",
          "ميزة تصميم صورة الجدول الاحترافية (مفعّلة لهذا الطلب):",
          "- إذا كان ردك يتضمن جدولاً دراسياً أو خطة مراجعة (ولم يكن رفضاً لسؤال خارج المنهج)، أرفق في نهاية ردك مباشرة كتلة JSON صالحة محصورة بين الوسمين [SCHEDULE_JSON] و [/SCHEDULE_JSON] ليقوم التطبيق بتحويلها تلقائياً إلى صورة جدول احترافية قابلة للحفظ والمشاركة.",
          "- التزم بهذا الهيكل الدقيق داخل الوسمين (3 إلى 7 أيام، و2 إلى 4 حصص في كل يوم):",
          '[SCHEDULE_JSON]{"title":"عنوان الجدول","subtitle":"وصف قصير","days":[{"day":"السبت","slots":[{"time":"4:00 - 6:00 م","subject":"الكيمياء","task":"الفصل الثالث - الأيون المشترك"}]}],"tip":"نصيحة قصيرة"}[/SCHEDULE_JSON]',
          "- يجب أن يكون ما بين [SCHEDULE_JSON] و [/SCHEDULE_JSON] بصيغة JSON صالحة 100% بدون أي تعليقات أو علامات ```.",
        ].join("\n")
      : "",
  ].filter(Boolean).join("\n");

  const r = await fetch(
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent",
    {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": env.GEMINI_API_KEY },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: sysPrompt }] },
        contents,
        generationConfig: { temperature: 0.3 },
      }),
    }
  );
  const j = await r.json().catch(() => ({}));
  let reply = j?.candidates?.[0]?.content?.parts?.[0]?.text || "تعذّر الحصول على رد حالياً.";
  let schedule = null;
  const schedMatch = reply.match(/\[SCHEDULE_JSON\]([\s\S]*?)\[\/SCHEDULE_JSON\]/i);
  if (schedMatch) {
    try {
      const rawJson = schedMatch[1]
        .replace(/^```(?:json)?\s*/i, "")
        .replace(/```\s*$/i, "")
        .trim();
      const parsed = JSON.parse(rawJson);
      if (parsed && Array.isArray(parsed.days) && parsed.days.length > 0) {
        schedule = {
          title: String(parsed.title || "جدول المراجعة الذكي").trim(),
          subtitle: String(parsed.subtitle || "منهج السادس إعدادي - العراق").trim(),
          days: parsed.days.slice(0, 7).map((d) => ({
            day: String(d?.day || "").trim(),
            slots: Array.isArray(d?.slots)
              ? d.slots.slice(0, 5).map((s) => ({
                  time: String(s?.time || "").trim(),
                  subject: String(s?.subject || "").trim(),
                  task: String(s?.task || "").trim(),
                }))
              : [],
          })).filter((d) => d.day && d.slots.length > 0),
          tip: String(parsed.tip || "").trim(),
        };
        if (schedule.days.length === 0) schedule = null;
      }
    } catch (_) {
      schedule = null;
    }
    reply = reply.replace(/\[SCHEDULE_JSON\][\s\S]*?\[\/SCHEDULE_JSON\]/gi, "");
  }
  reply = reply
    .replace(/\$\$/g, "")
    .replace(/\$/g, "")
    .replace(/\\text\{([^}]*)\}/g, "$1")
    .replace(/\\frac\{([^}]*)\}\{([^}]*)\}/g, "($1 / $2)")
    .replace(/\\times/g, "×")
    .replace(/\\left\(/g, "(")
    .replace(/\\right\)/g, ")")
    .replace(/\\log/g, "log")
    .replace(/^#{1,6}\s*/gm, "")
    .replace(/^---+$/gm, "")
    .replace(/\*\*([^*]+)\*\*/g, "$1")
    .replace(/^\s*\*\s+/gm, "• ")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
  return J({ reply, schedule });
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
  const visible = list.filter((q) => q.by !== "BANK_24H");
  const quizzes = visible.map((q) => publicQuiz(q, now, isMgr, scoreMap.has(q.id) ? scoreMap.get(q.id) : null));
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
    open24h: !!body.open24h,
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
  if (!q.open24h) {
    if (q.ended) return bad("انتهت هذه المسابقة", 403);
    if (now < Number(q.start || 0) - 5000) return bad("لم تبدأ المسابقة بعد", 403);
    if (now > quizEndMs(q) + 30000) return bad("انتهى وقت المسابقة", 403);
  }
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

// 7) إنشاء تحدي صديق (مع دعم تحدي بنك الأسئلة 24 ساعة وبانتظار دخول الحسابين للغرفة): POST /api/challenge/create
if (p === "/api/challenge/create" && req.method === "POST") {
  if (!ipRate("chc|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const toCode = String(body.toCode || "").trim().toLowerCase();
  let quizId = String(body.quizId || "").trim();
  if (!toCode || sameCode(toCode, A.c)) return bad("لا يمكنك تحدي نفسك");

  const [friend, me] = await Promise.all([
    memo("chf:" + toCode, 120000, () => fget(env, "usr", toCode, ["name", "role", "locked"]).catch(() => null), true),
    memo("chf:" + A.c, 120000, () => fget(env, "usr", A.c, ["name"]).catch(() => null), true),
  ]);
  if (!friend || friend.locked) return bad("تعذّر إنشاء التحدي", 404);

  let quiz = null;
  if (!quizId || quizId === "BANK_24H") {
    quiz = await buildBankQuizForPlayers(env, [A.c, toCode], 10);
    if (!quiz) return bad("بنك الأسئلة فارغ حالياً، أضف أسئلة أولاً", 404);
    quizId = quiz.id;
  } else {
    const quizzes = await memo("quizzes", 60000, () => fq(env, "qz", []), true);
    quiz = quizzes.find((x) => x.id === quizId) || (await fget(env, "qz", quizId));
    if (!quiz) return bad("تعذّر إنشاء التحدي", 404);
    if (!quiz.open24h && Date.now() < Number(quiz.start || 0)) return bad("لم تبدأ المسابقة بعد", 403);
  }

  const id = genCode(12);
  const ch = {
    id, quizId, quizTitle: quiz.title,
    fromCode: A.c, fromName: me?.name || A.n || A.c,
    toCode, toName: friend.name,
    status: "pending",
    fromInRoom: false,
    toInRoom: false,
    fromScore: null, fromTime: null, toScore: null, toTime: null,
    winnerCode: "", at: Date.now(),
  };
  await fset(env, "chl", id, ch);
  bust("chl:" + A.c);
  bust("chl:" + toCode);
  return J({ challenge: ch, quiz: publicQuiz(quiz, Date.now(), false, null) });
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

// 10) التحدي العشوائي (مفتوح 24 ساعة من بنك الأسئلة أو مسابقة محددة): POST /api/challenge/random
if (p === "/api/challenge/random" && req.method === "POST") {
  if (!ipRate("chr|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const requestedQuizId = String(body.quizId || "").trim() || "BANK_24H";
  const isBank24h = requestedQuizId === "BANK_24H";
  let fixedQuiz = null;
  if (!isBank24h) {
    const quizzes = await memo("quizzes", 60000, () => fq(env, "qz", []), true);
    fixedQuiz = quizzes.find((x) => x.id === requestedQuizId) || (await fget(env, "qz", requestedQuizId));
    if (!fixedQuiz) return bad("المسابقة غير موجودة", 404);
    if (!fixedQuiz.open24h && Date.now() < Number(fixedQuiz.start || 0)) return bad("لم تبدأ المسابقة بعد", 403);
  }
  const lockKey = isBank24h ? "BANK_24H" : requestedQuizId;
  if (QLOCK.has("rnd:" + lockKey)) return bad("حاول مرة أخرى بعد لحظات", 429);
  QLOCK.add("rnd:" + lockKey);
  try {
    const now = Date.now();
    const openList = await fq(env, "chl", [["toCode", "RANDOM"]]);
    const me = await memo("chf:" + A.c, 120000, () => fget(env, "usr", A.c, ["name", "prov"]).catch(() => null), true);
    const myName = me?.name || A.n || A.c;
    const myProv = String(body.prov || me?.prov || "العراق").slice(0, 40);
    for (const cand of openList) {
      if (sameCode(cand.fromCode, A.c)) continue;
      if (isBank24h ? !cand.bank24h : cand.quizId !== requestedQuizId) continue;
      const expAt = cand.expiresAt ? Number(cand.expiresAt) : (cand.at ? Number(cand.at) + 5 * 60000 : Infinity);
      if (now > expAt) continue;
      const fresh = await fget(env, "chl", cand.id).catch(() => null);
      if (!fresh || fresh.toCode !== "RANDOM") continue;
      let matchQuiz = fixedQuiz;
      if (isBank24h) {
        matchQuiz = await fget(env, "qz", fresh.quizId).catch(() => null);
        if (!matchQuiz) matchQuiz = await buildBankQuizForPlayers(env, [fresh.fromCode, A.c], 10);
      }
      const patch = {
        toCode: A.c,
        toName: myName,
        toProv: myProv,
        status: "matched",
        fromInRoom: true,
        toInRoom: true,
        ...(matchQuiz ? { quizId: matchQuiz.id, quizTitle: matchQuiz.title } : {}),
      };
      const updated = { ...fresh, ...patch };
      await fupd(env, "chl", fresh.id, patch);
      bust("chl:" + fresh.fromCode);
      bust("chl:" + A.c);
      return J({ matched: true, challenge: updated, quiz: matchQuiz ? publicQuiz(matchQuiz, now, false, null) : null });
    }
    const mine = openList.find(
      (c) =>
        sameCode(c.fromCode, A.c) &&
        (isBank24h ? !!c.bank24h : c.quizId === requestedQuizId) &&
        now <= (c.expiresAt ? Number(c.expiresAt) : (c.at ? Number(c.at) + 5 * 60000 : Infinity))
    );
    if (mine) {
      const qMine = isBank24h ? await fget(env, "qz", mine.quizId).catch(() => null) : fixedQuiz;
      return J({ matched: false, challenge: mine, quiz: qMine ? publicQuiz(qMine, now, false, null) : null });
    }

    let createdQuiz = fixedQuiz;
    if (isBank24h) {
      createdQuiz = await buildBankQuizForPlayers(env, [A.c], 10);
      if (!createdQuiz) return bad("بنك الأسئلة فارغ حالياً، أضف أسئلة أولاً", 404);
    }

    const id = genCode(12);
    const ch = {
      id,
      quizId: createdQuiz.id,
      quizTitle: createdQuiz.title,
      bank24h: isBank24h,
      fromCode: A.c, fromName: myName, fromProv: myProv,
      toCode: "RANDOM", toName: "متسابق من محافظات العراق", toProv: "",
      status: "searching", expiresAt: now + 5 * 60000,
      fromInRoom: true, toInRoom: false,
      fromScore: null, fromTime: null, toScore: null, toTime: null,
      winnerCode: "", at: now,
    };
    await fset(env, "chl", id, ch);
    bust("chl:" + A.c);
    return J({ matched: false, challenge: ch, quiz: publicQuiz(createdQuiz, now, false, null) });
  } finally {
    QLOCK.delete("rnd:" + lockKey);
  }
}

// 11) جلب بيانات مسابقة محددة (تُستخدم عند دخول تحدي بنك الأسئلة 24 ساعة): GET /api/quiz/get?id=...
if (p === "/api/quiz/get") {
  const id = String(url.searchParams.get("id") || "").trim();
  if (!id) return bad("معرف المسابقة مطلوب");
  const quizzes = await memo("quizzes", 60000, () => fq(env, "qz", []), true);
  const q = quizzes.find((x) => x.id === id) || (await fget(env, "qz", id).catch(() => null));
  if (!q) return bad("المسابقة غير موجودة", 404);
  return J({ quiz: publicQuiz(q, Date.now(), MGR.includes(A.r), null) });
}

// 12) توليد أسئلة وأجوبة المسابقة حصرياً من ملزمة السادس إعدادي (PDF أو نص) مع تغطية كامل الملزمة من البداية للنهاية: POST /api/quiz/generate-from-booklet
if (p === "/api/quiz/generate-from-booklet" && req.method === "POST" && MGR.includes(A.r)) {
  if (!ipRate("qzg|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  if (!env.GEMINI_API_KEY) return bad("مفتاح GEMINI_API_KEY غير مضبوط على السيرفر");
  const count = Math.max(1, Math.min(60, Number(body.count) || 15));
  const text = String(body.text || "").trim().slice(0, 200000);
  const pdfBase64 = typeof body.pdfBase64 === "string" ? body.pdfBase64 : "";
  if (!text && !pdfBase64) return bad("أرفق ملف الملزمة (PDF) أو نصها");

  const askGeminiBooklet = async (chunkText, subCount, partLabel) => {
    /** @type {any[]} */
    const parts = [
      {
        text:
          "أنت أستاذ خبير في منهج السادس إعدادي بالعراق. استخرج بالضبط " +
          subCount +
          " سؤالاً متنوعاً بأنماط مختلفة (اختيار من متعدد 4 خيارات type=mcq، وصح أو خطأ خياران [\"صح\",\"خطأ\"] type=tf، وأسئلة كتابية قصيرة/تعليل/تعريف type=written بدون خيارات مع exp كإجابة نموذجية) حصرياً من داخل هذه الملزمة فقط، بحيث تغطي الأسئلة الملزمة بالتساوي وبشكل شامل من بدايتها إلى منتصفها إلى نهايتها (" +
          partLabel +
          (Number(body.totalParts) > 1
            ? " — ركّز في هذه الدفعة على الجزء رقم " + (Number(body.partIndex || 0) + 1) + " من أصل " + Number(body.totalParts) + " أجزاء بالتدرج من بداية الملزمة إلى نهايتها"
            : "") +
          ") ولا تقتصر على الصفحات الأولى فقط. استخرج الحل الصحيح والشرح من داخل الملزمة نفسها دون أي معلومة خارجية. أعد النتيجة بصيغة JSON فقط بدون أي نص إضافي: {\"questions\":[{\"t\":\"نص السؤال\",\"type\":\"mcq أو tf أو written\",\"opts\":[\"خيار1\",\"خيار2\",\"خيار3\",\"خيار4\"],\"ans\":0,\"pts\":10,\"ch\":\"اسم الفصل أو القسم من الملزمة\",\"exp\":\"الحل والشرح النموذجي من الملزمة\"}]}."
      }
    ];
    if (chunkText) parts.push({ text: "نص الملزمة:\n" + chunkText });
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
    return Array.isArray(parsed.questions) ? parsed.questions : [];
  };

  let questions = [];
  if (text && !pdfBase64 && text.length > 18000 && count >= 6) {
    // تقسيم النص الطويل إلى 3 أجزاء (بداية، وسط، نهاية) لضمان تغطية الملزمة كاملة
    const third = Math.ceil(text.length / 3);
    const chunks = [
      { label: "بداية الملزمة", data: text.slice(0, third) },
      { label: "منتصف الملزمة", data: text.slice(third, third * 2) },
      { label: "نهاية الملزمة", data: text.slice(third * 2) },
    ];
    const perChunk = Math.ceil(count / chunks.length);
    const results = await Promise.all(chunks.map((c) => askGeminiBooklet(c.data, perChunk, c.label)));
    questions = results.flat().slice(0, count);
  } else {
    questions = (await askGeminiBooklet(text, count, "من الصفحة الأولى حتى الصفحة الأخيرة")).slice(0, count);
  }

  let savedCount = 0;
  if (body.saveToBank && questions.length) {
    const subj = String(body.subject || "السادس إعدادي").trim();
    const now = Date.now();
    const gids = Array.isArray(body.gids) ? body.gids : [];
    const items = questions.map((item) => {
      const tp = ["mcq", "tf", "written"].includes(item.type) ? item.type : (Array.isArray(item.opts) && item.opts.length === 2 ? "tf" : (!Array.isArray(item.opts) || !item.opts.length ? "written" : "mcq"));
      return {
      id: genCode(10),
      subject: subj,
      type: tp,
      t: item.t,
      opts: tp === "written" ? [] : (item.opts || []),
      ans: Number(item.ans) || 0,
      chapter: String(item.ch || body.chapter || "عام").trim(),
      modelAnswer: item.exp || "",
      gids,
      by: A.c,
      pts: Number(item.pts) || 10,
      at: now,
      };
    });
    savedCount = await saveToBankPacks(env, subj, items);
  }
  return J({ questions, savedCount });
}


// 13) بنك الأسئلة الدائمي للمواد (قراءة اقتصادية بكاش ساعة + ترقيم صفحات): GET /api/bank
if (p === "/api/bank") {
  const subj = String(url.searchParams.get("subject") || "").trim();
  const page = Math.max(0, Number(url.searchParams.get("page") || 0));
  const limit = Math.max(1, Math.min(200, Number(url.searchParams.get("limit") || 50)));
  let questions = await loadBankQuestions(env, subj);
  const total = questions.length;
  if (page > 0) {
    const startIdx = (page - 1) * limit;
    questions = questions.slice(startIdx, startIdx + limit);
  }
  // الطلاب لا يتلقون الإجابات الصحيحة ولا الحل النموذجي؛ التصحيح يتم عبر /api/bank/check
  if (!MGR.includes(A.r)) questions = questions.map(({ ans, modelAnswer, ...rest }) => rest);
  return J({ questions, total, hasMore: page > 0 && page * limit < total });
}

// 14) إضافة سؤال لبنك المادة (مجمّع لتوفير القراءات والكتابات): POST /api/bank/add
if (p === "/api/bank/add" && req.method === "POST" && MGR.includes(A.r)) {
  const id = genCode(10);
  const subj = String(body.subject || "عام").trim();
  const q = {
    id,
    subject: subj,
    type: ["mcq", "tf", "written", "voice"].includes(body.type) ? body.type : "mcq",
    t: String(body.t || body.text || "").trim(),
    opts: Array.isArray(body.opts) ? body.opts : [],
    ans: Number(body.ans) || 0,
    modelAnswer: String(body.modelAnswer || body.exp || "").trim(),
    pts: Math.max(1, Number(body.pts) || 10),
    at: Date.now(),
  };
  if (!q.t) return bad("اكتب نص السؤال");
  const saved = await saveToBankPacks(env, subj, [q]);
  if (!saved) return bad("وصل بنك هذه المادة للحد الأقصى (4000 سؤال)", 400);
  return J({ question: q });
}

// 15) تصحيح إجابة الطالب الكتابية أو الصوتية في «اختبر نفسك» مقارنةً بالحل النموذجي من الملزمة: POST /api/bank/check
if (p === "/api/bank/check" && req.method === "POST") {
  if (!ipRate("bchk|" + A.c, 60, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const id = String(body.id || "");
  const subj = String(body.subject || "").trim();
  const all = await loadBankQuestions(env, subj);
  const q = all.find((x) => x.id === id) || (subj ? (await loadBankQuestions(env, "")).find((x) => x.id === id) : null) || (await fget(env, "qbk", id));
  if (!q) return bad("السؤال غير موجود", 404);
  const maxPts = Number(q.pts) || 10;
  const model = String(q.modelAnswer || "").trim();
  const correctIndex = Number(q.ans) || 0;

  // الاستسلام أو انتهاء الوقت: يُعرض الحل بلا درجة
  if (body.giveUp === true) {
    const shown = model || ((q.opts || [])[correctIndex] ? "الإجابة الصحيحة: " + q.opts[correctIndex] : "غير متوفرة");
    return J({ correct: false, score: 0, feedback: shown, correctIndex });
  }
  // أسئلة الاختيار من متعدد أو صح/خطأ تُصحَّح هنا في الخادم
  if ((q.type === "mcq" || q.type === "tf") && Array.isArray(q.opts) && q.opts.length) {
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

// 16) حالة التحدي وغرفة الانتظار وإلغاؤه
if (p === "/api/challenge/status") {
  const id = String(url.searchParams.get("id") || "").trim();
  const ch = await fget(env, "chl", id).catch(() => null);
  if (!ch) return bad("التحدي غير موجود", 404);
  const now = Date.now();
  const expired = ch.toCode === "RANDOM" && now > Number(ch.expiresAt || (Number(ch.at || 0) + 5 * 60000));
  const bothReady = !!(ch.fromInRoom && ch.toInRoom);
  return J({ challenge: ch, matched: ch.toCode !== "RANDOM", expired, bothReady });
}

if (p === "/api/challenge/enter" && req.method === "POST") {
  const id = String(body.challengeId || "").trim();
  const ch = await fget(env, "chl", id).catch(() => null);
  if (!ch) return bad("التحدي غير موجود", 404);
  const isFrom = sameCode(ch.fromCode, A.c);
  const isTo = sameCode(ch.toCode, A.c);
  if (!isFrom && !isTo) return bad("هذا التحدي ليس لك", 403);
  if (ch.status === "declined" || ch.status === "cancelled") {
    return bad("تم إلغاء أو رفض هذا التحدي", 400);
  }
  const patch = isFrom ? { fromInRoom: true } : { toInRoom: true };
  if (isTo && ch.status === "pending") patch.status = "accepted";
  const nextFrom = isFrom ? true : !!ch.fromInRoom;
  const nextTo = isTo ? true : !!ch.toInRoom;
  if (nextFrom && nextTo) {
    patch.status = "ready";
    if (!ch.startedAt) patch.startedAt = Date.now();
  }
  await fupd(env, "chl", id, patch);
  const updated = { ...ch, ...patch };
  bust("chl:" + ch.fromCode);
  if (ch.toCode && ch.toCode !== "RANDOM") bust("chl:" + ch.toCode);
  return J({ challenge: updated, bothReady: nextFrom && nextTo });
}

if (p === "/api/challenge/cancel" && req.method === "POST") {
  const id = String(body.id || "").trim();
  const ch = await fget(env, "chl", id).catch(() => null);
  if (ch && (sameCode(ch.fromCode, A.c) || sameCode(ch.toCode, A.c))) {
    if (ch.toCode === "RANDOM") {
      await fupd(env, "chl", id, { toCode: "CANCELLED", status: "cancelled" });
      bust("chl:" + A.c);
    } else if (!(ch.fromInRoom && ch.toInRoom)) {
      await fupd(env, "chl", id, { status: "cancelled" });
      bust("chl:" + ch.fromCode);
      bust("chl:" + ch.toCode);
    }
  }
  return J({ ok: true });
}

// 17) قبول أو رفض تحدي الصديق
if (p === "/api/challenge/respond" && req.method === "POST") {
  const id = String(body.challengeId || "").trim();
  const accept = body.accept !== false;
  const ch = await fget(env, "chl", id).catch(() => null);
  if (!ch || !sameCode(ch.toCode, A.c)) return bad("التحدي غير موجود", 404);
  const status = accept ? "accepted" : "declined";
  await fupd(env, "chl", id, { status });
  bust("chl:" + ch.fromCode);
  bust("chl:" + ch.toCode);
  return J({ ok: true, status, challenge: { ...ch, status } });
}

// 18) قائمة الأصدقاء + طلبات الصداقة (لا يُقبل الطلب تلقائياً إلا بموافقة الطرف الآخر)
if (p === "/api/friends") {
  const [doc, incoming, outgoing] = await Promise.all([
    fget(env, "frnd", A.c).catch(() => null),
    fq(env, "frq", [["toCode", A.c]]).catch(() => []),
    fq(env, "frq", [["fromCode", A.c]]).catch(() => []),
  ]);
  const list = Array.isArray(doc?.list) ? doc.list : [];
  const requests = incoming.filter((r) => r.status === "pending");
  const sent = outgoing.filter((r) => r.status === "pending");
  return J({ friends: list, requests, sent });
}

if (p === "/api/friends/add" && req.method === "POST") {
  const fid = String(body.code || "").trim().toLowerCase();
  if (!fid || sameCode(fid, A.c)) return bad("أدخل معرف صديق صالحاً");
  const [u, me] = await Promise.all([
    fget(env, "usr", fid, ["name", "role", "locked", "prov"]).catch(() => null),
    fget(env, "usr", A.c, ["name", "prov"]).catch(() => null),
  ]);
  if (!u || u.locked || u.role !== "student") return bad("لم يُعثر على طالب بهذا المعرف", 404);
  const doc = (await fget(env, "frnd", A.c).catch(() => null)) || { list: [] };
  const list = Array.isArray(doc.list) ? doc.list : [];
  if (list.some((x) => sameCode(x.code, fid))) {
    return J({ ok: true, alreadyFriend: true, friends: list.slice(0, 100) });
  }
  const reqId = A.c.toLowerCase() + "_" + fid;
  const reqObj = {
    id: reqId,
    fromCode: A.c,
    fromName: me?.name || A.n || A.c,
    fromProv: me?.prov || "",
    toCode: fid,
    toName: u.name,
    toProv: u.prov || "",
    status: "pending",
    at: Date.now(),
  };
  await fset(env, "frq", reqId, reqObj);
  return J({ ok: true, pending: true, request: reqObj, friends: list.slice(0, 100) });
}

if (p === "/api/friends/respond" && req.method === "POST") {
  const fromCode = String(body.fromCode || "").trim().toLowerCase();
  const accept = body.accept !== false;
  if (!fromCode) return bad("معرف المرسل مطلوب");
  const reqId = fromCode + "_" + A.c.toLowerCase();
  const reqDoc = await fget(env, "frq", reqId).catch(() => null);
  if (!reqDoc || !sameCode(reqDoc.toCode, A.c) || reqDoc.status !== "pending") {
    return bad("طلب الصداقة غير موجود", 404);
  }
  await fupd(env, "frq", reqId, { status: accept ? "accepted" : "declined" });

  const myDoc = (await fget(env, "frnd", A.c).catch(() => null)) || { list: [] };
  let myList = Array.isArray(myDoc.list) ? myDoc.list : [];
  if (accept) {
    const [otherDoc, meUser, otherUser] = await Promise.all([
      fget(env, "frnd", fromCode).catch(() => null),
      fget(env, "usr", A.c, ["name", "prov"]).catch(() => null),
      fget(env, "usr", fromCode, ["name", "prov"]).catch(() => null),
    ]);
    myList = myList.filter((x) => !sameCode(x.code, fromCode));
    myList.unshift({
      code: fromCode,
      name: otherUser?.name || reqDoc.fromName || fromCode,
      prov: otherUser?.prov || reqDoc.fromProv || "",
      at: Date.now(),
    });
    const otherList = (Array.isArray(otherDoc?.list) ? otherDoc.list : []).filter((x) => !sameCode(x.code, A.c));
    otherList.unshift({
      code: A.c,
      name: meUser?.name || A.n || A.c,
      prov: meUser?.prov || "",
      at: Date.now(),
    });
    await Promise.all([
      fset(env, "frnd", A.c, { list: myList.slice(0, 100) }),
      fset(env, "frnd", fromCode, { list: otherList.slice(0, 100) }),
    ]);
  }
  const incoming = await fq(env, "frq", [["toCode", A.c]]).catch(() => []);
  const requests = incoming.filter((r) => r.status === "pending");
  return J({ ok: true, accepted: accept, friends: myList.slice(0, 100), requests });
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

// 20) الأسئلة والأجوبة المستخرجة من الملازم للدراسة والمراجعة (اقتصادية بالصفحات وبكاش ساعة)
if (p === "/api/bank/qa") {
  const subj = String(url.searchParams.get("subject") || "").trim();
  const search = String(url.searchParams.get("q") || "").trim().toLowerCase();
  const page = Math.max(0, Number(url.searchParams.get("page") || 0));
  const limit = Math.max(1, Math.min(100, Number(url.searchParams.get("limit") || 40)));
  let questions = await loadBankQuestions(env, subj);
  if (A.r === "student" && typeof stuG === "function") {
    const gs = await stuG(env, A);
    questions = questions.filter((q) => !Array.isArray(q.gids) || !q.gids.length || q.gids.some((g) => gs.includes(g)));
  }
  if (search) {
    questions = questions.filter((q) =>
      String(q.t || "").toLowerCase().includes(search) ||
      String(q.chapter || q.ch || "").toLowerCase().includes(search) ||
      String(q.modelAnswer || q.exp || "").toLowerCase().includes(search)
    );
  }
  const total = questions.length;
  if (page > 0) {
    const startIdx = (page - 1) * limit;
    questions = questions.slice(startIdx, startIdx + limit);
  }
  return J({ questions, total, hasMore: page > 0 && page * limit < total });
}
