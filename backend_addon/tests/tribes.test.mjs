import test from "node:test";
import assert from "node:assert/strict";
import {makeApp,loadWorker,call} from "./harness.mjs";

async function game(){
  const w=await loadWorker(),{db,env}=makeApp();
  for(const code of ["chief","vice","one","two","rival","outside"])
    db.seed("usr",code,{role:"student",name:code,exp:Date.now()+1e10,subEnd:Date.now()+1e10});
  const run=(code,path,body)=>call(w,env,"student",body?"POST":"GET","/api/"+(path==="study/pulse"?path:"tribe/"+path),body,{code});
  const ok=async(...args)=>{const res=await run(...args);assert.equal(res.status,200,args[1]+" "+JSON.stringify(res.json));return res.json;};
  const {id}=await ok("chief","create",{title:"صقور بغداد",avatar:3});
  const add=async code=>{await ok(code,"join",{id,avatar:5});await ok("chief","approve",{code});};
  return {run,ok,db,id,add};
}
test("Tribes: search by word or code, pending isolation, cancellation and approved notices only",async()=>{
  const {run,ok,id}=await game();
  for(const q of [id,"بغد","صقور",""])assert.equal((await ok("one","search?q="+encodeURIComponent(q))).items[0].id,id);
  await ok("one","join",{id});
  assert.equal((await run("one","members")).status,403);
  assert.equal((await ok("chief","requests")).rows[0].avatar,0);
  await ok("one","cancel",{});
  assert.equal((await ok("chief","requests")).rows.length,0);
  assert.equal((await run("one","create",{title:"رسالة خاصة"})).status,400);
  assert.equal((await run("chief","settings",{notice:"نص حر"})).status,400);
  assert.equal((await run("one","join",{id,message:"نص"})).status,403);
  await ok("chief","settings",{notice:2,avatar:6});
  assert.equal((await ok("chief","home")).tribe.notice,2);
});
test("Tribes: delegated approval, revocation, cross-tribe isolation and avatars",async()=>{
  const {run,ok,id,add}=await game();await add("vice");
  await ok("rival","create",{title:"نسور كركوك"});
  await ok("one","join",{id});
  assert.equal((await run("vice","approve",{code:"one"})).status,403);
  await ok("chief","promote",{code:"vice"});
  await ok("vice","approve",{code:"one"});
  assert.equal((await run("vice","kick",{code:"chief"})).status,403);
  assert.equal((await run("rival","kick",{code:"one"})).status,404);
  await ok("one","avatar",{avatar:7});
  assert.equal((await ok("chief","members")).rows.find(x=>x.code==="one").avatar,7);
  await ok("chief","demote",{code:"vice"});
  assert.equal((await run("vice","kick",{code:"one"})).status,403);
  await ok("chief","kick",{code:"one"});
  assert.equal((await run("one","members")).status,403);
});
test("Tribes: concurrent approvals cannot claim the same 500th seat",async()=>{
  const {run,ok,id,db}=await game();
  db.store.get("tribes/"+id).count=499;
  for(const user of ["one","two"])await ok(user,"join",{id});
  const approvals=await Promise.all(["one","two"].map(code=>run("chief","approve",{code})));
  assert.deepEqual(approvals.map(x=>x.status).sort(),[200,409]);
  assert.equal(db.store.get("tribes/"+id).count,500);
  assert.equal((await run("vice","join",{id})).status,409);
});
test("Tribes: weekly opponents, mutual tournament, hidden solutions and one attempt",async()=>{
  const {run,ok,db,id,add}=await game();await add("one");
  const rival=await ok("rival","create",{title:"نسور العراق"});
  const {war}=await ok("chief","home"),week=war.week;
  assert.equal(war.rival.id,rival.id);
  assert.equal((await run("one","challenge",{week})).status,403);
  await ok("chief","challenge",{week});
  assert.equal((await run("chief","accept",{week})).status,403);
  assert.equal((await run("one","questions")).status,409);
  await ok("rival","accept",{week});
  assert.equal((await run("outside","questions")).status,403);
  const sheet=await ok("one","questions");
  assert.ok(sheet.questions.length>=2);
  for(const q of sheet.questions)assert.deepEqual(Object.keys(q).sort(),["opts","t"]);
  const answers=db.store.get("tribeCup_"+week+"/"+[id,rival.id].sort().join("_")).qs.map(q=>q.ans);
  assert.equal((await ok("one","submit",{answers,week})).score,answers.length);
  assert.equal((await run("one","submit",{answers,week})).status,409);
});
test("Tribes: server time, sharded increments, kick and weekly rollover",async t=>{
  let time=Date.UTC(2026,0,2,20,57,0);t.mock.method(Date,"now",()=>time);
  const {ok,db,id,add}=await game();await add("one");
  const pulse=()=>ok("one","study/pulse",{active:true,seconds:50000});
  await pulse();time+=45000;await pulse();
  const parts=()=>[...db.store.entries()].filter(([k])=>k.startsWith("tribeParts_")).map(([,v])=>v.seconds);
  assert.deepEqual(parts(),[45]);
  await ok("chief","kick",{code:"one"});time+=45000;await pulse();
  assert.deepEqual(parts(),[45]);
  time+=100000;
  assert.equal((await ok("chief","home")).war.mine.seconds,0);
  assert.equal((await ok("chief","previous")).mine.seconds,45);
  assert.equal(db.store.get("tribes/"+id).count,1);
});
test("Tribes: cached leaderboard reads only top 20 and roster uses cursors",async()=>{
  const {ok,db,id}=await game();const {war}=await ok("chief","home");
  for(let i=1;i<=35;i++){
    db.seed("tribes","t"+i,{name:"T"+i,count:2,avatar:1});
    db.seed("tribeBoard_"+war.week,"t"+i,{seconds:i});
    db.seed("tribeMembers","x"+i,{directory:id+":m:x"+i,role:"member",tribe:id});
  }
  const list=await ok("one","ranking");
  assert.equal(list.items.length,20);assert.equal(list.items[0].seconds,35);
  const n=db.calls.filter(k=>k.includes(":runQuery")).length;
  await ok("two","ranking");assert.equal(db.calls.filter(k=>k.includes(":runQuery")).length,n);
  const p=await ok("chief","members"),p2=await ok("chief","members?after="+p.next);
  assert.equal(p.rows.length,25);assert.equal(p2.rows.length,11);
});
test("Tribes: final idle study interval reaches ranking without opening the tribe page",async t=>{
  let now=Date.UTC(2026,2,15,14);t.mock.method(Date,"now",()=>now);
  const {ok,id}=await game();
  const pulse=()=>ok("chief","study/pulse",{active:true});
  await pulse();now+=45000;await pulse();now+=45000;await pulse();
  now+=130000;
  const rows=(await ok("outside","ranking")).items;
  assert.equal(rows[0].id,id);
  assert.equal(rows[0].seconds,90);
});

