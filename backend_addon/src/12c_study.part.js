if(p.startsWith("/api/study/")){
  if(A.r!=="student")return bad("للطلاب فقط",403);
  const code=A.c.toLowerCase(), k=seasonKeys(), col=seasonCol(k.month);
  if(p==="/api/study/pulse"&&req.method==="POST")return studyPulse(env,A,body.active===true);
  if(p==="/api/study/friend"&&req.method==="POST"){
    const peer=String(body.code||"").toLowerCase();
    if(peer){
      if(peer===code||!(await fget(env,"frnd",code))?.list?.some(x=>sameCode(x.code,peer))||
        !(await fget(env,"frnd",peer))?.list?.some(x=>sameCode(x.code,code)))return bad("اختر صديقاً مؤكداً",403);
    }
    await fset(env,"versus",code,{peer});
    return J({ok:true});
  }
  if(p==="/api/study/status"){
    const [me,mine,choice,pair,active]=await Promise.all([fget(env,"presence",code),fget(env,col,code),fget(env,"versus",code),fget(env,"pairs_"+k.month,code),
      memo("activeStudy",10000,()=>seasonTop(env,"presence","activeAt",Date.now()-90000))]);
    let peer=choice?.peer;
    if(peer&&!(await fget(env,"frnd",code))?.list?.some(x=>sameCode(x.code,peer)))peer="";
    const rival=peer||pair?.peer;
    const opponent=rival?await fget(env,col,rival):null;
    return J({today:me?.day===k.day?me.today:0,weekly:me?.week===k.week?me.weekly:0,monthly:mine?.seconds||0,
      active:active.filter(x=>x.activeAt>Date.now()-90000).map(x=>({name:x.name})),
      friend:!!peer,rival:rival?{name:opponent?.name||"منافسك",seconds:opponent?.seconds||0}:null});
  }
}
