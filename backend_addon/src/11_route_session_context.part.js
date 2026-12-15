// @ts-check
  // token may come from header or query (images)
  const tk = cookieValue(req, "__Host-session");
  const A = await readToken(env, tk);
  if (!A) return bad("انتهت الجلسة", 401);
  if (A.r === "guest") {
    const guestAllowed = new Set(["/api/boot", "/api/bank", "/api/bank/check", "/api/ai/ask", "/api/prefs"]);
    if (!guestAllowed.has(p)) return bad("سجّل بحساب Google أو كود الطالب لفتح هذه الميزة", 403);
  } else if (A.r === "owner" || A.r === "admin") { if (A.pv !== (await passVer(env, A.r))) return bad("انتهت الجلسة", 401); } // تغيير كلمة المرور يُنهي الجلسات القديمة
  else {
    if (!ipRate("u|" + A.c, A.r === "student" ? 300 : 600, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
    let acc; try { acc = await memo("acc:" + A.c, A.r === "student" ? 5000 : 60000, () => fget(env, "usr", A.c, ["role", "locked", "exp", "trialEnd", "subEnd", "pws"])); } catch (x) { acc = undefined; } // عند عطل قاعدة البيانات لا نمنع أحداً أثناء الامتحان
    if (acc === null || (acc && (isLocked(acc) || acc.role !== A.r || (A.r !== "student" && (A.pv || "") !== (acc.pws || ""))))) return bad("الحساب غير متاح", 401);
    const subAllowed = new Set(["/api/boot", "/api/logout", "/api/prefs", "/api/subscription/status", "/api/subscription/request", "/api/subscription/redeem", "/api/profile/prov", "/api/profile/update", "/api/account/delete", "/api/push/register", "/api/push/unregister"]);
    if (A.r === "student" && acc && !hasActiveAccess(acc) && !subAllowed.has(p)) {
      const subMsg = req.headers.get("x-play-build") === "1" ? "انتهت فترة التجربة المجانية. يرجى مراجعة الإدارة للاستمرار." : "انتهت فترة التجربة (3 ساعات). يرجى تفعيل الاشتراك الشهري للاستمرار.";
      return J({ error: subMsg, code: "SUBSCRIPTION_REQUIRED" }, 403);
    }
  }
  const isStaff = STAFF.includes(A.r);
  const mutating = new Set(["/api/exam", "/api/exam/end", "/api/finish", "/api/grade", "/api/exam/pub", "/api/imgup", "/api/imgdel", "/api/group", "/api/group/del", "/api/news/add", "/api/news/del", "/api/exam/del", "/api/user", "/api/users/bulk", "/api/user/groups", "/api/user/edit", "/api/user/del", "/api/assign/auto", "/api/assignment", "/api/class", "/api/class/del", "/api/subject", "/api/subject/del", "/api/push/register", "/api/push/unregister"]);
  if (mutating.has(p) && req.method !== "POST") return bad("طريقة الطلب غير مسموحة", 405);
