// @ts-check
  // ---------- طريق المليون ----------
  if (p.startsWith("/api/millionaire/")) {
    const PRIZES = [100, 200, 300, 500, 1000, 2000, 4000, 8000, 16000, 32000, 64000, 125000, 250000, 500000, 1000000];
    const pool = async () => memo("mil_pool", 600000, async () => {
      let mini = [];
      try { const r = await env.ASSETS.fetch(new Request(new URL("/assets/assets/data/ministerial_questions_2027.json", url.origin))); if (r.ok) mini = await r.json(); } catch (e) { /* البنك وحده */ }
      const bank = await fq(env, "qbk", [], 50000);
      return [
        ...bank.filter((q) => q.type === "mcq" && Array.isArray(q.opts) && q.opts.length >= 4).map((q) => ({ subject: q.subject, chapter: q.chapter || "عام", topic: "", gids: q.gids, q: q.t, a: q.opts[q.ans], wrong: q.opts.filter((_, i) => i !== Number(q.ans)) })),
        ...mini.filter(x=>!x.needsEducationalReview).map((q) => ({ subject: q.subject, chapter: q.chapter, topic: q.topic, q: q.question, a: String(q.answer || "").trim() })).filter((q) => q.a && q.a.length <= 90),
      ];
    });
    const gs = A.r === "student" ? (requestExamGroups ?? await stuG(env, A)) : null;
    const mine = async () => (await pool()).filter((q) => !gs || !q.gids || !q.gids.length || q.gids.some((g) => gs.includes(g)));
    const pick = (o) => (q) => (!o.subject || q.subject === o.subject) && (!o.chapter || q.chapter === o.chapter) && (!o.topic || q.topic === o.topic);
    const mix = (a) => { const x = a.slice(); for (let i = x.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [x[i], x[j]] = [x[j], x[i]]; } return x; };

    if (p === "/api/millionaire/meta") {
      const f = { subject: url.searchParams.get("subject") || "", chapter: url.searchParams.get("chapter") || "" };
      const key = !f.subject ? "subject" : !f.chapter ? "chapter" : "topic";
      const count = {};
      for (const q of (await mine()).filter(pick(f))) if (q[key]) count[q[key]] = (count[q[key]] || 0) + 1;
      return J({ items: Object.entries(count).map(([name, n]) => ({ name, n })) });
    }
    if (p === "/api/millionaire/leaderboard") {
      const rows = await seasonTop(env,"mil_win_"+seasonKeys().month,"wins");
      rows.sort((a, b) => b.wins - a.wins || a.secs - b.secs);
      return J({ rows: rows.slice(0, 20).map((r) => ({ name: r.name, subject: r.subject, wins: r.wins, secs: r.secs })) });
    }
    if (req.method !== "POST") return bad("طريقة الطلب غير مسموحة", 405);
    if (!ipRate("mil|" + A.c, 60, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
    const view = (s) => ({ id: s.id, level: s.level, prizes: PRIZES, used: s.used, done: s.done, won: s.won, question: s.done ? null : { t: s.qs[s.level].t, opts: s.qs[s.level].opts, hidden: s.hidden } });

    if (p === "/api/millionaire/start") {
      const all = await mine(), list = mix(all.filter(pick(body))), n = body.options === 5 ? 5 : 4;
      const qs = [], seen = new Set();
      const latin = (t) => /^[\x00-\x7F]+$/.test(t);
      for (const q of list) {
        if (qs.length === 15) break;
        if (seen.has(q.q)) continue;
        seen.add(q.q);
        let wrong = q.wrong;
        if (!wrong) { // مشتتات من إجابات أسئلة قريبة: نفس الموضوع ثم الفصل، بلغة وطول متقاربين
          const near = all.filter((x) => x.subject === q.subject && x.chapter===q.chapter && x.topic===q.topic && x.q!==q.q && latin(x.a) === latin(q.a) && norm(x.a) !== norm(q.a))
            .map((x) => ({ a: x.a, s: (x.topic === q.topic ? 3 : 0) + (x.chapter === q.chapter ? 2 : 0) + 2 * Math.min(x.a.length, q.a.length) / Math.max(x.a.length, q.a.length) }))
            .sort((x, y) => y.s - x.s).slice(0, 14);
          const inline = (q.q.match(/\(([^()]*\/[^()]*)\)/) || ["", ""])[1].split("/");
          wrong = [...inline, ...mix(near).map((x) => x.a)].map((x) => x.trim()).filter((x) => x && norm(x) !== norm(q.a));
        }
        wrong = [...new Map(wrong.map((x) => [norm(x), x])).values()].slice(0, n - 1);
        if (wrong.length < 3) continue;
        const opts = mix([q.a, ...wrong]);
        qs.push({ t: q.q, opts, ans: opts.indexOf(q.a) });
      }
      if (qs.length < 15) return bad("الأسئلة المتاحة هنا " + qs.length + " فقط، واللعبة تحتاج 15. اختر الفصل كاملاً أو المادة.");
      const s = { id: genCode(20), code: A.c, subject: String(body.subject || "منوّع"), qs, level: 0, used: [], hidden: [], done: false, won: 0, at: Date.now() };
      await fset(env, "mil", s.id, s);
      return J(view(s));
    }

    const id = String(body.id || "");
    if (!/^[a-z0-9]{20}$/.test(id)) return bad("جلسة غير صالحة");
    if (QLOCK.has("mil:" + id)) return bad("انتظر لحظة", 429);
    QLOCK.add("mil:" + id);
    try {
      const s = await fget(env, "mil", id);
      if (!s || s.code !== A.c) return bad("الجلسة غير موجودة", 404);
      if (s.done) return bad("انتهت هذه اللعبة", 409);
      const q = s.qs[s.level];
      if (p === "/api/millionaire/lifeline") {
        const type = String(body.type);
        if (!["fifty", "audience", "friend"].includes(type) || s.used.includes(type)) return bad("المساعدة غير متاحة", 409);
        const live = q.opts.map((_, i) => i).filter((i) => !s.hidden.includes(i));
        const extra = {};
        if (type === "fifty") s.hidden = mix(live.filter((i) => i !== q.ans)).slice(0, 2);
        if (type === "friend") extra.friend = "أنا متأكد، الإجابة هي: " + q.opts[q.ans];
        if (type === "audience") { // الصحيحة دائماً هي الأعلى
          const others = live.filter((i) => i !== q.ans), top = 55 + Math.floor(Math.random() * 25);
          extra.votes = q.opts.map(() => 0); extra.votes[q.ans] = top;
          let rest = 100 - top;
          others.forEach((i, k) => { const v = k === others.length - 1 ? rest : Math.floor(rest / (others.length - k)); extra.votes[i] = v; rest -= v; });
        }
        s.used.push(type);
        await fset(env, "mil", id, s);
        return J({ ...view(s), ...extra });
      }
      if (p === "/api/millionaire/quit") { s.done = true; s.won = s.level ? PRIZES[s.level - 1] : 0; await fset(env, "mil", id, s); return J(view(s)); }
      if (p !== "/api/millionaire/answer") return bad("غير موجود", 404);
      const correct = Number(body.choice) === q.ans;
      if (correct) { s.level++; s.hidden = []; if (s.level === 15) { s.done = true; s.won = PRIZES[14]; } }
      else { s.done = true; s.won = s.level >= 10 ? PRIZES[9] : s.level >= 5 ? PRIZES[4] : 0; }
      await fset(env, "mil", id, s);
      await recordRound(env,A,1,+correct,correct?10:0);
    if (s.level === 15) {
        const old = await fget(env, "mil_win_"+seasonKeys().month, A.c), secs = Math.round((Date.now() - s.at) / 1000);
        await fset(env, "mil_win_"+seasonKeys().month, A.c, { name: A.n, subject: s.subject, wins: Number(old?.wins || 0) + 1, secs: old ? Math.min(old.secs, secs) : secs });
      }
      return J({ ...view(s), correct, answer: q.ans });
    } finally { QLOCK.delete("mil:" + id); }
  }
