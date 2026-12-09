// @ts-check
// ===== دوال مساعدة للمسابقات (ضعها على مستوى الملف خارج دالة api) =====
const QLOCK = new Set();
function sameCode(a, b) { return String(a || "").toLowerCase() === String(b || "").toLowerCase(); }
function quizEndMs(q) {
  if (q && q.open24h) return Date.now() + 86400000;
  return Number(q.start || 0) + Math.max(1, Number(q.mins) || 15) * 60000;
}
function normArabic(s) {
  return String(s || "")
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670\u0640]/g, "")
    .replace(/[أإآ]/g, "ا")
    .replace(/ى/g, "ي")
    .replace(/ة/g, "ه")
    .replace(/[^\p{L}\p{N}\s]/gu, " ")
    .replace(/\s+/g, " ")
    .trim();
}
function checkWrittenMatch(studentRaw, modelRaw) {
  const s = normArabic(studentRaw);
  const m = normArabic(modelRaw);
  if (!s || !m) return false;
  if (s === m) return true;
  if (m.length >= 4 && (s.includes(m) || (s.length >= 4 && m.includes(s)))) return true;
  const words = m.split(" ").filter((w) => w.length > 1);
  if (!words.length) return s === m;
  const hit = words.filter((w) => s.includes(w)).length;
  return hit / words.length >= 0.65;
}
function cleanAnswers(raw, qs) {
  const src = Array.isArray(raw) ? raw : [];
  return (qs || []).map((item, i) => {
    const v = src[i];
    const tp = String(item.type || (Array.isArray(item.opts) && item.opts.length ? "mcq" : "written"));
    if (tp === "written" || !(item.opts && item.opts.length)) {
      return typeof v === "string" ? v.trim().slice(0, 500) : "";
    }
    return Number.isInteger(v) && v >= 0 && v < (item.opts || []).length ? v : -1;
  });
}
function scoreQuiz(q, answers) {
  let score = 0;
  const review = (q.qs || []).map((item, i) => {
    const tp = String(item.type || (Array.isArray(item.opts) && item.opts.length ? "mcq" : "written"));
    if (tp === "written" || !(item.opts && item.opts.length)) {
      const model = String(item.modelAnswer || item.exp || "").trim();
      const ok = checkWrittenMatch(answers[i], model);
      if (ok) score += Number(item.pts || 10);
      return { type: "written", ans: -1, modelAnswer: model, exp: String(item.exp || ""), ok };
    }
    const ok = answers[i] === Number(item.ans);
    if (ok) score += Number(item.pts || 10);
    return { type: tp, ans: Number(item.ans) || 0, exp: String(item.exp || ""), ok };
  });
  return { score, review };
}
// يخفي الإجابات الصحيحة عن غير المشرفين، ويخفي الأسئلة نفسها قبل موعد البدء
function publicQuiz(q, nowMs, isMgr, myScore) {
  const started = !!q.open24h || nowMs >= Number(q.start || 0);
  const qs = isMgr
    ? (q.qs || [])
    : started
      ? (q.qs || []).map((it) => ({
          t: it.t,
          type: it.type || (Array.isArray(it.opts) && it.opts.length ? "mcq" : "written"),
          opts: it.opts || [],
          pts: Number(it.pts || 10),
          ch: it.ch,
        }))
      : [];
  return {
    id: q.id,
    title: q.title,
    start: q.start,
    mins: q.mins,
    ended: !!q.ended && !q.open24h,
    open24h: !!q.open24h,
    qs,
    myScore: myScore == null ? null : myScore,
  };
}

// دالة مساعدة: خلط مصفوفة عشوائياً (Fisher-Yates)
function shuffleArr(arr) {
  const a = arr.slice();
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    const tmp = a[i];
    a[i] = a[j];
    a[j] = tmp;
  }
  return a;
}

// دالة مساعدة: سحب أسئلة من بنك الأسئلة لتحدي 24 ساعة مع تقليل التكرار لكل لاعب
// دالة مساعدة: معرف مختصر ثابت للمادة
function subjKey(subj) {
  const s = String(subj || "عام").trim();
  let h = 0;
  for (let i = 0; i < s.length; i++) h = ((h << 5) - h + s.charCodeAt(i)) | 0;
  return "s" + (h >>> 0).toString(36);
}

// دالة مساعدة: قراءة بنك الأسئلة بكاش ساعة كاملة (مستندات مجمعة qpack + التوافق مع qbk)
async function loadBankQuestions(env, subj) {
  const s = String(subj || "").trim();
  const cacheKey = s ? "qbank_s:" + s : "qbank";
  return memo(cacheKey, 3600000, async () => {
    const [packs, legacy] = await Promise.all([
      s ? fq(env, "qpack", [["subject", s]]) : fq(env, "qpack", []),
      s ? fq(env, "qbk", [["subject", s]]) : fq(env, "qbk", []),
    ]);
    packs.sort((a, b) => (Number(a.packIndex) || 0) - (Number(b.packIndex) || 0));
    const out = [];
    for (const pk of packs) {
      if (Array.isArray(pk.items)) out.push(...pk.items);
    }
    if (legacy.length) out.push(...legacy);
    return out;
  }, true);
}

