// @ts-check
  // submissions
  if (p === "/api/my" && A.r === "student") {
    const [visible, rows] = await Promise.all([
      examsFor(env, A, requestExamGroups), ownSubmissionRows(env, A.c)
    ]);
    return J({...await studentSubmissions(env,A.c,visible,rows,true), now:Date.now()});
  }
  if (p === "/api/sub") {
    const e = url.searchParams.get("exam"); const c = lc(url.searchParams.get("code") || A.c);
    if (!(await mayReadPaper(env, A, e, c))) return bad("غير مسموح", 403);
    const sk = sid(e, c);
    const s = isStaff || url.searchParams.get("fresh")==="1" ? await fget(env,"sub",sk) : await memo("sub:" + sk, 4000, () => fget(env, "sub", sk));
    if (s && (s.exam !== e || s.code !== c)) return bad("غير مسموح",403);
    const ob = s && s.graded ? await fget(env, "obj", sk) : null;
    const v = (s ? pageList(s).length + ":" + pageList(s).reduce((a, x) => a + x.v, 0) + "|" + (s.done ? 1 : 0) + "|" + (s.graded ? s.gradedAt || 1 : 0) : "0") + "|" + (ob ? ob.status + "|" + (ob.n || 0) + "|" + (ob.repAt || 0) : "");
    if (url.searchParams.get("v") === v) return J({ same: true, v, now: Date.now() });
    return J({ v, ...(isStaff ? {revision:paperRevision(s)} : {}), sub: s ? subView(s, isStaff) : { exam: e, code: c, n: 0, pages: [], done: false, graded: false, scores: [], total: null, comment: "" }, obj: objView(ob), now: Date.now() });
  }
  if (p === "/api/sub/remove" && req.method==="POST"){
    if(A.r!=="student"||body.code!=null)return bad("غير مسموح",403);
    const {exam:e,index:i,key,version}=body;
    if(typeof e!=="string"||!/^[A-Za-z0-9_-]{1,40}$/.test(e)||!Number.isInteger(i)||i<0||
       typeof key!=="string"||!/^[a-z0-9_-]{8,40}$/.test(key))return bad("طلب غير صالح");
    const ex=await examGet(env,A,e);
    if(!ex||!isOpen(ex,Date.now())||Date.now()>Number(ex.start)+Number(ex.mins)*60000)return bad("الامتحان مغلق",403);
    const id=sid(e,A.c), snap=await versionedDoc(env,"sub",id), row=snap.value;
    if(!row||row.exam!==e||row.code!==A.c||row.done||row.graded)return bad("لا يمكن تعديل التسليم",403);
    const old=String(row.pages?.[i]||"").split("|");
    if(old[3]!==key||(Number(old[4])||0)!==version)return bad("تغيّرت الصور، حدّث الصفحة",409);
    const pages=row.pages.slice();
    pages.splice(i,1);
    const stamp=Date.now();
    for(let j=i;j<pages.length;j++){
      const parts=pages[j].split("|");
      parts[4]=String(stamp); pages[j]=parts.join("|");
    }
    if(!isOpen(ex,Date.now())||!await snap.save({...row,pages}))return bad("تغيّرت الصفحات، حدّث الصفحة",409);
    bust("sub:"+id); bust("pg:"+id); bust("subs:"+e);
    await discardPage(env,old[0]);
    return J({ok:true,sub:subView({...row,pages},false)});
  }
  if ((p === "/api/finish" || p === "/api/sub/order") && req.method === "POST") {
    if(A.r!=="student"||body.code!=null)return bad("غير مسموح",403);
    const e=String(body.exam||"");
    if(!/^[A-Za-z0-9_-]{1,40}$/.test(e))return bad("طلب غير صالح");
    const ex=await examGet(env,A,e);
    if(!ex)return bad("الامتحان غير متاح",403);
    const id=sid(e,A.c),state=await versionedDoc(env,"sub",id),s=state.value;
    if(s && (s.exam!==e||s.code!==A.c))return bad("غير مسموح",403);
    const ordering=p==="/api/sub/order";
    const ack=(row,already=false)=>J({ok:true,already,sub:subView(row,false)});
    if(s?.done&&!ordering)return ack(s,true);
    const now=Date.now();
    if(!isOpen(ex,now)||s?.done||s?.graded||(ordering&&now>Number(ex.start)+Number(ex.mins)*60000))return bad("تم إغلاق التسليم",403);
    if(!s||!pageList(s).length)return bad("لم تُرفع أي صفحة بعد. أضف صور إجابتك أولاً.");
    const stale=()=>bad("تغيّرت الصور، راجع ترتيبها وأعد المحاولة",409);
    let update;
    if(ordering||body.pages!==undefined){
      const list=body.pages;
      if(!Array.isArray(list)||list.length!==s.pages.length||list.length>MAXP)return stale();
      const used=new Set(),pages=[];
      for(const [dest,item] of list.entries()){
        const src=item?.i;
        if(!Number.isInteger(src)||src<0||src>=list.length||used.has(src)||(!ordering&&src!==dest))return stale();
        used.add(src);
        const parts=String(s.pages[src]).split("|");
        if(!parts[3]||parts[3]!==item.key||(Number(parts[4])||0)!==item.v)return stale();
        if(src!==dest)parts[4]=String(Math.max(now,(Number(parts[4])||0)+1));
        pages.push(parts.join("|"));
      }
      if(ordering)update={...s,pages};
    }
    if(!ordering)update={...s,done:true,doneAt:now,receipt:genCode(12)};
    if(!await state.save(update)){
      const latest=await fget(env,"sub",id);
      if(!ordering&&latest?.done&&latest.code===A.c&&latest.exam===e)return ack(latest,true);
      return stale();
    }
    bust("subs:"+e);bust("sub:"+id);bust("pg:"+id);
    return ack(update);
  }
  if (p === "/api/subs" && isStaff) {
    const e = url.searchParams.get("exam");
    const exs = await examGet(env, A, e); if (!exs) return bad("غير موجود", 404);
    const [stu0, subs] = await Promise.all([studentsForExam(env, A, exs), memo("subs:" + e, 20000, () => fq(env, "sub", [["exam", e]], 20000, false, ["code", "pages", "done", "doneAt", "graded", "total"]), true)]);
    const stu = stu0;
    const m = new Map(subs.map((s) => [s.code, s]));
    let ob = []; try { ob = await memo("objs:" + e, 20000, () => fq(env, "obj", [["exam", e]], 20000, false, ["code", "status"]), true); } catch (x) { /* اختياري */ }
    const op = new Set(ob.filter((o) => o.status === "open").map((o) => o.code));
    const rows = stu.map((u) => { const s = m.get(u.id); return { code: u.id, name: u.name, grd: u.grd || "", tg: !!u.tgid, n: s ? pageList(s).length : 0, done: !!(s && s.done), graded: !!(s && s.graded), total: s && s.graded ? s.total : null, obj: op.has(u.id) }; });
    let h = 7; for (const r of rows) { const z = r.code + r.n + (r.done ? 1 : 0) + (r.graded ? 1 : 0) + (r.obj ? 1 : 0) + "|" + r.total; for (let i = 0; i < z.length; i++) h = (h * 31 + z.charCodeAt(i)) | 0; }
    const v = rows.length + ":" + h; if (url.searchParams.get("v") === v) return J({ same: true, v });
    return J({ rows, v });
  }
  if (p === "/api/grade" && A.r === "grader") {
    const e = String(body.exam); const c = lc(body.code);
    const ex = await examGet(env, A, e);
    if (!ex) return bad("الامتحان غير موجود", 404);
    if (!(await canGradeSubmission(env, A, e, c))) return bad("لا تملك صلاحية إجراء التصحيح لهذه الورقة", 403);
    if (!Array.isArray(body.scores) || body.scores.length!==ex.qs.length ||
        !body.scores.every((x,i)=>Number.isFinite(x) && x>=0 && x<=ex.qs[i].max))
      return bad("راجع درجات الأسئلة");
    const scores = ex.qs.map((q, i) => r1(Math.max(0, Math.min(q.max, Number((body.scores || [])[i]) || 0))));
    const total = r1(scores.reduce((a, b) => a + b, 0));
    const rawAnnotations = body.ann ?? [];
    if (!Array.isArray(rawAnnotations) || rawAnnotations.length > MAXP)
      return bad("عدد صفحات التأشيرات غير صالح");
    const ann = [];
    for (const item of rawAnnotations) {
      let page;
      try { page = typeof item === "string" ? JSON.parse(item) : item; }
      catch { return bad("تأشيرات الصفحة غير صالحة"); }
      if (!Array.isArray(page)) return bad("تأشيرات الصفحة غير صالحة");
      ann.push(JSON.stringify(page));
    }
    if (ann.reduce((a, x) => a + x.length, 0) > 700000) return bad("التأشيرات كبيرة جداً، قلل الرسم");
    const u = await fget(env, "usr", c);
    const snapshot = await versionedDoc(env,"sub",sid(e,c));
    const prevSub = snapshot.value;
    if (!prevSub || prevSub.exam!==e || prevSub.code!==c || !prevSub.pages?.length) return bad("لا توجد ورقة",404);
    if (ann.length > pageList(prevSub).length) return bad("تأشيرات أكثر من صفحات الورقة");
    if (body.revision !== undefined && body.revision !== paperRevision(prevSub))
      return bad("تغيّرت الورقة منذ فتحها، حدّثها قبل التصحيح",409);
    if (!prevSub.done && !examFinished(ex,Date.now())) return bad("الورقة ما زالت مفتوحة",409);
    const wasGraded = !!(prevSub && prevSub.graded);
    const comment = String(body.comment || "").slice(0, 1000);
    if (new TextEncoder().encode(JSON.stringify(ann)).length>800000) return bad("التأشيرات كبيرة جداً",413);
    const next = {...prevSub,name:u?.name || "", scores,total,comment,ann,graded:true,gradedBy:A.c,gradedAt:Date.now(),gradeVersion:crypto.randomUUID()};
    if (!await snapshot.save(next))
      return bad("تغيّرت الورقة، حدّثها قبل التصحيح",409);
    bust("subs:" + e); bust("rank:" + e); bust("sub:" + sid(e, c));
    if (typeof ex.avg === "number") { try { await fupd(env, "exm", e, { avg: null }); AVGP.delete(e); bust("exams"); } catch (x) { /* اختياري */ } } // المتوسط المحفوظ يصبح قديماً بعد كل تصحيح جديد فيُعاد حسابه
    await audit(env, A, "submission.grade", { exam: e, code: c, total });
    const sent = await notifyGrade(env, u, ex, total, scores, comment);
    if (!wasGraded) {
      await sendPushToStudent(env, c, "🎉 صدرت درجتك في " + ex.title, "افتح التطبيق لمشاهدة ورقتك مصحّحة", { type: "grade", examId: e }, u);
    }
    return J({ ok: true, revision:paperRevision(next), total, sent, tg: !!(u && u.tgid) });
  }
  if (p === "/api/img") {
    const e = url.searchParams.get("e"); const c = lc(url.searchParams.get("c")); const i = parseInt(url.searchParams.get("i"), 10);
    if (!(await mayReadPaper(env, A, e, c))) return new Response("forbidden", { status: 403 });
    const sk = sid(e, c);
    let s = await memo("pg:" + sk, 5000, () => fget(env, "sub", sk, ["exam","code","pages"]));
    let pg = s && s.pages && s.pages[i];
    if (!pg || (url.searchParams.has("v") && Number(url.searchParams.get("v"))!==(Number(String(pg).split("|")[4])||0))) { bust("pg:" + sk); s = await fget(env, "sub", sk, ["exam","code","pages"]); pg = s && s.pages && s.pages[i]; }
    if (s && (s.exam !== e || s.code !== c)) return bad("غير مسموح",403);
    if (!pg) return new Response("not found", { status: 404 });
    const fid = String(pg).split("|")[0];
    if (fid.startsWith("p/")) { // صفحة مرفوعة من التطبيق (R2)
      if (!env.R2) return new Response("storage not bound", { status: 500 });
      const o = await env.R2.get(fid);
      if (!o) return new Response("not found", { status: 404 });
      return new Response(o.body, { headers: { "content-type": "image/jpeg", "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer" } });
    }
    if (fid.startsWith("f/")) { // صفحة مرفوعة من التطبيق (Firestore)
      const d = await fget(env, "pgi", fid.slice(2));
      if (!d || !d.d) return new Response("not found", { status: 404 });
      return new Response(b64bytes(d.d), { headers: { "content-type": "image/jpeg", "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer" } });
    }
    return new Response("not found", { status: 404 }); // تم إيقاف بوت التليكرام
  }

