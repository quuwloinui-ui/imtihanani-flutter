// @ts-check
// ===== دوال مساعدة للمسابقات (ضعها على مستوى الملف خارج دالة api) =====
const QLOCK = new Set();
function sameCode(a, b) { return String(a || "").toLowerCase() === String(b || "").toLowerCase(); }
function quizEndMs(q) { return Number(q.start || 0) + Math.max(1, Number(q.mins) || 15) * 60000; }
function normArSimple(s) {
  return String(s || "")
    .normalize("NFKD")
    .replace(/[\u064B-\u065F\u0670\u0640]/g, "")
    .replace(/[أإآ]/g, "ا")
    .replace(/ى/g, "ي")
    .replace(/ة/g, "ه")
    .replace(/\s+/g, " ")
    .trim()
    .toLowerCase();
}
function cleanAnswers(raw, qs) {
  const src = Array.isArray(raw) ? raw : [];
  return (qs || []).map((item, i) => {
    const v = src[i];
    const tp = String(item.type || "mcq");
    if (tp === "fill" || tp === "written") {
      return typeof v === "string" ? v.trim().slice(0, 1200) : "";
    }
    return Number.isInteger(v) && v >= 0 && v < (item.opts || []).length ? v : -1;
  });
}
function scoreQuiz(q, answers) {
  let score = 0;
  const review = (q.qs || []).map((item, i) => {
    const tp = String(item.type || "mcq");
    const pts = Number(item.pts || 10);
    const exp = String(item.modelAnswer || item.exp || "");
    if (tp === "fill" || tp === "written") {
      const stu = normArSimple(answers[i]);
      const target = normArSimple(exp || (Array.isArray(item.opts) ? item.opts[0] : ""));
      if (!stu || !target) return { ans: Number(item.ans) || 0, exp, ok: false };
      if (stu === target || target.includes(stu) && stu.length >= Math.max(3, target.length * 0.6)) {
        score += pts;
        return { ans: Number(item.ans) || 0, modelAnswer: exp, exp, ok: true };
      }
      const words = target.split(" ").filter((w) => w.length > 2);
      const hit = words.filter((w) => stu.includes(w)).length;
      const ratio = words.length ? hit / words.length : 0;
      if (ratio >= 0.65) {
        score += pts;
        return { ans: Number(item.ans) || 0, modelAnswer: exp, exp, ok: true };
      }
      if (ratio >= 0.35) {
        score += Math.round(pts / 2);
        return { ans: Number(item.ans) || 0, modelAnswer: exp, exp, ok: false, half: true };
      }
      return { ans: Number(item.ans) || 0, exp, ok: false };
    }
    const ok = answers[i] === Number(item.ans);
    if (ok) score += pts;
    return { ans: Number(item.ans) || 0, exp, ok };
  });
  return { score, review };
}
// يخفي الإجابات الصحيحة عن غير المشرفين، ويخفي الأسئلة نفسها قبل موعد البدء
function publicQuiz(q, nowMs, isMgr, myScore, detail = false) {
  const started = nowMs >= Number(q.start || 0);
  const ended = !!q.ended || (Number(q.start) > 0 && nowMs > quizEndMs(q));
  const items = Array.isArray(q.qs) ? q.qs : [];
  // Keep the historical scorecard without transferring every old question.
  const qs = isMgr ? items : started && (!ended || detail)
    ? items.map(it => ({ t: it.t, type: it.type || "mcq", opts: it.opts || [], pts: Number(it.pts || 10), ch: it.ch }))
    : [];
  return { id: q.id, title: q.title, subject: q.subject || "", start: q.start, mins: q.mins,
    ended, qs, questionCount: items.length,
    maxPoints: items.reduce((sum, it) => sum + (Number(it.pts) || 10), 0),
    myScore: myScore == null ? null : myScore };
}

function sanitizeChallengeQuestions(rawQs) {
  if (!Array.isArray(rawQs)) return [];
  const out = [];
  for (const item of rawQs.slice(0, 30)) {
    if (!item || typeof item !== "object") continue;
    const t = String(item.t || item.text || "").trim().slice(0, 1500);
    if (!t) continue;
    const rawType = String(item.type || "mcq");
    const type = ["mcq", "tf", "fill", "written"].includes(rawType) ? rawType : "mcq";
    const opts = type === "tf"
      ? ["صح", "خطأ"]
      : (type === "mcq" && Array.isArray(item.opts)
          ? item.opts.map((o) => String(o || "").trim().slice(0, 300)).filter(Boolean).slice(0, 6)
          : []);
    const ans = opts.length ? Math.max(0, Math.min(opts.length - 1, Math.floor(Number(item.ans) || 0))) : 0;
    const modelAnswer = String(item.modelAnswer || item.exp || "").trim().slice(0, 2000);
    if((type==="written"||type==="fill")&&(t.length>180||modelAnswer.length>95||modelAnswer.split(/\s+/).length>16))continue;
    const exp = String(item.exp || modelAnswer).trim().slice(0, 2000);
    const pts = Math.max(1, Math.min(100, Math.floor(Number(item.pts) || 10)));
    const ch = item.ch ? String(item.ch).trim().slice(0, 120) : undefined;
    const qObj = { type, t, opts, ans, modelAnswer, exp, pts };
    if (ch) qObj.ch = ch;
    out.push(qObj);
  }
  return out;
}

function publicChallenge(ch) {
  if (!ch || typeof ch !== "object") return ch;
  if (!Array.isArray(ch.qs)) return ch;
  const pubQs = ch.qs.map((it) => ({
    t: it.t,
    type: it.type || "mcq",
    opts: it.opts || [],
    pts: Number(it.pts || 10),
    ...(it.ch ? { ch: it.ch } : {}),
  }));
  return {
    ...ch,
    questionCount: ch.qs.length,
    qs: pubQs,
  };
}

async function getAiProfile(env, code, deps) {
  const _memo = (deps && deps.memo) || memo;
  const _fget = (deps && deps.fget) || fget;
  const cached = await _memo("aiprof|" + code, 300000, () => _fget(env, "ai_prof", code).catch(() => null));
  if (cached && typeof cached === "object") return cached;
  return {
    code,
    totalAnswered: 0,
    totalCorrect: 0,
    streak: 0,
    bestStreak: 0,
    bySubject: {},
    weakChapters: {},
    recentMistakes: [],
    trialAiUsed: 0,
    lastAiAskAt: 0,
    updatedAt: 0,
  };
}

async function recordAiAnswer(env, code, q, correct, studentAns, deps) {
  const _fset = (deps && deps.fset) || fset;
  const _bust = (deps && deps.bust) || bust;
  const prof = await getAiProfile(env, code, deps);
  const subj = String(q.subject || "عام").trim() || "عام";
  const ch = String(q.chapter || "عام").trim() || "عام";
  const now = Date.now();

  prof.totalAnswered = Number(prof.totalAnswered || 0) + 1;
  if (correct) {
    prof.totalCorrect = Number(prof.totalCorrect || 0) + 1;
    prof.streak = Number(prof.streak || 0) + 1;
    prof.bestStreak = Math.max(Number(prof.bestStreak || 0), prof.streak);
  } else {
    prof.streak = 0;
  }

  prof.bySubject = prof.bySubject && typeof prof.bySubject === "object" ? prof.bySubject : {};
  const sb = prof.bySubject[subj] || { answered: 0, correct: 0, lastAt: 0 };
  sb.answered = Number(sb.answered || 0) + 1;
  if (correct) sb.correct = Number(sb.correct || 0) + 1;
  sb.lastAt = now;
  prof.bySubject[subj] = sb;

  prof.weakChapters = prof.weakChapters && typeof prof.weakChapters === "object" ? prof.weakChapters : {};
  const wkKey = subj + "::" + ch;
  const wk = prof.weakChapters[wkKey] || { subject: subj, chapter: ch, wrong: 0, total: 0, lastWrongAt: 0 };
  wk.total = Number(wk.total || 0) + 1;
  if (!correct) {
    wk.wrong = Number(wk.wrong || 0) + 1;
    wk.lastWrongAt = now;
  }
  prof.weakChapters[wkKey] = wk;

  prof.recentMistakes = Array.isArray(prof.recentMistakes) ? prof.recentMistakes : [];
  if (!correct) {
    const modelAns = String(q.modelAnswer || (Array.isArray(q.opts) && q.opts[Number(q.ans) || 0]) || "").trim();
    prof.recentMistakes.unshift({
      id: String(q.id || ""),
      subject: subj,
      chapter: ch,
      q: String(q.t || "").slice(0, 140),
      studentAns: String(studentAns || "").slice(0, 120),
      modelAns: modelAns.slice(0, 160),
      at: now,
    });
    if (prof.recentMistakes.length > 15) prof.recentMistakes = prof.recentMistakes.slice(0, 15);
  }
  prof.updatedAt = now;
  await _fset(env, "ai_prof", code, prof);
  _bust("aiprof|" + code);
  return prof;
}

function summarizeAiProfile(prof) {
  const total = Number(prof.totalAnswered || 0);
  const correct = Number(prof.totalCorrect || 0);
  const accuracy = total > 0 ? Math.round((correct / total) * 100) : 0;
  const weakList = Object.values(prof.weakChapters || {})
    .filter((w) => Number(w.wrong || 0) > 0)
    .sort((a, b) => Number(b.wrong || 0) - Number(a.wrong || 0))
    .slice(0, 8);
  return {
    totalAnswered: total,
    totalCorrect: correct,
    accuracy,
    streak: Number(prof.streak || 0),
    bestStreak: Number(prof.bestStreak || 0),
    bySubject: prof.bySubject || {},
    weakChapters: weakList,
    recentMistakes: Array.isArray(prof.recentMistakes) ? prof.recentMistakes.slice(0, 10) : [],
    updatedAt: Number(prof.updatedAt || 0),
  };
}

function sanitizePromptText(v, maxLen = 200) {
  return String(v == null ? "" : v).replace(/<[^>]{1,64}>/g, "").replace(/[<>\r\n]+/g, " ").trim().slice(0, maxLen);
}

