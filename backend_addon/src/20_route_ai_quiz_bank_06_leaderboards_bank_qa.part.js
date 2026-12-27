// 19) الترتيب الشهري للطلاب في المسابقات (أفضل 20 + ترتيب الطالب الفعلي)
if (p === "/api/quiz/monthly-leaderboard") {
  return seasonBoard(env,A,url);
}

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
    const gs = (requestExamGroups ?? await stuG(env, A));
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
  if (!MGR.includes(A.r)) {
    slice = slice.map(({ ans, modelAnswer, exp, answer, correctIndex, explanation, ...rest }) => rest);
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

// 21) التسميع الصوتي الذكي ومقارنة الجواب بالنموذجي الوزاري: POST /api/ai/recite-check
if (p === "/api/quiz/delete" && req.method === "POST" && MGR.includes(A.r)) {
  const id = String(body.id || "").trim();
  if (!id) return bad("معرف المسابقة مطلوب");
  const qz = await fget(env, "qz", id);
  if (!qz) return bad("المسابقة غير موجودة", 404);
  if (!["owner", "admin", "deputy"].includes(A.r) && qz.by !== A.c) return bad("غير مسموح", 403);
  await fdel(env, "qz", id);
  bust("quizzes"); bust("qzList");
  return J({ ok: true, id });
}

