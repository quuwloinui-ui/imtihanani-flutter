// @ts-check
  // The signed session is accepted only from the host cookie.
  const tk = cookieValue(req, "__Host-session");
  const A = await readToken(env, tk);
  let requestExamGroups, currentQuizUser, bootUser, bootGroups; // Only populated from a fresh read in this request.
  if (!A) return bad("انتهت الجلسة", 401);
  if (A.r === "guest") {
    const guestAllowed = new Set(["/api/boot", "/api/bank", "/api/bank/check", "/api/ai/ask", "/api/prefs"]);
    if (!guestAllowed.has(p)) return bad("سجّل بحساب Google أو كود الطالب لفتح هذه الميزة", 403);
  } else if (A.r === "owner" || A.r === "admin") { if (!(A.r==="owner" ? env.OWNER_PASS : env.ADMIN_PASS) || A.pv !== (await passVer(env, A.r))) return bad("انتهت الجلسة", 401); } // تغيير كلمة المرور يُنهي الجلسات القديمة
  else {
    if (!ipRate("u|" + A.c, A.r === "student" ? 300 : 600, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
    const confidential = /^\/api\/(?:rooms|prefs|friends?|challenges|exams?|pic|img|subs?|my|grade|stats|rank|finish|obj|upload|replace|quizzes|quiz|challenge|chat|cpic)(?:\/|$)/.test(p);
    let acc;
    try {
      if (p === "/api/boot") {
        // One fresh, request-scoped read. Never put the profile in the account cache.
        // The directory lookup is independent of this signed user's profile.
        // Neither is returned until the normal session checks have passed.
        [bootUser, bootGroups] = await Promise.all([fget(env, "usr", A.c), groups(env)]);
        acc = bootUser;
      } else if (confidential || A.r !== "student" || req.method !== "GET") {
        acc = await fget(env, "usr", A.c, ["role","locked","exp","trialEnd","subEnd","pws","gid","gids","grd","sessionGeneration"]);
      } else { acc = await memo("acc:" + A.c, A.r === "student" ? 5000 : 60000, async () => {
        const fields = ["role", "locked", "exp", "trialEnd", "subEnd", "pws", "sessionGeneration"];
        const needsScope = A.r==="student" && (p==="/api/bank" || p==="/api/bank/qa" || p.startsWith("/api/millionaire/"));
        if (!needsScope) return fget(env,"usr",A.c,fields);
        const user = await fget(env,"usr",A.c,[...fields,"gid","gids"]);
        if (!user) return null;
        // Only this request owns this closure. Cache hits and followers still check current grants.
        requestExamGroups = sg(user);
        const {gid,gids,...account} = user;
        return account;
      }); }
    } catch (x) { return bad("تعذّر التحقق من الحساب، أعد المحاولة",503); }
    if (acc === null || (acc && (isLocked(acc) || acc.role !== A.r || (A.r==="student" && (acc.sessionGeneration||"") !== (A.generation||"")) || (A.r !== "student" && (A.pv || "") !== (acc.pws || ""))))) return bad("الحساب غير متاح", 401);
    if(confidential && A.r==="student" && acc){ currentQuizUser=acc; requestExamGroups=sg(acc); }
    const subAllowed = new Set(["/api/boot", "/api/logout", "/api/prefs", "/api/subscription/status", "/api/subscription/request", "/api/subscription/redeem", "/api/profile/prov", "/api/profile/update", "/api/account/delete", "/api/push/register", "/api/push/unregister"]);
    if (A.r === "student" && acc && !hasActiveAccess(acc) && !subAllowed.has(p)) {
      const subMsg = req.headers.get("x-play-build") === "1" ? "انتهت فترة التجربة المجانية. يرجى مراجعة الإدارة للاستمرار." : "انتهت فترة التجربة (3 ساعات). يرجى تفعيل الاشتراك الشهري للاستمرار.";
      return J({ error: subMsg, code: "SUBSCRIPTION_REQUIRED" }, 403);
    }
  }
  const isStaff = STAFF.includes(A.r);
  const mutating = new Set(["/api/exam", "/api/exam/end", "/api/finish", "/api/grade", "/api/exam/pub", "/api/imgup", "/api/imgdel", "/api/group", "/api/group/del", "/api/news/add", "/api/news/del", "/api/exam/del", "/api/user", "/api/users/bulk", "/api/user/groups", "/api/user/edit", "/api/user/del", "/api/assign/auto", "/api/assignment", "/api/class", "/api/class/del", "/api/subject", "/api/subject/del", "/api/push/register", "/api/push/unregister"]);
  if (mutating.has(p) && req.method !== "POST") return bad("طريقة الطلب غير مسموحة", 405);
  // Validate session and role even when replaying a successful request.
  return withIdempotency(req, async () => {