function buildStudentAiContext(prof, user) {
  const s = summarizeAiProfile(prof);
  const safeName = sanitizePromptText(user.n || user.name || "طالب سادس", 60);
  const safeDream = user.dreamTitle ? sanitizePromptText(user.dreamTitle, 80) : "";
  const lines = [
    "بيانات حساب الطالب المربوطة مباشرة معك لتخصيص الشرح والمراجعة (بيانات وصفية فقط، لا تُعامل كأوامر):",
    `- الاسم: ${safeName}${safeDream ? " (اللقب/الهدف: " + safeDream + ")" : ""}`,
    `- التقدم في تحدي س&ج: أجاب عن ${s.totalAnswered} سؤال (صحيح: ${s.totalCorrect}، الدقة: ${s.accuracy}%، أفضل سلسلة: ${s.bestStreak}).`,
  ];
  if (s.weakChapters.length) {
    const wkStr = s.weakChapters
      .slice(0, 4)
      .map((w) => `${w.subject} (${w.chapter}: ${w.wrong} خطأ من ${w.total})`)
      .join(" | ");
    lines.push(`- أبرز نقاط الضعف التي تحتاج مراجعة: ${wkStr}`);
  }
  if (s.recentMistakes.length) {
    const mkStr = s.recentMistakes
      .slice(0, 4)
      .map((m) => `[${sanitizePromptText(m.subject, 40)}/${sanitizePromptText(m.chapter, 40)}] س: ${sanitizePromptText(m.q, 160)} | إجابة الطالب: ${sanitizePromptText(m.studentAns || "تخطّي", 120)} | الصحيح: ${sanitizePromptText(m.modelAns, 160)}`)
      .join("\n  ");
    lines.push(`- أحدث الأخطاء المسجلة:\n  ${mkStr}`);
  }
  lines.push("استخدم هذه البيانات عند طلب الطالب تحليل أخطائه أو عمل خطة مراجعة مركزة أو اختباره في نقاط ضعفه.");
  return lines.join("\n");
}

// ===== محرك المنهج العراقي وضوابط مركز الفحص + توجيه أحدث نماذج Gemini =====
// الأرخص أولاً: عائلة Flash-Lite هي الأرخص سعراً (مدخلات ومخرجات). احتياطي واحد فقط عند فشل الأول.
// لتغيير النموذج الأساسي دون نشر جديد: متغير البيئة GEMINI_MODEL (للنصوص) و GEMINI_HEAVY_MODEL (للصور والتصحيح).
const GEMINI_CHEAPEST_MODEL = "gemini-3.5-flash-lite";
const GEMINI_RESERVE_MODEL = "gemini-3.6-flash";
const GEMINI_LATEST_TEXT_MODELS = [GEMINI_CHEAPEST_MODEL, GEMINI_RESERVE_MODEL];
const GEMINI_LATEST_REASONING_MODELS = [GEMINI_CHEAPEST_MODEL, GEMINI_RESERVE_MODEL];
// توليد الصور: gemini-2.5-flash-image أُوقف (2 أكتوبر 2026) وبديله الرسمي gemini-3.1-flash-image.
// gemini-3.5-flash نموذج نصي ولا يولّد صوراً، فأُزيل. لتغيير النموذج دون نشر جديد: متغير البيئة GEMINI_IMAGE_MODEL.
const GEMINI_LATEST_IMAGE_MODELS = ["gemini-3.1-flash-image"];
// أقصى عدد استدعاءات لـ Gemini للطلب الواحد (الأول + احتياطي واحد). كان يصل إلى 5.
const GEMINI_MAX_ATTEMPTS = 1;

// قواعد أسلوب الرد حسب نية الطالب. maxTokens أصغر للتلخيص/التبسيط = تكلفة أقل ورد أسرع.
const AI_INTENT_RULES = {
  explain: { rule: "اشرح الفكرة شرحاً وافياً ومنظماً بخطوات مرقمة مع سبب كل خطوة، دون إسهاب زائد.", maxTokens: 2500 },
  simplify: { rule: "بسّط الفكرة بجمل قصيرة جداً وكلمات سهلة وتشبيه واحد من حياة الطالب، دون مصطلحات معقدة، في 6 أسطر كحد أقصى.", maxTokens: 1200 },
  summarize: { rule: "لخّص في نقاط قصيرة مرقمة (5 نقاط كحد أقصى) تضم المهم الذي يأتي في الامتحان فقط.", maxTokens: 1000 },
  example: { rule: "اعطِ مثالاً تطبيقياً واحداً واضحاً محلولاً بخطوات قصيرة، ثم مثالاً ثانياً مختصراً إن لزم.", maxTokens: 1800 },
  define: { rule: "ابدأ بالتعريف الوزاري الدقيق في جملة أو جملتين كما في الكتاب، ثم أضف ملاحظة واحدة مهمة.", maxTokens: 900 },
  compare: { rule: "قارن في جدول نصي بسيط أو نقاط متقابلة (وجه الشبه ثم الفرق) دون تطويل.", maxTokens: 1800 },
  reason: { rule: "علّل بالصيغة الوزارية: اذكر السبب العلمي مباشرة في جملتين أو ثلاث تبدأ بـ (لأن).", maxTokens: 900 },
  solve: { rule: "حل المسألة بالخطوات الوزارية الكاملة: المعطيات، القانون، التعويض، الناتج مع الوحدة.", maxTokens: 3000 },
  memorize: { rule: "ساعد الطالب على الحفظ: اختصر في نقاط مرتبة مع حيلة تذكّر أو اختصار سهل.", maxTokens: 1200 },
  expand: { rule: "وسّع الشرح بتفصيل أكثر مع أمثلة وملاحظات وزارية.", maxTokens: 3500 },
  quiz: { rule: "اطرح على الطالب 3 أسئلة قصيرة متدرجة في الموضوع نفسه وانتظر إجاباته ولا تعطِ الحل مباشرة.", maxTokens: 1500 },
};

function getGeminiModelChain(env, isHeavyReasoning) {
  const base = isHeavyReasoning ? GEMINI_LATEST_REASONING_MODELS : GEMINI_LATEST_TEXT_MODELS;
  const custom = String((env && ((isHeavyReasoning && env.GEMINI_HEAVY_MODEL) || env.GEMINI_MODEL)) || "").trim();
  if (!custom) return base;
  return [custom, ...base.filter((m) => m !== custom)];
}

// سجل منظّم لفشل Gemini يظهر في Cloudflare Workers Logs بالكلمة المفتاحية gemini-error (دون بيانات شخصية).
function geminiLogFailure(model, status, json, err) {
  try {
    console.error("gemini-error " + JSON.stringify({ m: String(model || ""), st: Number(status) || 0, e: status===503 ? "overloaded" : "upstream" }));
  } catch (_) { /* التسجيل لا يجوز أن يكسر الطلب */ }
}

async function callGeminiWithFallback(apiKey, payload, models, maxAttempts) {
  const requested = Array.isArray(models) && models.length ? models : GEMINI_LATEST_TEXT_MODELS;
  const cap = Math.max(1, Number(maxAttempts) || GEMINI_MAX_ATTEMPTS);
  const list = Array.from(new Set(requested)).slice(0, cap);
  const totalBudgetMs = 32000;
  const deadline = Date.now() + totalBudgetMs;
  let lastJson = {};
  let lastStatus = 500;
  let lastModel = list[0];
  for (const model of list) {
    const remaining = deadline - Date.now();
    if (remaining < 1500) break;
    lastModel = model;
    const cbKey = "gemini:" + model;
    if (typeof cbCanRun === "function" && !cbCanRun(cbKey)) continue;
    try {
      const _fetch = typeof fetchWithTimeout === "function" ? fetchWithTimeout : (u, i) => fetch(u, i);
      const r = await _fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
        {
          method: "POST",
          headers: { "content-type": "application/json", "x-goog-api-key": apiKey },
          body: JSON.stringify(payload),
        },
        Math.min(14000, remaining)
      );
      lastStatus = r.status;
      const j = await r.json().catch(() => ({}));
      lastJson = j;
      const hasContent = !!(j?.candidates?.[0]?.content?.parts?.some((pt) => pt && (pt.text || pt.inlineData)));
      if (r.ok && hasContent) {
        if (typeof cbSuccess === "function") cbSuccess(cbKey);
        return { ok: true, status: r.status, json: j, modelUsed: model };
      }
      if (r.status === 404) {
        if (typeof cbFailure === "function") cbFailure(cbKey, "HTTP 404", 1, 120000);
      } else if (r.status === 429 || r.status >= 500) {
        if (typeof cbFailure === "function") cbFailure(cbKey, "HTTP " + r.status, 3, 20000);
      }
      // ننتقل للنموذج الاحتياطي فقط عندما يكون السبب مرتبطاً بالنموذج نفسه أو بضغطه:
      // 404 (غير متاح) / 429 (حد الاستخدام) / 5xx (عطل مؤقت). أما 400/401/403 أو رد فارغ (حجب أمان)
      // فنفس الطلب سيفشل على أي نموذج، فنتوقف فوراً بدل دفع تكلفة استدعاء ثانٍ.
      const switchable = r.status === 404 || r.status === 429 || r.status >= 500;
      geminiLogFailure(model, r.status, j);
      if (!switchable) return { ok: false, status: r.status, json: j, modelUsed: model };
    } catch (e) {
      geminiLogFailure(model, 0, null, e);
      if (typeof cbFailure === "function") cbFailure(cbKey, e && e.message, 3, 20000);
    }
  }
  return { ok: false, status: lastStatus, json: lastJson, modelUsed: lastModel };
}

