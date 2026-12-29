if(p.startsWith("/api/tribe/")){

  const action=p.slice("/api/tribe/".length), code=A.c.toLowerCase();
  const week=seasonKeys().week,previous=seasonKeys(Date.now()-604800000).week;
  if(A.r==="admin"||A.r==="owner"){
    if(req.method==="POST"&&action==="delete")return disbandTribe(env,String(body.id||""),week);
    if(req.method==="GET"&&action==="search"){
      const term=url.searchParams.get("q")||"";
      if(term.trim())return J({items:await tribeSearch(env,term)});
      const after=url.searchParams.get("after")||"";
      if(after&&!/^[a-z2-9]{8}$/.test(after))return bad("رمز غير صالح");
      const root="projects/"+(await getToken(env)).project+"/databases/(default)/documents/tribes/";
      const rows=await boundedQuery(env,"tribes",{orderBy:[{field:{fieldPath:"__name__"},direction:"ASCENDING"}],
        ...(after?{startAt:{values:[{referenceValue:root+after}],before:false}}:{})},21);
      return J({items:rows.slice(0,20).map(tribePublic),next:rows.length>20?rows[19].id:""});
    }
  }
  if(A.r!=="student"||action==="delete")return bad("غير مخول",403);
  const conflict=()=>bad("تغيّرت البيانات، حدّث الصفحة وأعد المحاولة",409);
  if(req.method==="GET"&&action==="search"){
    return J({items:await tribeSearch(env,url.searchParams.get("q")||"")});
  }
  if(req.method==="GET"&&action==="ranking")return J({week,items:await tribeRanking(env,week)});
  const member=await versionedDoc(env,"tribeMembers",code);
  const me=member.value, id=me?.tribe;
  const linked=id||me?.pending;
  const linkedTeam=linked?await fget(env,"tribes",linked,action==="home"?undefined:["name"]):null;
  if(linked && !linkedTeam){
    if(!await tribeCommit(env,[tribeSet("tribeMembers",code,{},member.condition),tribeLink(code,"")]))return conflict();
    return action==="home"?J({}):conflict();
  }
  const leader=me?.role==="leader", manager=leader||me?.role==="deputy";
  if(req.method==="GET"){
    if(action==="home"){
      if(!id){
        const pending=linkedTeam;
        return J({pending:pending?tribePublic(pending):null});
      }
      const [tribe,war,attempt]=await Promise.all([
        linkedTeam,
        tribeWeek(env,week,id,true).catch(()=>null),
        fget(env,"tribePlay_"+week,code)
      ]);
      if(!tribe)return bad("بيانات القبيلة غير مكتملة، تواصل مع الإدارة لاستعادة العضوية",409);
      return J({tribe:{...tribePublic(tribe),notice:tribe.notice},role:me.role,avatar:me.avatar,code,
        war,attempt:attempt?{score:attempt.score,total:attempt.total}:null});
    }
    if(!id)return bad("انضم لقبيلة أولاً",403);
    if(action==="previous")return J(await tribeWeek(env,previous,id,false));
    if(action==="members"||action==="requests"){
      if(action==="requests"&&!manager)return bad("للإدارة فقط",403);
      return J(await tribePage(env,id+(action==="members"?":m:":":p:"),(url.searchParams.get("after")||"").slice(0,100)));
    }
    if(action==="questions"){
      const pair=await fget(env,"tribePairs_"+week,id);
      if(!pair)return bad("لا توجد مواجهة",404);
      const cup=await fget(env,"tribeCup_"+week,[id,pair.peer].sort().join("_"));
      if(cup?.state!=="live"||await fget(env,"tribePlay_"+week,code))return bad("المحاولة غير متاحة",409);
      return J({week,questions:cup.qs.map(q=>({t:q.t,opts:q.opts}))});
    }
    return bad("غير موجود",404);
  }
  if(req.method!=="POST")return bad("طريقة غير صالحة",405);
  if(!ipRate("tribes:"+code,45,60000))return bad("انتظر قليلاً",429);
  const avatar=body.avatar??0;
  if(!Number.isInteger(avatar)||avatar<0||avatar>7)return bad("اختر صورة من القائمة");
  if(action==="cancel"){
    if(!me?.pending)return conflict();
    return await member.save({})?J({ok:true}):conflict();
  }
  if(action==="create"||action==="join"){
    if(id||me?.pending)return bad("لديك عضوية أو طلب قيد المراجعة",409);
    const profile=await fget(env,"usr",A.c,["name"]);
    const name=profile?.name||A.n||code;
    if(action==="create"){
      const title=typeof body.title==="string"?body.title.normalize("NFC").trim().replace(/ +/g," "):"";
      if(!validTribeTitle(title))return bad("اسم غير مناسب. اختر ٣ إلى ٣٠ حرفاً دون إساءة أو روابط أو أرقام تواصل");
      const tid=genCode(8);
      const tribe={name:title,avatar,count:1,terms:tribeTerms(title),created:Date.now(),notice:0};
      if(!await tribeCommit(env,[
        tribeSet("tribes",tid,tribe,{exists:false}),
        tribeSet("tribeNames",tribeTerm(title),{tribe:tid},{exists:false}),
        tribeSet("tribeMembers",code,{name,avatar:0,tribe:tid,role:"leader",directory:tid+":m:"+code},member.condition),
        tribeLink(code,tid)
      ]))return bad("الاسم محجوز أو لديك عضوية",409);
      bust("tribePopular");
      await tribePair(env,week,tid).catch(()=>{});
      // Return the committed membership even if the next refresh is offline.
      return J({id:tid,tribe:{id:tid,name:title,avatar,count:1,notice:0},role:"leader",avatar:0,code});
    }
    const tid=String(body.id||"").toLowerCase();
    if(!/^[a-z2-9]{8}$/.test(tid))return bad("معرّف غير صالح");
    const tribe=await fget(env,"tribes",tid);
    if(!tribe)return bad("القبيلة غير موجودة",404);
    if(tribe.count>=500)return bad("اكتمل العدد",409);
    return await member.save({pending:tid,name,avatar,directory:tid+":p:"+code})?J({ok:true}):conflict();
  }
  if(!id)return bad("لأعضاء القبيلة فقط",403);
  if(action==="avatar")return await member.save({...me,avatar})?J({ok:true}):conflict();
  if(action==="settings"){
    if(!leader)return bad("للقائد فقط",403);
    const notice=body.notice;
    if(!Number.isInteger(notice)||notice<0||notice>4)return bad("إعلان غير صالح");
    const team=await versionedDoc(env,"tribes",id);
    if(!team.value||!await team.save({...team.value,avatar,notice}))return conflict();
    return J({ok:true});
  }
  if(["approve","reject","kick","leave","promote","demote"].includes(action)){
    const leaving=action==="leave";
    if(!leaving&&!manager)return bad("غير مخول",403);
    const target=leaving?code:String(body.code||"").toLowerCase();
    if(!target||target.includes("/")||target==="."||target==="..")return bad("عضو غير صالح");
    const other=leaving?member:await versionedDoc(env,"tribeMembers",target);
    const person=other.value, pending=action==="approve"||action==="reject";
    if(!person||(pending?person.pending:person.tribe)!==id)return bad("العضوية غير موجودة",404);
    if(person.role==="leader"||(!leaving&&!leader&&person.role==="deputy"))return bad("لا يمكنك تغيير هذه العضوية",403);
    /** @type {Array<(root:string)=>object>} */
    const writes=leaving?[]:[tribeSet("tribeMembers",code,me,member.condition)];
    if(action==="promote"||action==="demote"){
      if(!leader)return bad("تعيين النواب للقائد فقط",403);
      writes.push(tribeSet("tribeMembers",target,{...person,role:action==="promote"?"deputy":"member"},other.condition));
    }else if(action==="reject"){
      writes.push(tribeSet("tribeMembers",target,{},other.condition));
    }else{
      const approve=action==="approve", tribe=await versionedDoc(env,"tribes",id);
      if(!tribe.value)return conflict();
      const count=tribe.value.count+(approve?1:-1);
      if(count>500||count<1)return bad("تجاوز حدود العضوية",409);
      const updated=approve?{name:person.name,avatar:person.avatar,role:"member",tribe:id,directory:id+":m:"+target}:{};
      writes.push(tribeSet("tribes",id,{...tribe.value,count},tribe.condition),
        tribeSet("tribeMembers",target,updated,other.condition),tribeLink(target,approve?id:""));
    }
    if(!await tribeCommit(env,writes))return conflict();
    return J({ok:true});
  }
  if(["challenge","accept","decline","submit"].includes(action)){
    if(action!=="submit"&&!leader)return bad("للقائد فقط",403);
    const pair=await fget(env,"tribePairs_"+week,id);
    if(!pair||body.week!==week)return bad("حدّث مواجهة الأسبوع",409);
    const key=[id,pair.peer].sort().join("_"),col="tribeCup_"+week;
    const snap=await versionedDoc(env,col,key),cup=snap.value;
    if(action==="challenge"){
      if(cup&&cup.state!=="declined")return conflict();
      const subject=String(body.subject||"شامل وزاري");
      if(!["شامل وزاري","الفيزياء","الكيمياء","الأحياء","الرياضيات","اللغة العربية","اللغة الإنكليزية","التربية الإسلامية"].includes(subject))return bad("مادة غير صالحة");
      const pool=[...defaultRoyaleQuestions(),...await curriculumPool(env,req,subject)]
        .filter(q=>q.type!=="written"&&(subject==="شامل وزاري"||q.subject===subject));
      if(pool.length<2)return bad("لا توجد أسئلة كافية، اختر مادة أخرى");
      const qs=shuffleIds(pool).slice(0,10).map(q=>({t:q.t,opts:q.opts,ans:q.ans}));
      return await snap.save({host:id,subject,state:"pending",qs})?J({ok:true}):conflict();
    }
    if(action!=="submit"){
      if(cup?.state!=="pending"||cup.host!==pair.peer)return bad("يجب أن يرد قائد الخصم",403);
      return await snap.save({...cup,state:action==="accept"?"live":"declined"})?J({ok:true}):conflict();
    }
    if(cup?.state!=="live")return conflict();
    const answers=body.answers;
    if(!Array.isArray(answers)||answers.length!==cup.qs.length||cup.qs.some((q,i)=>
      !Number.isInteger(answers[i])||answers[i]<0||answers[i]>=q.opts.length))return bad("أجب عن جميع الأسئلة");
    const score=cup.qs.filter((q,i)=>q.ans===answers[i]).length,total=cup.qs.length;
    if(!await tribeCommit(env,[
      tribeSet("tribeMembers",code,me,member.condition),
      tribeSet("tribePlay_"+week,code,{tribe:id,score,total},{exists:false}),
      tribeIncrement(week,id,code,"points",score)
    ]))return bad("سجّلت محاولتك أو تغيّرت العضوية",409);
    return J({score,total});
  }
  return bad("غير موجود",404);
}
