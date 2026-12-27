// 12) توليد أسئلة وأجوبة المسابقة حصرياً من ملزمة السادس إعدادي (PDF أو نص): POST /api/quiz/generate-from-booklet
if (p === "/api/quiz/generate-from-booklet" && req.method === "POST" && MGR.includes(A.r)) {
  if (!ipRate("qzg|" + A.c, 10, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  if (!env.GEMINI_API_KEY) return bad("مفتاح GEMINI_API_KEY غير مضبوط على السيرفر");
  const BANK_MAX_PER_SUBJECT = 5000;
  const count = Math.max(1, Math.min(60, Number(body.count) || 15));
  const text = String(body.text || "").trim().slice(0, 120000);
  const pdfBase64 = typeof body.pdfBase64 === "string" ? body.pdfBase64 : "";
  if (pdfBase64 && (!pdfBase64.startsWith("JVBER") || pdfBase64.length > 5500000 || !/^[A-Za-z0-9+/=]+$/.test(pdfBase64))) return bad("ملف PDF غير صالح أو كبير جداً");
  if (!text && !pdfBase64) return bad("أرفق ملف الملزمة (PDF) أو نصها");

  /** @type {any[]} */
  const parts = [
    {
      text: "أنت أستاذ خبير في منهج السادس إعدادي بالعراق. استخرج " + count + " سؤال حصرياً من داخل هذه الملزمة فقط (ومن النقاط المهمة والملونة فيها)، وقسّمها تلقائياً حسب الفصول والمواضيع (ch و topic) ووزّعها تلقائياً على الأنماط الأربعة التالية بالتساوي:\n1) mcq: اختيار من متعدد (4 خيارات في opts و ans هو رقم الخيار الصحيح)\n2) tf: صح أو خطأ (opts: [\"صح\", \"خطأ\"] و ans: 0 أو 1)\n3) fill: ملء الفراغ (opts: [] و exp يحتوي الجواب الدقيق للفراغ)\n4) written: مقالي / وزاري (opts: [] و exp يحتوي الحل النموذجي الكامل من الملزمة)\nاستخرج الحل الصحيح والشرح من داخل الملزمة نفسها دون أي معلومة خارجية. أعد النتيجة بصيغة JSON فقط بدون أي نص إضافي: {\"questions\":[{\"type\":\"mcq\",\"t\":\"نص السؤال\",\"opts\":[\"خيار1\",\"خيار2\",\"خيار3\",\"خيار4\"],\"ans\":0,\"pts\":10,\"ch\":\"الفصل الأول\",\"topic\":\"اسم الموضوع\",\"exp\":\"الحل النموذجي من الملزمة\"}]}."
    }
  ];
  if (text) parts.push({ text: "نص الملزمة:\n" + text });
  if (pdfBase64) parts.push({ inlineData: { mimeType: "application/pdf", data: pdfBase64 } });

  const bookletRes = await callGeminiWithFallback(
    String(env.GEMINI_API_KEY || "").trim(),
    {
      contents: [{ role: "user", parts }],
      generationConfig: { responseMimeType: "application/json", temperature: 0.2 },
    },
    getGeminiModelChain(env, true)
  );
  const j = bookletRes.json || {};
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
    const toSave = questions.filter((item) => item && typeof item.t === "string" && item.t.trim().length > 0).slice(0, remaining);
    await Promise.all(toSave.map((item) => {
      const qid = genCode(10);
      const qType = ["mcq", "tf", "fill", "written"].includes(String(item.type || "")) ? String(item.type) : "mcq";
      const opts = qType === "tf" ? ["صح", "خطأ"] : (qType === "mcq" ? (Array.isArray(item.opts) ? item.opts.map((o) => String(o || "").trim().slice(0, 300)).filter(Boolean).slice(0, 6) : []) : []);
      const ans = opts.length ? Math.max(0, Math.min(opts.length - 1, Math.floor(Number(item.ans) || 0))) : 0;
      const pts = Math.max(1, Math.min(100, Number(item.pts) || 10));
      return fset(env, "qbk", qid, {
        id: qid, subject: subj, type: qType, t: String(item.t).trim().slice(0, 1500), opts,
        ans, chapter: String(item.ch || body.chapter || "عام").trim(), topic: String(item.topic || "عام").trim(), modelAnswer: String(item.exp || "").trim().slice(0, 2000), gids: Array.isArray(body.gids) ? body.gids : [], by: A.c, pts, at: Date.now()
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
  let visible = all;
  if (A.r === "student" && typeof stuG === "function") {
    const gs = (requestExamGroups ?? await stuG(env, A));
    visible = all.filter((q) => !Array.isArray(q.gids) || !q.gids.length || q.gids.some((g) => gs.includes(g)));
  }
  let questions = subj ? visible.filter((q) => q.subject === subj) : visible;
  // الطلاب لا يتلقون الإجابات الصحيحة ولا الحل النموذجي؛ التصحيح يتم عبر /api/bank/check
  if (!MGR.includes(A.r)) questions = questions.map(({ ans, modelAnswer, exp, answer, correctIndex, explanation, ...rest }) => rest);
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
    type: ["mcq", "tf", "fill", "written", "voice"].includes(body.type) ? body.type : "mcq",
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
    type: body.type !== undefined && ["mcq", "tf", "fill", "written", "voice"].includes(body.type) ? body.type : existing.type,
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

// 14c) حذف سؤال من البنك (للمالك والإدارة): POST /api/bank/delete
if (p === "/api/bank/delete" && req.method === "POST") {
  if (A.r !== "owner" && !MGR.includes(A.r)) return bad("هذا الإجراء متاح للإدارة والمالك فقط", 403);
  const ids = (Array.isArray(body.ids)
    ? body.ids.map((x) => String(x || "").trim()).filter(Boolean)
    : (String(body.id || "").trim() ? [String(body.id || "").trim()] : [])).slice(0, 100);
  if (!ids.length) return bad("معرف السؤال مطلوب");
  if (!["owner", "admin", "deputy"].includes(A.r)) {
    for (const qid of ids) {
      const q = await fget(env, "qbk", qid, ["by"]);
      if (q && q.by && q.by !== A.c) return bad("لا يمكنك حذف سؤال أنشأه مستخدم آخر", 403);
    }
  }
  await Promise.all(ids.map((qid) => fdel(env, "qbk", qid)));
  if (typeof MEM !== "undefined" && MEM.has("qbank")) {
    const cur = MEM.get("qbank");
    if (cur && Array.isArray(cur.v)) {
      const delSet = new Set(ids);
      cur.v = cur.v.filter((x) => !delSet.has(String(x && x.id || "")));
    }
  }
  bust("qbank");
  try {
    const cfCache = typeof caches !== "undefined" ? /** @type {any} */ (caches).default : null;
    if (cfCache && typeof SH === "function") {
      await cfCache.delete(SH("qbank"));
    }
  } catch (_) { /* non-fatal */ }
  return J({ ok: true, id: ids[0], deletedCount: ids.length });
}

// 15) تصحيح إجابة الطالب الكتابية أو الصوتية في «اختبر نفسك» مقارنةً بالحل النموذجي من الملزمة: POST /api/bank/check
if (p === "/api/bank/check" && req.method === "POST") {
  if (!ipRate("bchk|" + A.c, 60, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const id = String(body.id || "");
  const all = await memo("qbank", 300000, () => fq(env, "qbk", [], 50000), true);
  const q = all.find((x) => x.id === id) || (await fget(env, "qbk", id));
  if (!q) return bad("السؤال غير موجود", 404);
  if (!(await visibleQuizzes([q],A,env,fget)).length) return bad("غير موجود",404);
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
  if ((q.type === "mcq" || q.type === "tf") && Array.isArray(q.opts) && q.opts.length) {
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

  if (A.r === "student" && !ipRate("bchk_hr|" + A.c, 1, 3600000)) {
    return bad("المتاح: تصحيح واحد بالذكاء الاصطناعي كل ساعة؛ استخدم التصحيح المحلي الفوري.", 429);
  }
  if (A.r === "guest" && !ipRate("bchk_hr_g|" + (req.headers.get("CF-Connecting-IP") || "x"), 1, 3600000)) {
    return bad("المتاح للضيف: تصحيح واحد بالذكاء الاصطناعي كل ساعة. سجّل بحساب Google للمتابعة.", 429);
  }

  if (!env.GEMINI_API_KEY) {
    const normStudent = normArSimple(studentAns);
    const words = normArSimple(model).split(/\s+/).filter((w) => w.length > 2);
    const hit = words.filter((w) => normStudent.includes(w)).length;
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

  let chkRes;
  try {
    chkRes = await callGeminiWithFallback(
      String(env.GEMINI_API_KEY || "").trim(),
      {
        contents: [{
          role: "user",
          parts: [{
            text: "أنت مصحح خبير في مركز الفحص للامتحانات الوزارية (السادس الإعدادي - العراق). قيّم إجابة الطالب مقارنةً بالحل النموذجي بدقة وعدالة: تسامح مع الأخطاء الإملائية البسيطة (الهمزة، التاء المربوطة، ال التعريف) وركّز على صحة المعنى العلمي، القانون، الوحدة، والخطوات الأساسية، واذكر سبب أي خصم في الدرجة.\nأعد JSON فقط: {\"correct\":true,\"score\":8,\"feedback\":\"توضيح مختصر مع سبب الدرجة والحل النموذجي\"}.\nالمادة: " + (q.subject || "عام") + "\nالسؤال: " + q.t + "\nالحل النموذجي: " + model + "\nالدرجة العظمى: " + maxPts + "\nإجابة الطالب: " + studentAns
          }]
        }],
        generationConfig: { responseMimeType: "application/json", temperature: 0.1 },
      },
      getGeminiModelChain(env, true)
    );
  } catch (_) {
    chkRes = { ok: false };
  }
  if (!chkRes || !chkRes.ok) {
    if (A.r === "student") ipRateRefund("bchk_hr|" + A.c);
    else if (A.r === "guest") ipRateRefund("bchk_hr_g|" + (req.headers.get("CF-Connecting-IP") || "x"));
    return bad("تعذّر التصحيح بالذكاء الاصطناعي حالياً. حاول بعد قليل.", 503);
  }
  const j = chkRes.json || {};
  let out = {};
  try { out = JSON.parse(j?.candidates?.[0]?.content?.parts?.[0]?.text || "{}"); } catch (_) { /* non-fatal */ }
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