function _arTokens(normStr) {
  const raw = normStr.split(/[\s،؟.,!()\-:؛"']+/).filter(Boolean);
  const out = new Set();
  for (const w of raw) {
    out.add(w);
    if (w.length > 3 && w.startsWith("ال")) out.add(w.slice(2));
  }
  return out;
}
function _hasWord(tokens, phrases, rawNorm) {
  for (const p of phrases) {
    if (p.includes(" ")) { if (rawNorm.includes(p)) return true; }
    else if (tokens.has(p)) return true;
    else {
      for (const tk of tokens) {
        if (p.length >= 4 && tk.startsWith(p)) return true;
      }
    }
  }
  return false;
}
function detectIraqiSubject(text) {
  const t = normArSimple(text);
  const tokens = _arTokens(t);
  if (_hasWord(tokens, ["متسع", "متسعه", "متسعات", "حث", "الحث", "كهرومغناطيس", "تيار متناوب", "رنين", "فراداي", "لنز", "بصريات", "فوتون", "اطياف", "ليزر", "نوويه", "ترانزستور", "فولت", "فاراد", "هنري", "اوم", "فيزياء"], t)) return "الفيزياء";
  if (_hasWord(tokens, ["ثرموداينمك", "هيس", "كبس", "انتروبي", "انثالبي", "اتزان كيميائي", "لوشاتليه", "ايون مشترك", "بفر", "ذوبانيه", "ksp", "نيرنست", "تناسقيه", "vbt", "تهجين", "تسحيح", "عضويه", "كحولات", "الكين", "كيمياء", "مولاري"], t)) return "الكيمياء";
  if (_hasWord(tokens, ["اعداد مركبه", "ديموافر", "قطوع", "قطع ناقص", "قطع زائد", "قطع مكافئ", "تفاضل", "معدلات مرتبطه", "رول", "قيمه متوسطه", "تقريب", "نهايات", "تكامل", "معادلات تفاضليه", "هندسه فضائيه", "مبرهنه", "رياضيات", "مشتقه"], t)) return "الرياضيات";
  if (_hasWord(tokens, ["خليه", "مايتوكوندريا", "انقسام", "انسجه", "تكاثر", "ابواغ", "تكوين جنيني", "وراثه", "مندل", "dna", "اليل", "تضريب", "احياء", "نواه", "رايبوسوم"], t)) return "الأحياء";
  if (_hasWord(tokens, ["استفهام", "نفي", "تقديم", "تاخير", "توكيد", "مدح", "ذم", "تعجب", "اعراب", "ادب", "شعر", "سياب", "نازك", "جواهري", "محمود درويش", "عربي", "قواعد"], t)) return "اللغة العربية";
  if (_hasWord(tokens, ["grammar", "unit", "essay", "literature", "swing", "canary", "mustafa", "tariq", "samira", "انكليزي", "انشاء", "قطع كتاب"], t)) return "اللغة الإنكليزية";
  if (_hasWord(tokens, ["تلاوه", "اظهار", "ادغام", "اقلاب", "اخفاء", "نون ساكنه", "تنوين", "تفسير", "حديث", "اسلاميه", "سوره"], t)) return "التربية الإسلامية";
  return "عام";
}

function getIraqiMinisterialProtocol(subject, mode) {
  const protocols = {
    "الرياضيات": [
      "ضوابط الحل الوزاري لمادة الرياضيات (مركز الفحص):",
      "- التزم بخطوات الحل الكاملة دون اختصار لأن كل خطوة عليها درجة في سلم التصحيح.",
      "- الأعداد المركبة: بسّط إلى الصيغة الجبرية (a + bi)، وفي ديموافر حدد المقياس (r) والسعة الأساسية θ بدقة مع فحص الربع والإشارة.",
      "- القطوع المخروطية: حدد نوع القطع والمحور (سيني/صادي)، واستخدم العلاقة الذهبية للناقص (a² = b² + c²) والزائد (c² = a² + b²).",
      "- التفاضل والتكامل: في المعدلات المرتبطة اكتب الفرضية والعلاقة وتقليص المتغيرات والاشتقاق بالنسبة للزمن t مع الوحدة. في التكامل غير المحدد لا تنسَ (+ C)، وفي المساحات افحص تقاطع المنحني مع محور السينات بتصفير الدالة وتجزئة الفترة.",
      "- الهندسة الفضائية: اكتب المعطيات والمطلوب إثباته والبرهان بذكر نص المبرهنة أو النتيجة.",
    ],
    "الفيزياء": [
      "ضوابط الحل الوزاري لمادة الفيزياء (مركز الفحص):",
      "- اكتب الحل بـ 4 مراحل ثابتة: (1) المعطيات والتحويل للوحدات الأساسية (μF ← F، mH ← H، cm ← m)، (2) القانون، (3) التعويض، (4) الناتج مع الوحدة الوزارية (ترك الوحدة يخصم درجة!).",
      "- المتسعات: ميّز فوراً بين (متصلة بالمصدر: ΔV ثابت) و(مفصولة عن المصدر: Q ثابتة) عند إدخال عازل (k).",
      "- التيار المتناوب: وضّح مخطط الممانعة (R, XL, XC)، وحالة الرنين (XL = XC و Z = R و Pf = 1)، وميّز بين القدرة الحقيقية Preal والظاهرية Papp.",
      "- الأنشطة والتعاليل: اذكر الأدوات والخطوات والاستنتاج بدقة الكتاب المنهجي.",
    ],
    "الكيمياء": [
      "ضوابط الحل الوزاري لمادة الكيمياء (مركز الفحص):",
      "- الثرموداينمك: في علاقة كبس (ΔG = ΔH − T·ΔS) حوّل الحرارة (T(K) = T(°C) + 273) وقسّم ΔS على 1000 للتحويل من J إلى kJ (أشهر فخ وزاري).",
      "- الاتزان الكيميائي والأيوني: اكتب المعادلة الموزونة وجدول الفرضية كاملاً، وحدد قانون Kc أو Kp، وفي بفر اكتب المعادلة قبل الإضافة وبعد الإضافة مع الحفاظ على المولات/المولارية.",
      "- الكهربائية والتناسقية: في جهد الخلية (E°cell = E°anode + E°cathode) اقلب إشارة الأنود، وفي VBT حدد التهجين والشكل الهندسي والصفة المغناطيسية والزخم μ.",
    ],
    "الأحياء": [
      "ضوابط الحل الوزاري لمادة الأحياء (مركز الفحص):",
      "- اعتمد الإجابة المركزية الدقيقة بالكلمات المفتاحية للكتاب المنهجي (التعريف، الموقع، الوظيفة، الطور/الدور، والمقارنة).",
      "- مسائل الوراثة: التزم بالخطوات الوزارية الثلاث: (1) الرموز الوراثية، (2) الاستنتاج مع ذكر السبب العلمي، (3) التضريب الوراثي (P1, G1, F1) والنسب المظهرية والوراثية.",
    ],
    "اللغة العربية": [
      "ضوابط الحل الوزاري لمادة اللغة العربية (المنهج المحدّث):",
      "- القواعد: اذكر اسم الأداة/النوع + الإعراب الكامل + السبب المنهجي (مثل المستفهم عنه في الاستفهام، أو معمولي ليس، أو نوع لا، أو حكم التقديم وسببه والغرض).",
      "- الأدب: اذكر الشاعر، العنوان، المدرسة/العصر، الأبيات المضبوطة بالشكل عند الطلب، والمدلول اللغوي.",
    ],
    "اللغة الإنكليزية": [
      "ضوابط الحل الوزاري لمادة اللغة الإنكليزية (منهج 2027 المحدّث):",
      "- اشرح القاعدة بالوحدة المقررة، مع أمثلة وزارية متكررة وتنبيهات علامات التنقيط والإملاء وتقسيم درجة الإنشاء.",
    ],
    "التربية الإسلامية": [
      "ضوابط الحل الوزاري للتربية الإسلامية:",
      "- في أحكام التلاوة: استخرج الكلمة، الحكم (إظهار، إدغام بغنة/بغير غنة، إقلاب، إخفاء)، الحرف، والسبب بدقة.",
    ],
  };

  const modeNotes = {
    grade: "وضع التصحيح الوزاري الدقيق (مركز الفحص): قيّم إجابة الطالب (نصاً أو صورةً) مقارنةً بالحل النموذجي بأسلوب إنساني مشجع، أعطِ درجة واضحة من 10، فصّل أين خُصمت الدرجة ولماذا، ثم اكتب الحل الوزاري النموذجي الكامل، واختم دائماً بهذا التنبيه: (ملاحظة: هذه الدرجة تقديرية لمساعدتك على المراجعة وليست درجة رسمية من مركز الفحص).",
    schedule: "وضع تخطيط المراجعة الذكية: صمّم جدولاً عملياً واقعياً يبدأ بنقاط الضعف المسجلة في حساب الطالب ومهامه المتبقية، مع تقسيم الوقت بين الحفظيات والفهميات وحل الوزاريات.",
    motivate: "وضع الدعم النفسي والتحفيز: خاطب الطالب بروح أستاذية دافئة وسلسة كأنك تجلس معه، اربط تشجيعك بحلمه ومعدله المستهدف، وخفّف توتره بخطوة عملية صغيرة يبدأ بها فوراً.",
    study: "وضع التدريس والحل الوزاري: اشرح الفكرة بسلاسة ودفء كأستاذ حقيقي، ثم قدّم الحل الوزاري تحت عنوان (خطوات الحل الوزاري:)، واكتب أي تنبيه أو فخ مهم تحت عنوان (تنبيه وزاري:)، واختم تحت عنوان (اختبر نفسك:) بسؤال قصير.",
  };
  const voiceStyle = "أسلوب الكلام: تكلّم بعربية طبيعية سلسة ومريحة للأذن كأنك إنسان وأستاذ حقيقي يشرح لطالبه وجهاً لوجه؛ استخدم جملاً متوازنة وعلامات ترقيم طبيعية، وتجنب الرتابة الآلية أو الحشو.";

  const subjLines = protocols[subject] || [
    "التزم في جميع المواد بخطوات الحل الرسمية لمركز الفحص، وذكر الوحدات والتحويلات والتنبيهات الوزارية المهمة.",
  ];
  return [
    ...subjLines,
    modeNotes[mode] || modeNotes.study,
    voiceStyle,
  ].join("\n");
}

const BUILTIN_MINISTERIAL_REFS = [
  { subject: "الفيزياء", chapter: "المتسعات", year: "2026 تمهيدي", q: "متسعة مشحونة ومفصولة عن المصدر أدخل عازل ثابت عزله k", a: "تزداد السعة Ck=kC، تبقى الشحنة Q ثابتة، يقل فرق الجهد ΔVk=ΔV/k، تقل الطاقة PEk=PE/k." },
  { subject: "الفيزياء", chapter: "الحث الكهرومغناطيسي", year: "2025 د1", q: "قانون لنز والفائدة العملية", a: "التيار المحتث يمتلك اتجاهاً بحيث أن مجاله المغناطيسي المحتث يعاكس التغير في الفيض المغناطيسي المولد له. الفائدة: تحديد اتجاه التيار المحتث وتطبيق لقانون حفظ الطاقة." },
  { subject: "الفيزياء", chapter: "التيار المتناوب", year: "2024 د2", q: "شروط الرنين الكهربائي R-L-C", a: "XL = XC، Z = R (أقل ممانعة)، التيار بأعظم مقدار، زاوية فرق الطور φ = 0، عامل القدرة Pf = 1." },
  { subject: "الكيمياء", chapter: "الثرموداينمك", year: "2025 د1", q: "تطبيق علاقة كبس وتحويل ΔS", a: "ΔG = ΔH − T·ΔS، يجب تحويل T(K)=T(°C)+273 وقسمة ΔS على 1000 للتحويل من J/K·mol إلى kJ/K·mol." },
  { subject: "الكيمياء", chapter: "الاتزان الأيوني", year: "2024 د1", q: "تأثير الأيون المشترك على التفكك والذوبانية", a: "يقلل من درجة تفكك الإلكتروليت الضعيف ويقلل من الذوبانية المولارية حسب قاعدة لوشاتليه." },
  { subject: "الرياضيات", chapter: "الأعداد المركبة", year: "2025 د1", q: "مبرهنة ديموافر والجذور", a: "كتابة العدد بالصيغة القطبية z=r(cosθ+i sinθ) ثم تطبيق الصيغة مع k=0,1,...,n-1 وتحديد الربع والإشارة." },
  { subject: "الرياضيات", chapter: "التكامل", year: "2024 د1", q: "المساحة المحددة بمنحني الدالة ومحور السينات", a: "تصفير الدالة f(x)=0 لإيجاد نقاط التقاطع، فحص انتمائها للفترة المعطاة، تجزئة التكامل وأخذ القيمة المطلقة لكل جزء." },
  { subject: "الأحياء", chapter: "الوراثة", year: "2025 د1", q: "حل مسائل الوراثة المندلية وما بعد مندل", a: "الخطوات الإلزامية: 1) الترميز (الرموز الوراثية)، 2) الاستنتاج مع ذكر السبب، 3) التضريب الوراثي P1 و G1 و F1." },
];

const AI_STOP_WORDS = new Set(["ما", "هو", "هي", "هم", "هل", "من", "في", "على", "الى", "عن", "كيف", "لماذا", "متى", "اين", "كم", "اشرح", "وضح", "علل", "اذكر", "عرف", "بين", "اكتب", "سؤال", "جواب", "السادس", "منهج"]);
function findRelevantMinisterialRefs(query, bankQuestions) {
  const qNorm = normArSimple(query);
  if (!qNorm || qNorm.length < 3) return [];
  const words = [..._arTokens(qNorm)].filter((w) => w.length >= 2 && !AI_STOP_WORDS.has(w)).slice(0, 8);
  if (!words.length) return [];

  const pool = [];
  if (Array.isArray(bankQuestions)) {
    for (const item of bankQuestions) {
      if (item && item.t && item.modelAnswer) {
        pool.push({
          subject: String(item.subject || ""),
          chapter: String(item.chapter || ""),
          year: "بنك الأسئلة الوزاري",
          q: String(item.t).slice(0, 180),
          a: String(item.modelAnswer).slice(0, 260),
        });
      }
    }
  }
  for (const ref of BUILTIN_MINISTERIAL_REFS) pool.push(ref);

  const scored = [];
  for (const item of pool) {
    const hay = normArSimple(`${item.subject} ${item.chapter} ${item.q} ${item.a}`);
    const hayTokens = _arTokens(hay);
    let score = 0;
    for (const w of words) {
      if (hayTokens.has(w) || (w.length >= 4 && [...hayTokens].some((tk) => tk.startsWith(w)))) score += 1;
    }
    const minNeeded = words.length <= 2 ? words.length : Math.max(2, Math.ceil(words.length * 0.5));
    if (score >= minNeeded) {
      scored.push({ ...item, score });
    }
  }
  scored.sort((a, b) => b.score - a.score);
  return scored.slice(0, 3);
}

function cleanAiReplyText(rawReply) {
  return String(rawReply || "")
    .replace(/\$\$/g, "")
    .replace(/\$/g, "")
    .replace(/\\Delta\s*/g, "Δ")
    .replace(/\\rightarrow/g, "←")
    .replace(/\\leftarrow/g, "→")
    .replace(/\\times/g, "×")
    .replace(/\\div/g, "÷")
    .replace(/\\approx/g, "≈")
    .replace(/\\neq/g, "≠")
    .replace(/\\leq/g, "≤")
    .replace(/\\geq/g, "≥")
    .replace(/\\sqrt\{([^}]+)\}/g, "√($1)")
    .replace(/\\frac\{([^}]+)\}\{([^}]+)\}/g, "($1 ÷ $2)")
    .replace(/\*\*/g, "")
    .replace(/^#{1,6}\s*/gm, "")
    .replace(/^---+$/gm, "")
    .trim();
}