test("Committed membership is immediately available and codes work in uppercase",async()=>{
  const {ok,run}=await game();
  assert.equal((await ok("one","home")).pending,null);
  const result=await ok("one","create",{title:"  نسور  الرافدين ",avatar:6});
  assert.equal(result.role,"leader");
  assert.equal(result.tribe.id,result.id);
  assert.equal(result.tribe.name,"نسور الرافدين");
  assert.equal(result.tribe.avatar,6);
  assert.equal((await ok("two","search?q="+result.id.toUpperCase())).items[0].id,result.id);
  assert.equal((await run("two","create",{title:"نسور الرافدين"})).status,409);
  assert.equal((await run("one","create",{title:"نسور العراق"})).status,409);
  assert.equal((await ok("one","home")).tribe.count,1);
});

test("Custom names, moderation, duplicate prevention, administration and disbanding",async()=>{
 const w=await loadWorker(),{db,env}=makeApp();
 const run=(role,path,body,code)=>call(w,env,role,body?"POST":"GET","/api/tribe/"+path,body,{code});
 for(const title of ["قَحْـبة","مدير المنصة","رسالة خاصة","f u c k","abc@me","https://a","123","أ".repeat(31)]){
  assert.equal((await run("student","create",{title})).status,400,title);
 }
 const title="رواد  العلم";
 const created=await run("student","create",{title});
 assert.equal(created.status,200);
 const id=created.json.id;
 assert.equal((await run("student","create",{title},"student2")).status,409);
 await run("student","join",{id},"student2");
 assert.equal((await run("admin","search")).json.items[0].name,"رواد العلم");
 assert.equal((await run("owner","search?q="+encodeURIComponent("رواد"))).json.items.length,1);
 for(const r of ["student","grader","teacher","deputy"])assert.equal((await run(r,"delete",{id})).status,403);
 assert.equal((await run("admin","delete",{id})).status,200);
 assert.equal(db.store.has("tribes/"+id),false);
 assert.equal(db.store.get("presence/student1").tribe,"");
 assert.equal((await run("student","search")).json.items.length,0);
 assert.equal((await run("student","create",{title},"student2")).status,200);
 assert.equal((await run("student","create",{title:"Elite Science"})).status,200);
});

test("Owner disbands a 500-seat tribe across bounded batches and releases its rival",async()=>{
 const {env,db}=makeApp(), w=await loadWorker();
 const req=(role,path,body,code)=>call(w,env,role,body?"POST":"GET","/api/tribe/"+path,body,{code});
 const {id}= (await req("student","create",{title:"أهل العلم"})).json;
 const other=(await req("student","create",{title:"طلاب المستقبل"},"student2")).json.id;
 db.store.get("tribes/"+id).count=500;
 for(let i=0;i<499;i++){
  db.seed("tribeMembers","m"+i,{tribe:id,directory:id+":m:m"+i});
  db.seed("presence","m"+i,{tribe:id,activeAt:123});
 }
 assert.equal((await req("owner","delete",{id})).status,200);
 for(let i=0;i<499;i++){
  assert.equal(db.store.get("tribeMembers/m"+i).tribe,undefined);
  assert.equal(db.store.get("presence/m"+i).tribe,"");
  assert.equal(db.store.get("presence/m"+i).activeAt,123);
 }
 const home=await req("student","home",null,"student2");
 assert.equal(home.json.tribe.id,other);
 assert.equal(home.json.war.rival,null);
});
