// One membership per student. Only membership changes touch the capacity counter.
function tribeSet(col,id,data,condition){
  return root=>({...wSet(col,id,data)(root),currentDocument:condition});
}
function tribeLink(code,tribe){
  return root=>({...wSet("presence",code,{tribe,tribeSince:Date.now()})(root),
    updateMask:{fieldPaths:["tribe","tribeSince"]}});
}
async function tribeCommit(env,writes){
  try{await fcommit(env,writes);return true;}
  catch(e){
    if(/db commit (409|412)|FAILED_PRECONDITION|ALREADY_EXISTS/.test(String(e)))return false;
    throw e;
  }
}
function tribePublic(t){
  return {id:t.id,name:t.name,avatar:t.avatar,count:t.count};
}
function tribeTerm(t){
  return normArSimple(t).replace(/ـ/g,"").replace(/\s+/g," ").trim();
}
function tribeTerms(name){
  const terms=new Set();
  for(const word of [name,...name.split(" ")]){
    const s=tribeTerm(word);
    for(let i=1;i<=s.length;i++)terms.add(s.slice(0,i));
  }
  return [...terms];
}
async function boundedQuery(env,col,options,limit=20){
  const r=await F(env,"POST",":runQuery",{structuredQuery:{from:[{collectionId:col}],...options,limit}});
  if(!r.ok)throw Error("bounded query "+r.status);
  return (await r.json()).filter(x=>x.document).map(x=>toDoc(x.document));
}
async function tribeSearch(env,raw){
  const term=tribeTerm(raw).toLowerCase().slice(0,60);
  if(!term)return memo("tribePopular",60000,async()=>(await seasonTop(env,"tribes","count")).map(tribePublic),true);
  if(/^[a-z2-9]{8}$/.test(term)){
    const t=await fget(env,"tribes",term);
    if(t)return [tribePublic(t)];
  }
  const rows=await boundedQuery(env,"tribes",{where:{fieldFilter:{
    field:{fieldPath:"terms"},op:"ARRAY_CONTAINS",value:enc(term)}}});
  return rows.map(tribePublic);
}
async function tribePage(env,prefix,after){
  // A single-field range provides pagination without scanning the roster.
  const field={fieldPath:"directory"};
  const rows=await boundedQuery(env,"tribeMembers",{
    orderBy:[{field,direction:"ASCENDING"}],
    startAt:{values:[enc(prefix+after)],before:!after},
    endAt:{values:[enc(prefix+"\uf8ff")],before:false}
  },26);
  return {rows:rows.slice(0,25).map(m=>({code:m.id,name:m.name,avatar:m.avatar,role:m.role})),
    next:rows.length>25?rows[24].id:""};
}
function tribeIncrement(week,tribe,code,key,delta){
  let shard=0;
  for(const ch of code)shard=(shard*31+ch.charCodeAt(0))%32;
  return root=>({...wSet("tribeParts_"+week,tribe+"_"+shard,{tribe})(root),
    updateMask:{fieldPaths:["tribe"]},updateTransforms:[{fieldPath:key,increment:{integerValue:String(delta)}}]});
}
// At most 32 rows per active tribe per refresh. Never scan users or all clans.
async function tribeTotals(env,week,id){
  return memo("tribeTotals:"+week+":"+id,60000,async()=>{
    const [rows,summary]=await Promise.all([
      fq(env,"tribeParts_"+week,[["tribe",id]],32),
      versionedDoc(env,"tribeBoard_"+week,id)]);
    const total={id,seconds:0,points:0};
    for(const row of rows){
      total.seconds+=Number(row.seconds||0);
      total.points+=Number(row.points||0);
    }
    if(!summary.value||summary.value.seconds!==total.seconds||summary.value.points!==total.points){
      await summary.save(total);
    }
    return total;
  },true);
}
// Coalesce study heartbeats. A delayed recheck catches the last study interval
// even when nobody opens that tribe's page after the session stops.
async function tribeActivity(env,week,id){
  return memo("tribeActivity:"+week+":"+id,60000,async()=>{
    await Promise.all([
      tribeTotals(env,week,id),
      tribePair(env,week,id),
      fset(env,"tribeWake_"+week,id,{due:Date.now()+125000})
    ]);
    return true;
  },true);
}
async function tribeRecheck(env,week){
  const col="tribeWake_"+week,field={fieldPath:"due"},now=Date.now();
  const waiting=await boundedQuery(env,col,{
    where:{fieldFilter:{field,op:"LESS_THAN_OR_EQUAL",value:enc(now)}},
    orderBy:[{field,direction:"ASCENDING"}]
  },6);
  for(const item of waiting){
    const check=await versionedDoc(env,col,item.id);
    if(!check.value?.due||check.value.due>now)continue;
    await tribeTotals(env,week,item.id);
    await check.save({});
  }
}
async function tribeRanking(env,week){
  return memo("tribeRank:"+week,60000,async()=>{
    await tribeRecheck(env,week);
    const best=await seasonTop(env,"tribeBoard_"+week,"seconds",-1);
    const info=await fbatchGet(env,"tribes",best.map(t=>t.id),["name","count","avatar"]);
    return best.flatMap(t=>{
      const row=info.find(x=>x.id===t.id);
      return row?[{...tribePublic(row),seconds:t.seconds}]:[];
    });
  },true);
}
async function tribePair(env,week,id){
  const col="tribePairs_"+week;
  for(let retry=0;retry<3;retry++){
    const existing=await fget(env,col,id);
    if(existing)return existing.peer;
    const queue=await versionedDoc(env,"tribeQueue",week);
    const peer=queue.value?.waiting;
    if(peer===id)return "";
    if(!peer){
      if(await queue.save({waiting:id}))return "";
    }else if(await tribeCommit(env,[
      tribeSet("tribeQueue",week,{waiting:""},queue.condition),
      tribeSet(col,id,{peer},{exists:false}),
      tribeSet(col,peer,{peer:id},{exists:false})
    ]))return peer;
  }
  return "";
}
async function tribeWeek(env,week,id,current){
  const [peer,mine]=await Promise.all([
    current?tribePair(env,week,id):fget(env,"tribePairs_"+week,id).then(row=>row?.peer),
    tribeTotals(env,week,id)
  ]);
  if(!peer)return {week,mine,rival:null};
  const key=[id,peer].sort().join("_");
  const [rival,other,duel]=await Promise.all([fget(env,"tribes",peer),tribeTotals(env,week,peer),fget(env,"tribeCup_"+week,key,["state","host","subject"])]);
  if(!rival)return {week,mine,rival:null};
  return {week,mine,rival:{...tribePublic(rival),...other},
    cup:duel?{state:duel.state,host:duel.host,subject:duel.subject}:null};
}