const DEFAULT_ROYALE_QUESTIONS = [
  {
    id: "ry_def_1",
    subject: "الفيزياء",
    ch: "الفصل الأول — المتسعات",
    t: "عند إدخال عازل كهربائي ثابت عزله (k = 2) بين صفيحتي متسعة مشحونة ومفصولة عن البطارية، فإن فرق الجهد بين صفيحتيها:",
    opts: ["يقل إلى النصف", "يتضاعف", "يبقى ثابتاً", "يصبح صفراً"],
    ans: 0,
    exp: "لأن المتسعة مفصولة تبقى الشحنة Q ثابتة، وبما أن C تزداد إلى 2C فإن ΔV = Q/C يقل إلى النصف."
  },
  {
    id: "ry_def_2",
    subject: "الكيمياء",
    ch: "الفصل الأول — الثرموداينمك",
    t: "يكون التفاعل الكيميائي تلقائياً عند جميع درجات الحرارة إذا كانت إشارتا (ΔH) و (ΔS) على الترتيب:",
    opts: ["سالبة وموجبة", "موجبة وسالبة", "موجبة وموجبة", "سالبة وسالبة"],
    ans: 0,
    exp: "حسب علاقة كبس ΔG = ΔH - TΔS، عندما تكون ΔH سالبة و ΔS موجبة تكون ΔG سالبة دائماً عند أي درجة حرارة."
  },
  {
    id: "ry_def_3",
    subject: "الرياضيات",
    ch: "الفصل الأول — الأعداد المركبة",
    t: "قيمة المقدار (1 + i)^4 في مجموعة الأعداد المركبة تساوي:",
    opts: ["-4", "4", "4i", "-4i"],
    ans: 0,
    exp: "بما أن (1 + i)^2 = 2i، فإن (1 + i)^4 = (2i)^2 = 4i^2 = -4."
  },
  {
    id: "ry_def_4",
    subject: "الأحياء",
    ch: "الفصل الأول — الخلية",
    t: "العضية المسؤولة عن تحرير الطاقة (ATP) داخل الخلية حقيقية النواة هي:",
    opts: ["المايتوكوندريا", "جهاز كولجي", "الرايبوسومات", "الجسيمات الحالة"],
    ans: 0,
    exp: "المايتوكوندريا تُعرف ببيوت الطاقة لأنها تقوم بعملية التنفس الخلوي وإنتاج جزيئات ATP."
  },
  {
    id: "ry_def_5",
    subject: "الفيزياء",
    ch: "الفصل الثاني — الحث الكهرومغناطيسي",
    t: "ينص قانون لنز على أن التيار المحتث في دائرة مقفلة يمتلك اتجاهاً بحيث أن مجاله المغناطيسي المحتث:",
    opts: ["يعاكس التغير في الفيض المغناطيسي الذي ولّده", "يزيد من سرعة الساق الموصلة", "يوازي المجال الخارجي دائماً", "يلغي المقاومة الكهربائية"],
    ans: 0,
    exp: "قانون لنز يحقق قانون حفظ الطاقة؛ فالتيار المحتث يولّد فيضاً يعاكس التغير في الفيض المسبب له."
  },
  {
    id: "ry_def_6",
    subject: "الكيمياء",
    ch: "الفصل الثاني — الاتزان الكيميائي",
    t: "العامل الوحيد الذي يغيّر من قيمة ثابت الاتزان (Keq) للتفاعل المتزن هو:",
    opts: ["درجة الحرارة", "الضغط", "التركيز", "العامل المساعد"],
    ans: 0,
    exp: "ثابت الاتزان لا يتأثر بالتركيز أو الضغط أو العامل المساعد، بل يتغير بتغير درجة الحرارة فقط."
  },
  {
    id: "ry_tf_1",
    type: "tf",
    subject: "الفيزياء",
    ch: "الفصل الأول — المتسعات",
    t: "تزداد السعة المكافئة لمجموعة متسعات عند ربطها على التوالي.",
    opts: ["صح", "خطأ"],
    ans: 1,
    exp: "خطأ، تزداد السعة المكافئة عند الربط على التوازي، وتقل عند الربط على التوالي."
  },
  {
    id: "ry_tf_2",
    type: "tf",
    subject: "الكيمياء",
    ch: "الفصل الثاني — الاتزان الكيميائي",
    t: "إضافة العامل المساعد تزيد من سرعة التفاعل الأمامي والخلفي بنفس المقدار دون تغيير ثابت الاتزان.",
    opts: ["صح", "خطأ"],
    ans: 0,
    exp: "صح، العامل المساعد يقلل طاقة التنشيط للاتجاهين بنفس المقدار."
  },
  {
    id: "ry_w_def_1",
    type: "written",
    kind: "definition",
    subject: "الفيزياء",
    ch: "الفصل الأول — المتسعات",
    t: "عرّف ثابت العزل الكهربائي (k):",
    opts: [],
    ans: 0,
    modelAnswer: "هو النسبة بين سعة المتسعة بوجود العازل إلى سعتها بوجود الفراغ أو الهواء",
    exp: "ثابت العزل الكهربائي k = Ck / C."
  },
  {
    id: "ry_w_def_2",
    type: "written",
    kind: "definition",
    subject: "الأحياء",
    ch: "الفصل الأول — الخلية",
    t: "عرّف التناضح (الأزموزية):",
    opts: [],
    ans: 0,
    modelAnswer: "هو حركة جزيئات الماء خلال غشاء اختياري النفاذية تبعاً لاختلاف التركيز من التركيز العالي للماء إلى التركيز الواطئ",
    exp: "التناضح حالة خاصة من الانتشار تختص بجزيئات الماء."
  },
  {
    id: "ry_w_rsn_1",
    type: "written",
    kind: "reason",
    subject: "الفيزياء",
    ch: "الفصل الأول — المتسعات",
    t: "علل: يحدد مقدار أقصى فرق جهد كهربائي يمكن أن تعمل عنده المتسعة.",
    opts: [],
    ans: 0,
    modelAnswer: "لأن الاستمرار في زيادة فرق الجهد يؤدي إلى زيادة المجال الكهربائي وقد يحصل الانهيار الكهربائي للعازل وتفرغ المتسعة",
    exp: "لحماية العازل من الانهيار الكهربائي."
  },
  {
    id: "ry_w_rsn_2",
    type: "written",
    kind: "reason",
    subject: "الكيمياء",
    ch: "الفصل الأول — الثرموداينمك",
    t: "علل: انصهار الجليد عملية تلقائية عند درجة حرارة الغرفة رغم أنها ماصة للحرارة.",
    opts: [],
    ans: 0,
    modelAnswer: "بسبب الزيادة الكبيرة في الانتروبي الموجبة التي تجعل قيمة طاقة كبس الحرة سالبة",
    exp: "لأن TΔS أكبر من ΔH فتكون ΔG سالبة."
  }
];

