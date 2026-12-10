// @ts-check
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

function buildStudentAiContext(prof, user) {
  const s = summarizeAiProfile(prof);
  const lines = [
    "بيانات حساب الطالب المربوطة مباشرة معك لتخصيص الشرح والمراجعة:",
    `- الاسم: ${String(user.n || user.name || "طالب سادس")}${user.dreamTitle ? " (اللقب/الهدف: " + user.dreamTitle + ")" : ""}`,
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
      .map((m) => `[${m.subject}/${m.chapter}] س: ${m.q} | إجابة الطالب: ${m.studentAns || "تخطّي"} | الصحيح: ${m.modelAns}`)
      .join("\n  ");
    lines.push(`- أحدث الأخطاء المسجلة:\n  ${mkStr}`);
  }
  lines.push("استخدم هذه البيانات عند طلب الطالب تحليل أخطائه أو عمل خطة مراجعة مركزة أو اختباره في نقاط ضعفه.");
  return lines.join("\n");
}
