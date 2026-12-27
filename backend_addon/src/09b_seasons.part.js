// Baghdad has a fixed UTC+3 offset. Month collections are immutable after rollover.
function seasonKeys(now=Date.now()){
  const d=new Date(now+10800000), day=d.toISOString().slice(0,10);
  d.setUTCDate(d.getUTCDate()-(d.getUTCDay()+1)%7);
  return {month:day.slice(0,7),day,week:d.toISOString().slice(0,10)};
}
function seasonCol(m){return "season_"+m;}
function seasonWrite(A,values,month=seasonKeys().month){
  const code=A.c.toLowerCase();
  return root=>({update:{name:root+seasonCol(month)+"/"+eid(code),fields:encF({code,name:A.n||code})},
    updateMask:{fieldPaths:["code","name"]},
    updateTransforms:Object.entries(values).map(([fieldPath,value])=>({fieldPath,increment:{integerValue:String(value)}}))});
}
async function recordRound(env,A,answers,correct,score){
  if(A.r!=="student"||!answers)return;
  try{await fcommit(env,[seasonWrite(A,{answers,correct,score})]);}
  catch(e){console.warn("season update failed");}
}
async function seasonTop(env,col,key,min=0){
  const field={fieldPath:key};
  const r=await F(env,"POST",":runQuery",{structuredQuery:{from:[{collectionId:col}],
    where:{fieldFilter:{field,op:"GREATER_THAN",value:{integerValue:String(min)}}},
    orderBy:[{field,direction:"DESCENDING"}],limit:20}});
  if(!r.ok)throw Error("season query "+r.status);
  return (await r.json()).filter(x=>x.document).map(x=>toDoc(x.document));
}
async function seasonBoard(env,A,url){
  const now=seasonKeys(), code=A.c.toLowerCase(), month=url.searchParams.get("month")||now.month;
  const key=url.searchParams.get("metric")||"score";
  if(!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)||month>now.month||!["score","answers","correct","seconds"].includes(key))return bad("موسم أو فئة غير صالحة");
  const col=seasonCol(month);
  const [rows,mine]=await Promise.all([memo("podium:"+col+key,15000,()=>seasonTop(env,col,key)),fget(env,col,code)]);
  const myScore=Number(mine?.[key]||0);
  let myRank=myScore>0?1+rows.filter(x=>x[key]>myScore).length:0;
  if(myRank>20){
    const r=await F(env,"POST",":runAggregationQuery",{structuredAggregationQuery:{
      structuredQuery:{from:[{collectionId:col}],where:{fieldFilter:{field:{fieldPath:key},op:"GREATER_THAN",value:{integerValue:String(myScore)}}}},
      aggregations:[{alias:"ahead",count:{}}]}});
    if(!r.ok)throw Error("rank "+r.status);
    myRank=1+Number((await r.json())[0].result.aggregateFields.ahead.integerValue);
  }
  const top20=rows.map(x=>({name:x.name,score:x[key],rank:1+rows.filter(y=>y[key]>x[key]).length}));
  return J({month,top20,myRank,myScore,cup:month<now.month&&myRank<=3?myRank:0});
}
// Pair simultaneous arrivals without contending on a single Firestore document.
// An unmatched request falls back to a durable cross-isolate queue.
const hourSlots=new Map();
async function pairHours(env,month,code){
  const col="pairs_"+month;
  if(await fget(env,col,code))return;
  const pair=other=>[code,other].map(id=>root=>({...wSet(col,id,{peer:id===code?other:code})(root),currentDocument:{exists:false}}));
  const pending=hourSlots.get(month);
  if(pending&&pending.code!==code){
    hourSlots.delete(month);
    pending.done=tribeCommit(env,pair(pending.code));
    if(await pending.done)return;
  }else if(!pending){
    const slot={code,done:null};
    hourSlots.set(month,slot);
    await new Promise(resolve=>setTimeout(resolve,40));
    if(hourSlots.get(month)===slot)hourSlots.delete(month);
    if(slot.done&&await slot.done)return;
  }else return;

  for(let attempt=0;attempt<4;attempt++){
    const queue=await versionedDoc(env,"waiting",month);
    const other=queue.value?.student;
    if(other===code||await fget(env,col,code))return;
    if(!other){
      if(await queue.save({student:code}))return;
    }else if(await fget(env,col,other)){
      if(await queue.save({student:code}))return;
    }else if(await tribeCommit(env,[root=>({...wSet("waiting",month,{student:""})(root),currentDocument:queue.condition}),...pair(other)]))return;
    await new Promise(resolve=>setTimeout(resolve,10+Math.random()*40));
  }
}
async function studyPulse(env,A,active){
  const code=A.c.toLowerCase(), now=Date.now(), k=seasonKeys(now);
  const prev=await versionedDoc(env,"presence",code), old=prev.value||{activeAt:0,day:"",week:"",month:"",today:0,weekly:0};
  const delta=now-Number(old.activeAt||0);
  const seconds=delta>0&&delta<=90000?Math.floor(delta/1000):0;
  const todaySeconds=Math.min(seconds,Math.floor((now+10800000)%86400000/1000));
  const tribe=prev.value?.tribe||"", tribeSince=prev.value?.tribeSince||0;
  const credit=tribe?Math.max(0,Math.min(old.week===k.week?seconds:todaySeconds,Math.floor((now-tribeSince)/1000))):0;
  const data={...k,tribe,tribeSince,name:A.n||code,activeAt:active?now:0,
    today:(old.day===k.day?old.today:0)+todaySeconds,
    weekly:(old.week===k.week?old.weekly:0)+(old.week===k.week?seconds:todaySeconds)};
  await fcommit(env,[root=>({...wSet("presence",code,data)(root),currentDocument:prev.condition}),
    ...(credit?[tribeIncrement(k.week,tribe,code,"seconds",credit)]:[]),
    ...(seconds?[seasonWrite(A,{seconds:old.month===k.month?seconds:todaySeconds},k.month)]:[])]);
  if(credit)await tribeActivity(env,k.week,tribe).catch(e=>console.warn("tribe summary"));
  if(active&&(!old.activeAt||old.month!==k.month||delta>90000))await pairHours(env,k.month,code).catch(()=>{});
  return J({ok:true});
}