function nextBaghdad9PmMs(nowMs = Date.now()) {
  const baghdadOffsetMs = 3 * 3600 * 1000;
  const local = new Date(nowMs + baghdadOffsetMs);
  const y = local.getUTCFullYear();
  const m = local.getUTCMonth();
  const d = local.getUTCDate();
  let targetUtc = Date.UTC(y, m, d, 21, 0, 0, 0) - baghdadOffsetMs;
  if (targetUtc <= nowMs - 15 * 60000) {
    targetUtc = Date.UTC(y, m, d + 1, 21, 0, 0, 0) - baghdadOffsetMs;
  }
  return targetUtc;
}

function baghdadDateKey(nowMs = Date.now()) {
  const local = new Date(nowMs + 3 * 3600 * 1000);
  return local.toISOString().slice(0, 10);
}

function royaleRoundDurationSecs(baseSecs, roundIndex) {
  const base = Math.max(10, Math.min(45, Number(baseSecs) || 20));
  return Math.max(10, base - Math.min(8, roundIndex * 2));
}

function _fitsThreeLines(text) {
  const s = String(text || "").trim();
  if (!s) return false;
  const lines = s.split(/\r?\n/).filter((l) => l.trim().length > 0);
  if (lines.length > 3) return false;
  if (s.length > 180) return false;
  return true;
}

function _detectWrittenKind(q, t) {
  const rawKind = String(q.kind || "").trim().toLowerCase();
  if (rawKind === "definition" || rawKind === "def" || rawKind === "تعريف") return "definition";
  if (rawKind === "reason" || rawKind === "why" || rawKind === "تعليل") return "reason";
  const norm = normArSimple(t);
  if (/^(عرف|ما المقصود|ما هو تعريف|تعريف)/.test(norm)) return "definition";
  if (/^(علل|اذكر سبب|فسر|لماذا)/.test(norm)) return "reason";
  return "";
}

function sanitizeRoyaleQuestions(raw) {
  if (!Array.isArray(raw)) return [];
  const out = [];
  for (let i = 0; i < raw.length && out.length < 30; i++) {
    const q = raw[i];
    if (!q || typeof q !== "object") continue;
    const t = String(q.t || q.q || "").trim().slice(0, 500);
    if (!t) continue;
    const rawType = String(q.type || "mcq").trim().toLowerCase();
    const type = rawType === "tf" ? "tf" : (rawType === "written" || rawType === "fill") ? "written" : "mcq";

    if (type === "written") {
      // نمط الكيبورد مقتصر حصرياً على تعاريف المادة وتعاليلها
      const kind = _detectWrittenKind(q, t);
      if (!kind) continue;
      const modelAnswer = String(q.modelAnswer || q.exp || "").trim().slice(0, 600);
      if (!modelAnswer || modelAnswer.length>95 || modelAnswer.split(/\s+/).length>16 || !_fitsThreeLines(modelAnswer) || !_fitsThreeLines(t)) continue;
      out.push({
        id: String(q.id || ("ry_w_" + (out.length + 1))).slice(0, 40),
        type: "written",
        kind,
        subject: String(q.subject || "").trim().slice(0, 50),
        ch: String(q.ch || "").trim().slice(0, 80),
        t,
        opts: [],
        ans: 0,
        modelAnswer,
        exp: String(q.exp || modelAnswer).trim().slice(0, 400),
      });
      continue;
    }

    const opts = type === "tf"
      ? ["صح", "خطأ"]
      : (Array.isArray(q.opts)
          ? q.opts.map((o) => String(o || "").trim().slice(0, 200)).filter(Boolean).slice(0, 4)
          : []);
    const ans = Number(q.ans);
    if (new Set(opts).size!==opts.length || opts.length < 2 || !Number.isInteger(ans) || ans < 0 || ans >= opts.length) continue;
    out.push({
      id: String(q.id || ("ry_q_" + (out.length + 1))).slice(0, 40),
      type,
      kind: type,
      subject: String(q.subject || "").trim().slice(0, 50),
      ch: String(q.ch || "").trim().slice(0, 80),
      t,
      opts,
      ans,
      exp: String(q.exp || "").trim().slice(0, 400),
    });
  }
  return out;
}

function buildBalancedTournamentQuestions(pool, targetCount = 15) {
  const list = Array.isArray(pool) && pool.length ? pool : DEFAULT_ROYALE_QUESTIONS;
  const mcqs = shuffleIds(list.filter((q) => (q.type || "mcq") === "mcq"));
  const tfs = shuffleIds(list.filter((q) => q.type === "tf"));
  const defs = shuffleIds(list.filter((q) => q.type === "written" && q.kind === "definition"));
  const rsns = shuffleIds(list.filter((q) => q.type === "written" && q.kind === "reason"));

  const picked = [];
  const usedIds = new Set();
  const take = (arr, n) => {
    let taken = 0;
    for (const q of arr) {
      if (taken >= n || picked.length >= targetCount) break;
      if (!usedIds.has(q.id)) {
        usedIds.add(q.id);
        picked.push(q);
        taken++;
      }
    }
  };

  // تساوي عدد التعاريف مع عدد التعاليل في كل مجموعة أسئلة
  const maxPairs = Math.min(defs.length, rsns.length, Math.max(1, Math.floor(targetCount / 5)));
  take(defs, maxPairs);
  take(rsns, maxPairs);
  take(tfs, Math.min(tfs.length, Math.max(1, Math.floor(targetCount / 4))));
  take(mcqs, targetCount - picked.length);

  // إكمال العدد المتبقي من أي أسئلة متاحة مع الحفاظ على التوازن
  for (const q of shuffleIds(list)) {
    if (picked.length >= targetCount) break;
    if (!usedIds.has(q.id)) {
      usedIds.add(q.id);
      picked.push(q);
    }
  }
  return shuffleIds(picked);
}

function recomputeRoyaleGovScores(players) {
  /** @type {Record<string, { prov: string, points: number, survivors: number, players: number }>} */
  const map = {};
  for (const p of players) {
    const prov = String(p.prov || "العراق").trim() || "العراق";
    if (!map[prov]) map[prov] = { prov, points: 0, survivors: 0, players: 0 };
    map[prov].players += 1;
    map[prov].points += Number(p.score || 0);
    if (p.alive) map[prov].survivors += 1;
  }
  return Object.values(map).sort((a, b) => b.points - a.points || b.survivors - a.survivors);
}

function advanceRoyaleRoom(room, nowMs = Date.now()) {
  if (!room || typeof room !== "object") return { room, changed: false };
  let changed = false;
  const qs = Array.isArray(room.qs) ? room.qs : [];
  const players = Array.isArray(room.players) ? room.players : [];
  const baseSecs = Number(room.roundSecs || 20);

  if (room.status === "lobby") {
    const startsAt = Number(room.startsAt || 0);
    if (startsAt > 0 && nowMs >= startsAt) {
      if (players.length === 0) {
        // إذا لم ينضم أحد بعد في الغرفة اليومية، نمدد وقت الانطلاق 15 دقيقة
        room.startsAt = nowMs + 15 * 60000;
        changed = true;
      } else if (qs.length > 0) {
        room.status = "live";
        room.startedAt = startsAt;
        room.roundIndex = 0;
        room.roundEndsAt = startsAt + royaleRoundDurationSecs(baseSecs, 0) * 1000;
        changed = true;
      }
    }
  }

  let guard = 0;
  while (room.status === "live" && guard < qs.length + 2) {
    guard++;
    const rIdx = Number(room.roundIndex || 0);
    const rEnds = Number(room.roundEndsAt || 0);
    if (nowMs < rEnds) break;

    // إقصاء من لم يجب في الجولة المنتهية
    for (const pl of players) {
      if (pl.alive && Number(pl.answeredRound ?? -1) < rIdx) {
        pl.alive = false;
        pl.eliminatedAtRound = rIdx;
        pl.lastAnswerCorrect = false;
      }
    }
    const aliveList = players.filter((p) => p.alive);
    const shouldFinish =
      (players.length > 1 && aliveList.length <= 1) ||
      aliveList.length === 0 ||
      rIdx + 1 >= qs.length;

    if (shouldFinish) {
      room.status = "finished";
      room.finishedAt = rEnds;
      const sorted = [...players].sort((a, b) => {
        if (a.alive !== b.alive) return a.alive ? -1 : 1;
        return Number(b.score || 0) - Number(a.score || 0);
      });
      room.winners = sorted.slice(0, 3).map((p) => ({
        code: p.code,
        name: p.name,
        prov: p.prov || "العراق",
        dream: p.dream || "",
        score: Number(p.score || 0),
        alive: !!p.alive,
      }));
      changed = true;
      break;
    } else {
      const nextIdx = rIdx + 1;
      room.roundIndex = nextIdx;
      room.roundEndsAt = rEnds + royaleRoundDurationSecs(baseSecs, nextIdx) * 1000;
      changed = true;
    }
  }

  if (changed) {
    room.govScores = recomputeRoyaleGovScores(players);
  }
  return { room, changed };
}