function availableRooms(env,now){
  return boundedQuery(env,"srm",{where:{fieldFilter:{field:{fieldPath:"availableUntil"},op:"GREATER_THAN",value:enc(now)}}},32);
}
function invalidateStudy(room){
  MEM.delete("sr:"+room.id);
  for(const c of room.memberCodes||[])for(const n of [20,30])MEM.delete("srPage:"+c+":"+n+":");
}

// Switch on the indexed filter only after the owner backfills all legacy rooms.
// Page by document name, so modifying membership never shifts the next page.
async function removeRoomIdentity(env,code) {
  let cursor = "";
  const indexed = env.ROOM_PARTICIPANTS_READY === "1";
  do {
    const response = await F(env,"POST",":runQuery",{structuredQuery:{
      from:[{collectionId:"srm"}],limit:200,
      orderBy:[{field:{fieldPath:"__name__"},direction:"ASCENDING"}],
      ...(indexed ? {where:{fieldFilter:{field:{fieldPath:"participantCodes"},op:"ARRAY_CONTAINS",value:enc(lc(code))}}} : {}),
      ...(cursor ? {startAt:{values:[{referenceValue:cursor}],before:false}} : {})
    }});
    if (!response.ok) throw Error("room cleanup failed");
    const docs = (await response.json()).filter(x=>x.document).map(x=>x.document);
    const writes = [];
    const changed = [];
    for (const doc of docs) {
      const room=toDoc(doc);
      if (!roomIndex(room).participantCodes.includes(lc(code))) continue;
      const anon="deleted_"+crypto.randomUUID();
      const patch={};
      if (sameCode(room.hostCode,code)) {
        patch.hostCode=anon;
        patch.hostName="حساب محذوف";
        if (room.status==="waiting") patch.status="finished";
      }
      if (sameCode(room.winnerCode,code)) {
        patch.winnerCode=anon;
        patch.winnerName="حساب محذوف";
      }
      if (Array.isArray(room.pending)) patch.pending=room.pending.filter(m=>m&&!sameCode(m.code,code));
      if (Array.isArray(room.members)) patch.members=room.members.map(m=>sameCode(m.code,code)
        ? {code:anon,name:"حساب محذوف",status:"left",durationSec:Number(m.durationSec)||0} : m);
      Object.assign(patch,roomIndex({...room,...patch}));
      writes.push(()=>({update:{name:doc.name,fields:encF(patch)},updateMask:{fieldPaths:Object.keys(patch)},currentDocument:{updateTime:doc.updateTime}}));
      changed.push(room);
    }
    if(writes.length) {
      await fcommit(env,writes);
      for (const room of changed) invalidateStudy(room);
      bust("srPage:");
    }
    cursor = docs.length===200 ? docs[docs.length-1].name : "";
  } while(cursor);
}

