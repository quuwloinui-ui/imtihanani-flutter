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