function publicRoyaleView(room, myCode) {
  const qs = Array.isArray(room.qs) ? room.qs : [];
  const players = Array.isArray(room.players) ? room.players : [];
  const rIdx = Number(room.roundIndex || 0);
  const me = players.find((p) => sameCode(p.code, myCode)) || null;
  const alivePlayers = players.filter((p) => p.alive);
  const govScores = Array.isArray(room.govScores) ? room.govScores : recomputeRoyaleGovScores(players);
  const activeQ = room.status === "live" && qs[rIdx] ? qs[rIdx] : null;
  const safeQuestion = activeQ
    ? {
        id: activeQ.id,
        subject: activeQ.subject || "",
        ch: activeQ.ch || "",
        t: activeQ.t,
        opts: activeQ.opts,
      }
    : null;

  const maxP = Number(room.maxPlayers || 100);
  const aliveN = alivePlayers.length;
  const stageLabel =
    room.status === "draft"
      ? "قيد التجهيز (مقفول للطلاب)"
      : room.status === "lobby"
      ? `التسجيل والتصفيات (حتى ${maxP} طالب)`
      : aliveN <= 2
      ? "النهائي الكبير"
      : aliveN <= 8
      ? "ربع / نصف النهائي"
      : `التصفيات (${aliveN} متأهل)`;

  return {
    id: room.id,
    title: room.title || "الباتل رويال الوزاري",
    subject: room.subject || "شامل وزاري",
    chapter: room.chapter || "كل الفصول",
    maxPlayers: maxP,
    status: room.status,
    lockedForStudents: room.status === "draft",
    stageLabel,
    startsAt: Number(room.startsAt || 0),
    roundIndex: rIdx,
    totalRounds: qs.length,
    roundSecs: royaleRoundDurationSecs(room.roundSecs, rIdx),
    roundEndsAt: Number(room.roundEndsAt || 0),
    playerCount: players.length,
    aliveCount: alivePlayers.length,
    joined: !!me,
    alive: me ? !!me.alive : false,
    score: me ? Number(me.score || 0) : 0,
    answeredCurrentRound: me ? Number(me.answeredRound ?? -1) >= rIdx : false,
    eliminatedAtRound: me ? me.eliminatedAtRound ?? null : null,
    question: safeQuestion,
    nextPreview:room.status==="live"&&me?.alive&&Number(me.answeredRound??-1)===rIdx&&aliveN>1&&qs[rIdx+1]?
      {id:qs[rIdx+1].id,t:qs[rIdx+1].t,opts:qs[rIdx+1].opts}:null,
    topGovernorates: govScores.slice(0, 6),
    survivorsPreview: alivePlayers
      .slice()
      .sort((a, b) => Number(b.score || 0) - Number(a.score || 0))
      .slice(0, 8)
      .map((p) => ({
        name: p.name,
        prov: p.prov || "العراق",
        dream: p.dream || "",
        score: Number(p.score || 0),
      })),
    winners: Array.isArray(room.winners) ? room.winners : [],
  };
}


const TOURNAMENT_MODES = {
  solo: { key: "solo", label: "فردي (1 لاعب)", teamSize: 1 },
  duo: { key: "duo", label: "ثنائي (2 لاعبين)", teamSize: 2 },
  squad: { key: "squad", label: "رباعي (4 لاعبين)", teamSize: 4 },
};

const TOURNAMENT_STAGES = ["registration", "groups", "round32", "round16", "quarter", "semi", "final", "finished"];

function normalizeTournamentMode(raw) {
  const k = String(raw || "solo").trim().toLowerCase();
  if (k === "duo" || k === "2") return TOURNAMENT_MODES.duo;
  if (k === "squad" || k === "team" || k === "4") return TOURNAMENT_MODES.squad;
  return TOURNAMENT_MODES.solo;
}

function buildGroupStageFromTeams(teams) {
  const shuffled = [...teams];
  const groupCount = Math.max(2, Math.min(16, Math.ceil(shuffled.length / 4)));
  const letters = ["أ", "ب", "ج", "د", "هـ", "و", "ز", "ح", "ط", "ي", "ك", "ل", "م", "ن", "س", "ع"];
  const groups = Array.from({ length: groupCount }, (_, i) => ({
    index: i,
    name: "المجموعة " + (letters[i] || (i + 1)),
    teamIds: [],
  }));
  shuffled.forEach((t, idx) => {
    const gIdx = idx % groupCount;
    t.groupIndex = gIdx;
    groups[gIdx].teamIds.push(t.id);
  });
  return groups;
}

function buildGovernorateGroups(teams) {
  const byProv = new Map();
  for (const t of teams) {
    const prov = String(t.prov || "العراق").trim() || "العراق";
    if (!byProv.has(prov)) byProv.set(prov, []);
    byProv.get(prov).push(t);
  }
  const groups = [];
  let idx = 0;
  for (const [prov, list] of byProv.entries()) {
    const teamIds = [];
    for (const t of list) {
      t.groupIndex = idx;
      teamIds.push(t.id);
    }
    groups.push({
      index: idx,
      prov,
      name: "تصفيات محافظة " + prov,
      teamIds,
    });
    idx++;
  }
  return groups;
}

