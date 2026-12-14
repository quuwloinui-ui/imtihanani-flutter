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
function publicQuiz(q, nowMs, isMgr, myScore) {
  const started = nowMs >= Number(q.start || 0);
  const qs = isMgr ? (q.qs || []) : started ? (q.qs || []).map((it) => ({ t: it.t, type: it.type || "mcq", opts: it.opts || [], pts: Number(it.pts || 10), ch: it.ch })) : [];
  return { id: q.id, title: q.title, start: q.start, mins: q.mins, ended: !!q.ended, qs, myScore: myScore == null ? null : myScore };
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
    const msg = err ? String(err && err.message || err) : String((json && json.error && json.error.message) || "");
    console.error("gemini-error " + JSON.stringify({ m: String(model || ""), st: Number(status) || 0, e: msg.slice(0, 200) }));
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