// دالة مساعدة: حفظ الأسئلة في مستندات مجمعة (100 سؤال بالمستند، بحد أقصى 4000 سؤال لكل مادة)
async function saveToBankPacks(env, subj, newItems) {
  const s = String(subj || "السادس إعدادي").trim();
  if (!newItems.length) return 0;
  const packs = await fq(env, "qpack", [["subject", s]]);
  packs.sort((a, b) => (Number(a.packIndex) || 0) - (Number(b.packIndex) || 0));
  const existingTotal = packs.reduce((acc, pk) => acc + (Array.isArray(pk.items) ? pk.items.length : 0), 0);
  const remaining = Math.max(0, 4000 - existingTotal);
  const toSave = newItems.slice(0, remaining);
  if (!toSave.length) return 0;

  const sk = subjKey(s);
  const writes = [];
  let idx = 0;
  let lastPack = packs.length ? packs[packs.length - 1] : null;
  let nextPackIdx = lastPack ? (Number(lastPack.packIndex) || 0) + 1 : 0;

  if (lastPack && Array.isArray(lastPack.items) && lastPack.items.length < 100) {
    const space = 100 - lastPack.items.length;
    const chunk = toSave.slice(0, space);
    idx += chunk.length;
    const updatedItems = [...lastPack.items, ...chunk];
    writes.push(fset(env, "qpack", lastPack.id, {
      id: lastPack.id,
      subject: s,
      packIndex: Number(lastPack.packIndex) || 0,
      count: updatedItems.length,
      items: updatedItems,
      at: Date.now(),
    }));
  }

  while (idx < toSave.length) {
    const chunk = toSave.slice(idx, idx + 100);
    idx += chunk.length;
    const pid = "pk_" + sk + "_" + nextPackIdx;
    writes.push(fset(env, "qpack", pid, {
      id: pid,
      subject: s,
      packIndex: nextPackIdx,
      count: chunk.length,
      items: chunk,
      at: Date.now(),
    }));
    nextPackIdx++;
  }

  await Promise.all(writes);
  bust("qbank");
  bust("qbank_s:" + s);
  return toSave.length;
}

async function buildBankQuizForPlayers(env, playerCodes, count = 10) {
  const all = await loadBankQuestions(env, "");
  const valid = all.filter((q) => {
    if (!q || !q.t) return false;
    const tp = String(q.type || "mcq");
    if (tp === "written") return !!String(q.modelAnswer || q.exp || "").trim();
    return Array.isArray(q.opts) && q.opts.length >= 2;
  });
  if (!valid.length) return null;

  const codes = [...new Set((playerCodes || []).map((c) => String(c || "").trim().toLowerCase()).filter(Boolean))];
  const seenDocs = await Promise.all(codes.map((c) => fget(env, "qseen", c).catch(() => null)));
  const seenSet = new Set();
  for (const d of seenDocs) {
    if (d && Array.isArray(d.ids)) {
      for (const id of d.ids) seenSet.add(String(id));
    }
  }

  const unseen = shuffleArr(valid.filter((q) => !seenSet.has(String(q.id))));
  const seen = shuffleArr(valid.filter((q) => seenSet.has(String(q.id))));
  const picked = unseen.slice(0, count);
  if (picked.length < count) {
    picked.push(...seen.slice(0, count - picked.length));
  }

  const pickedIds = picked.map((q) => String(q.id));
  await Promise.all(
    codes.map((c, idx) => {
      const prev = seenDocs[idx] && Array.isArray(seenDocs[idx].ids) ? seenDocs[idx].ids.map(String) : [];
      const merged = [...pickedIds, ...prev.filter((id) => !pickedIds.includes(id))].slice(0, 150);
      return fset(env, "qseen", c, { ids: merged, at: Date.now() }).catch(() => {});
    })
  );

  const qid = "bk_" + genCode(9);
  const quiz = {
    id: qid,
    title: "⚡ تحدي بنك الأسئلة المفتوح (24 ساعة)",
    start: Date.now(),
    mins: 15,
    ended: false,
    open24h: true,
    qs: picked.map((q) => ({
      t: q.t,
      type: q.type || "mcq",
      opts: Array.isArray(q.opts) ? q.opts : [],
      ans: Number(q.ans) || 0,
      modelAnswer: String(q.modelAnswer || q.exp || ""),
      pts: Number(q.pts) || 10,
      ch: q.chapter || q.ch || "",
      exp: String(q.modelAnswer || q.exp || ""),
    })),
    by: "BANK_24H",
  };
  await fset(env, "qz", qid, quiz);
  return quiz;
}