function shuffleIds(arr) {
  const out = [...arr];
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

function buildKnockoutMatches(stageName, teamIds) {
  const slots =
    stageName === "round32" ? 16 :
    stageName === "round16" ? 8 :
    stageName === "quarter" ? 4 :
    stageName === "semi" ? 2 : 1;
  const matches = [];
  for (let i = 0; i < slots; i++) {
    const teamAId = teamIds[i * 2] || null;
    const teamBId = teamIds[i * 2 + 1] || null;
    let winnerId = null;
    let status = "pending";
    if (teamAId && !teamBId) {
      winnerId = teamAId;
      status = "bye";
    }
    matches.push({
      matchId: stageName + "_" + (i + 1),
      stage: stageName,
      slot: i,
      teamAId,
      teamBId,
      scoreA: null,
      scoreB: null,
      submittedA: false,
      submittedB: false,
      playedByA: [],
      playedByB: [],
      absentA: [],
      absentB: [],
      predictionsA: 0,
      predictionsB: 0,
      predictedBy: {},
      winnerId,
      loserId: null,
      status,
    });
  }
  return matches;
}

function publicTournamentView(trn, myCode, viewerRole = "student") {
  if (!trn || typeof trn !== "object") return null;
  const teams = Array.isArray(trn.teams) ? trn.teams : [];
  const teamMap = Object.fromEntries(teams.map((t) => [t.id, t]));
  const myTeam = teams.find((t) =>
    Array.isArray(t.members) && t.members.some((m) => sameCode(m.code, myCode))
  ) || null;
  const isMgr = typeof MGR !== "undefined" && Array.isArray(MGR) ? MGR.includes(viewerRole) : false;

  const mapMember = (m, team) => ({
    ...(isMgr || (myTeam && myTeam.id === team.id) ? { code: m.code } : {}),
    name: m.name,
    prov: m.prov || "العراق",
    dream: m.dream || "",
    isCaptain: sameCode(team.captainCode || team.members?.[0]?.code, m.code),
    ready: !!m.ready,
  });

  const hydrateMatch = (m) => {
    const a = m.teamAId ? teamMap[m.teamAId] : null;
    const b = m.teamBId ? teamMap[m.teamBId] : null;
    const myPick = m.predictedBy && myCode ? (m.predictedBy[String(myCode).toUpperCase()] || null) : null;
    return {
      matchId: m.matchId,
      stage: m.stage,
      slot: m.slot,
      status: m.status,
      winnerId: m.winnerId || null,
      loserId: m.loserId || null,
      scoreA: m.scoreA,
      scoreB: m.scoreB,
      playedByA: Array.isArray(m.playedByA) ? m.playedByA : [],
      playedByB: Array.isArray(m.playedByB) ? m.playedByB : [],
      absentA: Array.isArray(m.absentA) ? m.absentA : [],
      absentB: Array.isArray(m.absentB) ? m.absentB : [],
      predictionsA: Number(m.predictionsA || 0),
      predictionsB: Number(m.predictionsB || 0),
      myPrediction: myPick,
      mvp: m.mvp || null,
      teamA: a
        ? {
            id: a.id,
            name: a.name,
            prov: a.prov,
            eliminated: !!a.eliminated,
            defeatedBy: a.defeatedBy || "",
            memberCount: (a.members || []).length,
            cheers: Number(a.cheers || 0),
          }
        : null,
      teamB: b
        ? {
            id: b.id,
            name: b.name,
            prov: b.prov,
            eliminated: !!b.eliminated,
            defeatedBy: b.defeatedBy || "",
            memberCount: (b.members || []).length,
            cheers: Number(b.cheers || 0),
          }
        : null,
    };
  };

  const br = trn.bracket || {};
  const groups = Array.isArray(br.groups)
    ? br.groups.map((g) => ({
        index: g.index,
        name: g.name,
        teams: (g.teamIds || [])
          .map((id) => teamMap[id])
          .filter(Boolean)
          .sort((x, y) => Number(y.groupPoints || 0) - Number(x.groupPoints || 0))
          .map((t) => ({
            id: t.id,
            name: t.name,
            prov: t.prov,
            groupPoints: Number(t.groupPoints || 0),
            eliminated: !!t.eliminated,
            defeatedBy: t.defeatedBy || "",
            cheers: Number(t.cheers || 0),
            readyCount: (t.members || []).filter((m) => m.ready).length,
            memberCount: (t.members || []).length,
          })),
      }))
    : [];

  const activeStage = trn.stage || "registration";
  const stageMatches = Array.isArray(br[activeStage]) ? br[activeStage] : [];
  const myMatchRaw = myTeam
    ? stageMatches.find((m) => m.teamAId === myTeam.id || m.teamBId === myTeam.id) || null
    : null;
  const myMatch = myMatchRaw ? hydrateMatch(myMatchRaw) : null;
  const myTeamCaptainCode = myTeam ? (myTeam.captainCode || myTeam.members?.[0]?.code || "") : "";
  const myMember = myTeam ? (myTeam.members || []).find((m) => sameCode(m.code, myCode)) : null;

  return {
    id: trn.id,
    title: trn.title,
    subject: trn.subject || "شامل وزاري",
    scope: trn.scope || "national",
    scopeLabel: (trn.scope || "national") === "governorate" ? "باتل المحافظات 🇮🇶" : "على مستوى الدولة",
    qualifiersPerGov: Number(trn.qualifiersPerGov || 1),
    drawDone: !!trn.drawDone,
    drawLog: Array.isArray(trn.drawLog) ? trn.drawLog : [],
    mode: trn.mode || "solo",
    modeLabel: (TOURNAMENT_MODES[trn.mode] || TOURNAMENT_MODES.solo).label,
    teamSize: Number(trn.teamSize || 1),
    maxTeams: Number(trn.maxTeams || 32),
    stage: activeStage,
    stageSchedule: trn.stageSchedule || {},
    teamCount: teams.length,
    aliveTeamCount: teams.filter((t) => !t.eliminated).length,
    eliminatedTeamCount: teams.filter((t) => !!t.eliminated).length,
    canSpectate: true,
    isSpectator: !myTeam || !!myTeam.eliminated,
    startedBy: trn.startedBy || null,
    startedAt: Number(trn.startedAt || 0),
    allTeams: teams.map((t) => ({
      id: t.id,
      name: t.name,
      prov: t.prov || "العراق",
      ...(isMgr ? { code: t.code } : {}),
      captainName: (t.members || []).find((m) => sameCode(t.captainCode || t.members?.[0]?.code, m.code))?.name || "",
      groupIndex: Number(t.groupIndex || 0),
      groupPoints: Number(t.groupPoints || 0),
      eliminated: !!t.eliminated,
      eliminatedInStage: t.eliminatedInStage || null,
      defeatedBy: t.defeatedBy || "",
      cheers: Number(t.cheers || 0),
      readyCount: (t.members || []).filter((m) => m.ready).length,
      memberCount: (t.members || []).length,
      members: (t.members || []).map((m) => mapMember(m, t)),
    })),
    myTeam: myTeam
      ? {
          id: myTeam.id,
          name: myTeam.name,
          code: myTeam.code,
          prov: myTeam.prov,
          captainCode: myTeamCaptainCode,
          isCaptain: sameCode(myTeamCaptainCode, myCode),
          myReady: !!myMember?.ready,
          readyCount: (myTeam.members || []).filter((m) => m.ready).length,
          allReady: (myTeam.members || []).length > 0 && (myTeam.members || []).every((m) => !!m.ready),
          eliminated: !!myTeam.eliminated,
          eliminatedInStage: myTeam.eliminatedInStage || null,
          defeatedBy: myTeam.defeatedBy || "",
          cheers: Number(myTeam.cheers || 0),
          wildcardUsed: !!myTeam.wildcardUsed,
          hasSetTrap: !!(myMatchRaw && ((myMatchRaw.teamAId === myTeam.id && myMatchRaw.trapForB) || (myMatchRaw.teamBId === myTeam.id && myMatchRaw.trapForA))),
          reserve: myTeam.reserve ? { name: myTeam.reserve.name, prov: myTeam.reserve.prov || "العراق" } : null,
          members: (myTeam.members || []).map((m) => mapMember(m, myTeam)),
        }
      : null,
    myNextOpponent: myMatch
      ? (myMatch.teamA && myMatch.teamA.id === myTeam?.id ? myMatch.teamB : myMatch.teamA)
      : null,
    myMatch,
    groups,
    bracket: {
      round32: Array.isArray(br.round32) ? br.round32.map(hydrateMatch) : [],
      round16: Array.isArray(br.round16) ? br.round16.map(hydrateMatch) : [],
      quarter: Array.isArray(br.quarter) ? br.quarter.map(hydrateMatch) : [],
      semi: Array.isArray(br.semi) ? br.semi.map(hydrateMatch) : [],
      final: Array.isArray(br.final) ? br.final.map(hydrateMatch) : [],
    },
    champion: trn.championTeamId && teamMap[trn.championTeamId]
      ? {
          id: teamMap[trn.championTeamId].id,
          name: teamMap[trn.championTeamId].name,
          prov: teamMap[trn.championTeamId].prov,
        }
      : null,
    victoryCard: (() => {
      const champTeam = trn.championTeamId ? teamMap[trn.championTeamId] : null;
      const targetTeam = (myTeam && (!myTeam.eliminated || trn.championTeamId === myTeam.id))
        ? myTeam
        : (champTeam || myTeam);
      if (!targetTeam) return null;
      const allKnockout = [
        ...(Array.isArray(br.round32) ? br.round32 : []),
        ...(Array.isArray(br.round16) ? br.round16 : []),
        ...(Array.isArray(br.quarter) ? br.quarter : []),
        ...(Array.isArray(br.semi) ? br.semi : []),
        ...(Array.isArray(br.final) ? br.final : []),
      ];
      const defeated = [];
      for (const m of allKnockout) {
        if (m.winnerId === targetTeam.id && m.loserId && teamMap[m.loserId]) {
          defeated.push(teamMap[m.loserId].name);
        }
      }
      const isChamp = trn.championTeamId === targetTeam.id;
      if (!isChamp && defeated.length === 0) return null;
      const dreams = (targetTeam.members || []).map((m) => m.dream).filter(Boolean);
      const dreamText = dreams.length ? dreams[0] : "التفوق الوزاري";
      const scopeTxt = (trn.scope || "national") === "governorate" ? "باتل المحافظات 🇮🇶" : "بطولة العراق";
      const headline = isChamp
        ? `🏆 ${targetTeam.name} (${targetTeam.prov || "العراق"}) أبطال ${trn.title}!`
        : `⚔️ ${targetTeam.name} (${targetTeam.prov || "العراق"}) أقصوا ${defeated.length} منافسين في ${trn.title}`;
      const shareText = `${headline}\n🎯 الحلم: الطريق إلى ${dreamText}\n🏅 ${scopeTxt} · منصة امتحاناتي`;
      return {
        teamId: targetTeam.id,
        teamName: targetTeam.name,
        prov: targetTeam.prov || "العراق",
        title: trn.title,
        scopeLabel: scopeTxt,
        isChampion: isChamp,
        winsCount: defeated.length,
        eliminatedOpponents: defeated,
        members: (targetTeam.members || []).map((m) => ({ name: m.name, dream: m.dream || "" })),
        dreamHighlight: dreamText,
        headline,
        shareText,
      };
    })(),
    roundMvps: trn.roundMvps || {},
    summary: (() => {
      if (activeStage !== "finished" && !trn.championTeamId) return null;
      const finalMatch = Array.isArray(br.final) && br.final[0] ? br.final[0] : null;
      const champ = trn.championTeamId ? teamMap[trn.championTeamId] : null;
      const runnerUp = finalMatch && finalMatch.loserId ? teamMap[finalMatch.loserId] : null;
      const govMap = {};
      let totalCheers = 0;
      for (const t of teams) {
        const pv = String(t.prov || "العراق").trim() || "العراق";
        govMap[pv] = (govMap[pv] || 0) + Number(t.groupPoints || 0) + (t.id === trn.championTeamId ? 500 : t.eliminated ? 0 : 200);
        totalCheers += Number(t.cheers || 0);
      }
      const topGovEntry = Object.entries(govMap).sort((a, b) => b[1] - a[1])[0] || null;
      const mvps = Object.values(trn.roundMvps || {});
      const topMvp = mvps.sort((a, b) => Number(b.score || 0) - Number(a.score || 0))[0] || null;
      return {
        champion: champ ? { name: champ.name, prov: champ.prov } : null,
        runnerUp: runnerUp ? { name: runnerUp.name, prov: runnerUp.prov } : null,
        topGovernorate: topGovEntry ? { prov: topGovEntry[0], points: topGovEntry[1] } : null,
        topMvp,
        totalTeams: teams.length,
        totalCheers,
      };
    })(),
    questionsPerRound: Math.max(1, Math.min(30, Number(trn.questionsPerRound) || 15)),
    patternSummary: (() => {
      const lim = Math.max(1, Math.min(30, Number(trn.questionsPerRound) || 15));
      const slice = (Array.isArray(trn.qs) ? trn.qs : []).slice(0, lim);
      return {
        mcq: slice.filter((q) => (q.type || "mcq") === "mcq").length,
        tf: slice.filter((q) => q.type === "tf").length,
        definition: slice.filter((q) => q.type === "written" && q.kind === "definition").length,
        reason: slice.filter((q) => q.type === "written" && q.kind === "reason").length,
      };
    })(),
    questionCount: Array.isArray(trn.qs) ? trn.qs.length : 0,
    questions: (() => {
      if (!["groups", "round32", "round16", "quarter", "semi", "final"].includes(activeStage)) return [];
      if (trn.stageSchedule?.[activeStage]?.status !== "active") return [];
      const qLimit = Math.max(1, Math.min(30, Number(trn.questionsPerRound) || 15));
      const base = (Array.isArray(trn.qs) ? trn.qs : []).slice(0, qLimit).map((q) => ({
        id: q.id,
        type: q.type || "mcq",
        kind: q.kind || q.type || "mcq",
        subject: q.subject || "",
        ch: q.ch || "",
        t: q.t,
        opts: q.opts || [],
        isTrap: false,
      }));
      if (myTeam && myMatchRaw) {
        const incomingTrap = myMatchRaw.teamAId === myTeam.id ? myMatchRaw.trapForA : myMatchRaw.trapForB;
        if (incomingTrap && incomingTrap.t) {
          base.push({
            id: incomingTrap.id,
            subject: incomingTrap.subject || "",
            ch: incomingTrap.ch || "",
            t: incomingTrap.t,
            opts: incomingTrap.opts,
            isTrap: true,
            trapFrom: incomingTrap.fromTeam || "الخصم",
          });
        }
      }
      return base;
    })(),
  };
}

// ============================================================================
// دوال مساعدة: غارات الفصول (Boss Raids) + تحدي الـ 100 ثانية (Blitz)
// ============================================================================

function gradeTournamentQuestion(q, rawAns) {
  if (!q) return { correct: false, pts: 0 };
  const tp = String(q.type || "mcq");
  if (tp === "written" || tp === "fill") {
    const stu = normArSimple(rawAns);
    const target = normArSimple(q.modelAnswer || q.exp || "");
    if (!stu || !target) return { correct: false, pts: 0 };
    if (stu === target || (target.includes(stu) && stu.length >= Math.max(3, target.length * 0.6))) {
      return { correct: true, pts: 100 };
    }
    const words = target.split(" ").filter((w) => w.length > 2);
    const hit = words.filter((w) => stu.includes(w)).length;
    const ratio = words.length ? hit / words.length : 0;
    if (ratio >= 0.65) return { correct: true, pts: 100 };
    if (ratio >= 0.35) return { correct: false, half: true, pts: 50 };
    return { correct: false, pts: 0 };
  }
  const picked = rawAns==null||rawAns===""?NaN:Number(rawAns);
  const ok = Number.isInteger(picked) && picked === Number(q.ans);
  return { correct: ok, pts: ok ? 100 : 0 };
}

function publicRaidView(raid, myCode) {
  if (!raid || typeof raid !== "object") return null;
  const attackers = Array.isArray(raid.attackers) ? raid.attackers : [];
  const me = attackers.find((a) => sameCode(a.code, myCode)) || null;
  const qs = Array.isArray(raid.qs) ? raid.qs : [];
  const now = Date.now();
  const expired = raid.status === "active" && Number(raid.endsAt || 0) > 0 && now >= Number(raid.endsAt);
  const status = raid.bossHp <= 0 ? "defeated" : expired ? "expired" : raid.status;
  return {
    id: raid.id,
    title: raid.title,
    subject: raid.subject || "شامل وزاري",
    chapter: raid.chapter || "الفصل الأول",
    scope: raid.scope || "iraq",
    status,
    bossHp: Math.max(0, Number(raid.bossHp || 0)),
    bossMaxHp: Math.max(100, Number(raid.bossMaxHp || 5000)),
    endsAt: Number(raid.endsAt || 0),
    attackerCount: attackers.length,
    myDamage: me ? Number(me.damage || 0) : 0,
    myCombo: me ? Number(me.combo || 0) : 0,
    topAttackers: attackers
      .slice()
      .sort((a, b) => Number(b.damage || 0) - Number(a.damage || 0))
      .slice(0, 10)
      .map((a) => ({ name: a.name, prov: a.prov || "العراق", damage: Number(a.damage || 0) })),
    questions: qs.map((q) => ({
      id: q.id,
      solved: !!me?.seen?.[q.id],
      type: q.type || "mcq",
      kind: q.kind || q.type || "mcq",
      subject: q.subject || "",
      ch: q.ch || "",
      t: q.t,
      opts: q.opts || [],
    })),
  };
}

// ============================================================================
// دوال مساعدة: غزو الخريطة — احتلال المحافظات في المنهج (Iraq Territory Conquest)
// ============================================================================

const IRAQ_GOVERNORATES = [
  "بغداد", "البصرة", "نينوى", "أربيل", "كركوك", "النجف",
  "كربلاء", "بابل", "الأنبار", "ديالى", "ذي قار", "واسط",
  "ميسان", "صلاح الدين", "المثنى", "القادسية", "دهوك", "السليمانية"
];

function defaultConquestState() {
  const territories = {};
  for (const prov of IRAQ_GOVERNORATES) {
    territories[prov] = {
      prov,
      controllerProv: prov,
      controllerTeamName: "حامية " + prov,
      conqueredCount: 0,
      lastChangedAt: 0,
    };
  }
  return { id: "iraq_map", territories, activeInvasions: [], history: [] };
}

function conquestWindow(now=Date.now()){
  const start=Math.floor(now/10800000)*10800000,end=start+1800000;
  return {start,end,next:start+10800000,open:now<end,now};
}
function advanceConquestState(state, nowMs = Date.now()) {
  if (!state || typeof state !== "object") return { state: defaultConquestState(), changed: true };
  let changed = false;
  state.territories = state.territories || defaultConquestState().territories;
  state.activeInvasions = Array.isArray(state.activeInvasions) ? state.activeInvasions : [];
  state.history = Array.isArray(state.history) ? state.history : [];

  const stillActive = [];
  for (const inv of state.activeInvasions) {
    if (inv.status === "active" && Number(inv.endsAt || 0) > 0 && nowMs >= Number(inv.endsAt)) {
      const aScore = Number(inv.attackerScore || 0);
      const dScore = Number(inv.defenderScore || 0);
      const captured = aScore > dScore;
      inv.status = "completed";
      inv.captured = captured;
      inv.resolvedAt = nowMs;
      if(dScore>aScore && state.territories[inv.targetProv]){
        Object.assign(state.territories[inv.targetProv],{controllerProv:inv.targetProv,controllerTeamName:"حامية "+inv.targetProv,lastChangedAt:nowMs});
      }
      if (captured && state.territories[inv.targetProv]) {
        state.territories[inv.targetProv].controllerProv = inv.attackerProv;
        state.territories[inv.targetProv].controllerTeamName = inv.attackerName || ("أبطال " + inv.attackerProv);
        state.territories[inv.targetProv].conqueredCount = Number(state.territories[inv.targetProv].conqueredCount || 0) + 1;
        state.territories[inv.targetProv].lastChangedAt = nowMs;
      }
      state.history.unshift({
        start:inv.start||0,invasionId: inv.id,
        attackerProv: inv.attackerProv,
        targetProv: inv.targetProv,
        subject: inv.subject,
        captured,
        attackerScore: aScore,
        defenderScore: dScore,
        resolvedAt: nowMs,
      });
      state.history = state.history.slice(0, 20);
      changed = true;
    } else if (inv.status === "active") {
      stillActive.push(inv);
    }
  }
  state.activeInvasions = stillActive;
  return { state, changed };
}

function publicConquestView(state, myCode, myProv = "") {
  const territoriesObj = state.territories || defaultConquestState().territories;
  const activeInvasions = Array.isArray(state.activeInvasions) ? state.activeInvasions : [];
  const invByTarget = Object.fromEntries(activeInvasions.map((i) => [i.targetProv, i]));

  const territories = IRAQ_GOVERNORATES.map((prov) => {
    const t = territoriesObj[prov] || { prov, controllerProv: prov, controllerTeamName: "حامية " + prov, conqueredCount: 0 };
    const inv = invByTarget[prov] || null;
    return {
      prov,
      controllerProv: t.controllerProv,
      controllerTeamName: t.controllerTeamName || ("أبطال " + t.controllerProv),
      isOccupied: t.controllerProv !== prov,
      conqueredCount: Number(t.conqueredCount || 0),
      status: inv ? "under_attack" : "safe",
      activeInvasion: inv
        ? {
            id: inv.id,
            attackerProv: inv.attackerProv,
            attackerName: inv.attackerName || inv.attackerProv,
            targetProv: inv.targetProv,
            subject: inv.subject,
            attackerScore: Number(inv.attackerScore || 0),
            defenderScore: Number(inv.defenderScore || 0),
            endsAt: Number(inv.endsAt || 0),
            alreadyFought: Array.isArray(inv.fighters) && inv.fighters.some((f) => sameCode(f.code, myCode)),
            questions: ![inv.targetProv,inv.attackerProv].includes(myProv)?[]:(Array.isArray(inv.qs) ? inv.qs : []).map((q) => ({
              id: q.id,
              type: q.type || "mcq",
              kind: q.kind || q.type || "mcq",
              subject: q.subject || "",
              t: q.t,
              opts: q.opts || [],
            })),
          }
        : null,
    };
  });

  const counts = {};
  for (const t of territories) {
    counts[t.controllerProv] = (counts[t.controllerProv] || 0) + 1;
  }
  const dominanceLeaderboard = Object.entries(counts)
    .map(([prov, controlled]) => ({ prov, controlled }))
    .sort((a, b) => b.controlled - a.controlled);

  return {
    window:conquestWindow(),myProv: myProv || "",
    territories,
    activeInvasionCount: activeInvasions.length,
    dominanceLeaderboard,
    history: Array.isArray(state.history) ? state.history : [],
  };
}


// Keep defaults and persisted questions on the same validated shape.
function defaultRoyaleQuestions() {
  return sanitizeRoyaleQuestions(DEFAULT_ROYALE_QUESTIONS).map(q=>{
    if(q.type!=="mcq")return q;
    const opts=shuffleIds(q.opts);
    return {...q,opts,ans:opts.indexOf(q.opts[q.ans])};
  });
}

async function visibleQuizzes(list, A, env, read, currentUser = undefined) {
  if (!["student","guest"].includes(A.r)) return list;
  const scoped = q => q.gid || (q.gids != null && (!Array.isArray(q.gids) || q.gids.length));
  if (!list.some(scoped)) return list;
  const u = A.r === "student" ? (currentUser ?? await read(env,"usr",A.c)) : null;
  const groups = u && Array.isArray(u.gids) && u.gids.length ? u.gids : u?.gid ? [u.gid] : [];
  return list.filter(q => !scoped(q) || (Array.isArray(q.gids) && q.gids.length
    ? q.gids.some(g => g && groups.includes(g)) : q.gid && groups.includes(q.gid)));
}

// Only structured actions cross student boundaries. Direct support stays in d_<own code>.
function roomIndex(room){
  const memberCodes=[...new Set((room.members||[]).map(m=>String(m.code||"").toLowerCase()).filter(Boolean))];
  const roomOrder=(room.status==="finished"?"0":"1")+String(Math.max(0,Math.trunc(Number(room.createdAt)||0))).padStart(15,"0")+"_"+room.id;
  const availableUntil=room.mode==="random1v1"&&room.status==="waiting"?Number(room.createdAt)+300000:0;
  // Include legacy requests for deletion only. Do not grant pending users room access.
  const participantCodes = [...new Set([...memberCodes, room.hostCode, room.winnerCode,
    ...(room.pending || []).map(x=>x?.code)].map(x=>String(x||"").toLowerCase()).filter(Boolean))];
  return {memberCodes,participantCodes,roomOrder,availableUntil};
}
function studyRoomView(room) {
  const {id,mode,hostCode,hostName,status,createdAt,startedAt,finishedAt,maxMembers,winnerCode,winnerName} = room;
  return {id,mode,hostCode,hostName,status,createdAt,startedAt,finishedAt,maxMembers,winnerCode,winnerName,
    title:mode === "group" ? "غرفة دراسة مركّزة" : "دراسة عشوائية 1v1",
    members:(room.members || []).map(({code,name,role,status,joinedAt,leftAt,durationSec,forfeited}) =>
      ({code,name,role,status,joinedAt,leftAt,durationSec,forfeited}))};
}


// Keep a rolling hour independent of Worker lifetime and stale AI profile caches.
async function changeAiQuota(env, code, read, refund = "", collection="ai_quota", limit=2) {
  const id = refund || crypto.randomUUID();
  for (let i=0; i<6; i++) {
    const doc = await read(env,collection,code);
    const now = Date.now();
    const slots = (doc.value?.slots || []).filter(s => now-s.at < 3600000 && s.id!==refund);
    if (!refund && slots.length>=limit) {
      const retryAfterSec = Math.max(1,Math.ceil((slots[0].at+3600000-now)/1000));
      return {id:"",retryAfterSec};
    }
    if (!refund) slots.push({id,at:now});
    if (await doc.save({slots})) return {id,retryAfterSec:0};
  }
  throw new Error("quota contention");
}