function validTribeTitle(name){
  if(!/^[a-zA-Z0-9\u0621-\u063a\u0641-\u064a\u0660-\u0669گچپژ ]{3,30}$/u.test(name))return false;
  const text=tribeTerm(name), compact=text.replace(/[0-9٠-٩ ]/g,"").replace(/(.)\1+/gu,"$1");
  if(!/[a-z\u0621-\u064aگچپژ]/u.test(text)||text.replace(/[^0-9٠-٩]/g,"").length>4)return false;
  const blocked=["كسامك","كسختك","كسمك","كسمكم","شرموطه","قحبه","منيوك","زباله","عاهره","ابنالكلب","ابنالقحبه","نيجك","نيكك","داعش","رسالهخاصه","واتساب","تليجرام","تيليجرام","ادارهالمنصه","مديرالمنصه","fuck","shit","bitch","porn","sex","admin","كحبه","كحاب","گحبه","منيوج","قواد","ديوث","مصزبي","كسام","امالگحبه","ابنالگحبه","ابنالكحبه","زبي","زبك","انعل","عاهره","عرصه","ابنالزنا","نياكه","نيچ","الاداره","مديرامتحاناتي","دعمالمنصه","telegram","whatsapp"];
  return !blocked.some(w=>compact.includes(w.replace(/(.)\1+/gu,"$1")))&&!/(^| )(ال)?(كس|زب|طيز|خرا|كلب|حمار|سكس|عير|نيك|ادمن|الاداره)( |$)/.test(text);
}
const tribeDelete=(col,id,condition)=>root=>({delete:root+col+"/"+eid(id),currentDocument:condition});

// Clear old roster links in bounded commits. A concurrent move invalidates
// the whole batch, so a newer membership can never be overwritten.
async function clearTribeRoster(env,id){
  const field={fieldPath:"directory"};
  for(let n=0;n<20;n++){
    const res=await F(env,"POST",":runQuery",{structuredQuery:{from:[{collectionId:"tribeMembers"}],
      orderBy:[{field,direction:"ASCENDING"}],startAt:{values:[enc(id+":")],before:true},
      endAt:{values:[enc(id+":\uf8ff")],before:false},limit:180}});
    if(!res.ok)throw Error("roster cleanup");
    const writes=[];
    for(const row of await res.json()){
      if(!row.document)continue;
      const m=toDoc(row.document);
      writes.push(tribeSet("tribeMembers",m.id,{}, {updateTime:row.document.updateTime}));
      if(m.tribe===id)writes.push(tribeLink(m.id,""));
    }
    if(!writes.length)return;
    await tribeCommit(env,writes);
  }
}
async function disbandTribe(env,id,week){
  if(!/^[a-z2-9]{8}$/.test(id))return bad("رمز غير صالح");
  const [t,q,pair]=await Promise.all([versionedDoc(env,"tribes",id),versionedDoc(env,"tribeQueue",week),versionedDoc(env,"tribePairs_"+week,id)]);
  if(!t.value)return bad("القبيلة غير موجودة",404);
  const name=tribeTerm(t.value.name);
  /** @type {Array<(root:string)=>object>} */
  const writes=[tribeDelete("tribes",id,t.condition),tribeDelete("tribeBoard_"+week,id,undefined)];
  // Same resource name as the unique reservation in create, guarded by the tribe revision.
  writes.push(tribeDelete("tribeNames",name,undefined));
  if(q.value?.waiting===id)writes.push(tribeSet("tribeQueue",week,{waiting:""},q.condition));
  if(pair.value?.peer){
    writes.push(tribeDelete("tribePairs_"+week,id,pair.condition));
    const other=await versionedDoc(env,"tribePairs_"+week,pair.value.peer);
    if(other.value?.peer===id)writes.push(tribeDelete("tribePairs_"+week,pair.value.peer,other.condition));
  }
  if(!await tribeCommit(env,writes))return bad("تغيرت القبيلة، أعد المحاولة",409);
  bust("tribePopular");bust("tribeRank:");
  await clearTribeRoster(env,id).catch(()=>console.warn("roster cleanup deferred"));
  return J({ok:true});
}
