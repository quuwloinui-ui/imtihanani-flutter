import test from "node:test";
import assert from "node:assert/strict";
import {makeApp,loadWorker,call,mkToken} from "./harness.mjs";

async function fixture(){
  const {env,db}=makeApp(), worker=await loadWorker();
  const post=(role,path,body,code)=>call(worker,env,role,"POST","/api/"+path,body,{code});
  const cookie="__Host-session="+mkToken({r:"student",c:"student1",e:Date.now()+60000});
  const raw=(path,body,headers={})=>worker.fetch(new Request("https://app.test/api/"+path,
    {method:"POST",headers:{cookie,...headers},body}),env);
  db.store.get("usr/student1").gids=["a"];
  db.seed("gp","a",{graders:["grader1"]});
  db.seed("exm","e",{title:"test",start:Date.now()-1000,mins:30,gids:["a"],qs:[{max:10}]});
  return {env,db,post,raw,worker};
}
test("Concurrent attempts share a persistent reservation",async()=>{
  const {env}=makeApp();
  const workers=await Promise.all(Array.from({length:7},()=>loadWorker()));
  const results=await Promise.all(workers.map(w=>call(w,env,null,"POST","/api/login",{c:"admin",n:"wrong",d:"device"})));
  assert.equal(results.filter(x=>x.status===401).length,4);
  assert.equal(results.filter(x=>x.status===429).length,3);
  const r=await call(workers[0],env,null,"POST","/api/login",{c:"admin",n:env.ADMIN_PASS,d:"other"});
  assert.match(r.headers.get("set-cookie"),/^__Host-session=.*; Secure; HttpOnly; SameSite=Strict$/);
});
test("Guest login cannot replay another cookie",async()=>{
  const {raw}=await fixture();
  const send=()=>raw("login/guest","{}",{cookie:"","idempotency-key":"anonymous-test-key"});
  const [a,b]=await Promise.all([send(),send()]);
  assert.notEqual(a.headers.get("set-cookie"),b.headers.get("set-cookie"));
});
test("Replay isolated by body and current authorization",async()=>{
  const {db,raw}=await fixture();
  const invoke=n=>raw("prefs",JSON.stringify({n}),{"idempotency-key":"same-key-test"});
  assert.equal((await invoke(1)).status,200);
  assert.equal((await invoke(1)).headers.get("x-idempotent-replay"),"true");
  assert.equal((await invoke(2)).headers.get("x-idempotent-replay"),null);
  db.store.get("usr/student1").locked=true;
  assert.equal((await invoke(1)).status,401);
});
test("Account read failure, old session and missing settings fail closed",async()=>{
  const {env,db,post,worker}=await fixture();
  db.store.get("usr/student1").sessionGeneration="new";
  assert.equal((await post("student","prefs",{})).status,401);
  assert.equal((await call(worker,{...env,SESSION_SECRET:""},null,"POST","/api/login/guest",{})).status,503);
  globalThis.fetch=async()=>{throw Error("unavailable");};
  assert.equal((await call(worker,env,"student","GET","/api/prefs")).status,503);
});
test("Malformed input, byte limits, origin and Gemini",async()=>{
  const {raw,post}=await fixture();
  assert.equal((await raw("prefs","{")).status,400);
  assert.equal((await raw("prefs",'{"nested":{"__proto__":1}}')).status,400);
  assert.equal((await raw("prefs","{}",{origin:"https://elsewhere.invalid"})).status,403);
  assert.equal((await raw("upload",new Uint8Array(700001))).status,413);
  assert.equal((await post("student","ai/ask",{message:"a".repeat(2001)},"student2")).status,400);
  assert.equal((await post("student","ai/ask",{message:"a",img:"AAAA"},"student2")).status,400);
});
test("Only one activation across simultaneous accounts",async()=>{
  const {db,post}=await fixture();
  db.seed("actcode","ONCE",{used:false});
  const results=await Promise.all(["student1","student2"].map(c=>post("student","subscription/redeem",{code:"ONCE"},c)));
  assert.equal(results.filter(x=>x.status===200).length,1);
  assert.equal([...db.store.keys()].filter(k=>k.startsWith("red/")).length,1);
});
test("Parallel uploads leave a single readable object per key and preserve both pages",async()=>{
  const {env,db,post,raw}=await fixture();
  const objects=new Map();
  env.R2={put:async(k,b)=>objects.set(k,b),delete:async k=>objects.delete(k)};
  const photo=new Uint8Array(2500);photo.set([255,216,255]);
  const send=k=>raw("upload?e=e&k="+k,photo);
  const responses=await Promise.all(["aaaaaaaa","aaaaaaaa","bbbbbbbb"].map(send));
  assert.deepEqual(responses.map(r=>r.status),[200,200,200]);
  const pages=db.store.get("sub/e__student1").pages;
  assert.equal(pages.length,2);
  assert.equal(objects.size,2);
  for (const p of pages) assert.ok(objects.has(p.split("|")[0]));
  assert.equal((await post("student","finish",{exam:"e"})).status,200);
  assert.equal((await send("cccccccc")).status,403);
  assert.equal((await raw("replace?e=e&k=dddddddd&i=0",photo)).status,403);
});
test("Grading rejects missing, unfinished, invalid and stale submissions",async()=>{
  const {post,db,worker,env}=await fixture();
  let revision;
  const grade=scores=>post("grader","grade",{exam:"e",code:"student1",scores,revision});
  assert.equal((await grade([7])).status,404);
  db.seed("sub","e__student1",{code:"student1",exam:"e",pages:["f/p"]});
  assert.equal((await grade([7])).status,409);
  db.store.get("sub/e__student1").done=true;
  for(const scores of [[],["1"],[11],[-1]])assert.equal((await grade(scores)).status,400);
  const opened=await call(worker,env,"grader","GET","/api/sub?exam=e&code=student1");
  revision=opened.json.revision;
  assert.ok(revision);
  const responses=await Promise.all([grade([8]),grade([9])]);
  assert.deepEqual(responses.map(x=>x.status).sort(),[200,409]);
});
test("Parallel objections and replies cannot overwrite each other",async()=>{
  const {post,db}=await fixture();
  db.seed("sub","e__student1",{code:"student1",exam:"e",graded:true,done:true});
  const submit=()=>post("student","obj",{exam:"e",text:"review"});
  const reply=()=>post("grader","obj/reply",{exam:"e",code:"student1",reply:"reviewed"});
  for(const fn of [submit,reply])assert.equal((await Promise.all([fn(),fn()])).filter(r=>r.status===200).length,1);
  assert.equal(db.store.get("obj/e__student1").n,1);
});
test("A concurrent device transfer has one recipient",async()=>{
  const {post,db}=await fixture();
  const token="device_abcdefghijklmnopqrstuvwxyz";
  const res=await Promise.all(["student1","student2"].map(c=>post("student","push/register",{token},c)));
  assert.deepEqual(res.map(r=>r.status),[200,200]);
  assert.equal([...db.store.values()].filter(u=>u.fcmTokens?.includes(token)).length,1);
});
test("Student identity and client log contents remain private",async()=>{
  const {db,worker,env,raw}=await fixture();
  Object.assign(db.store.get("usr/student1"),{monthlyCode:"private",pph:"07777777777"});
  const boot=await call(worker,env,"student","GET","/api/boot");
  assert.equal(boot.json.user.monthlyCode,undefined);
  const staff=await call(worker,env,"grader","GET","/api/users");
  assert.equal(staff.json.users[0].pph,undefined);
  const orig=console.error,lines=[];
  try{
    console.error=(...args)=>lines.push(args.join(" "));
    await raw("client-log",JSON.stringify({where:"private",stack:"private",error:"private"}));
  }finally{console.error=orig;}
  assert.ok(lines.length);
  assert.ok(!lines.join("").includes("private"));
});

test("All 40 annotated pages survive grading and malformed pages do not replace them",async()=>{
  const {post,db}=await fixture();
  const pages=Array.from({length:40},(_,i)=>"p/"+i);
  db.seed("sub","e__student1",{code:"student1",exam:"e",pages,done:true});
  const grade=ann=>post("grader","grade",{exam:"e",code:"student1",scores:[7],ann});
  const marks=pages.map((_,i)=>JSON.stringify([{page:i}]));
  assert.equal((await grade(marks)).status,200);
  for (const ann of [[...marks,"[]"],["{"],["null"],{}]) assert.equal((await grade(ann)).status,400);
  assert.deepEqual(db.store.get("sub/e__student1").ann,marks);
});

test("Indexed deletion anonymizes rooms across pages and respects a transferred device",async()=>{
  const {post,db,env}=await fixture();
  const token="device_abcdefghijklmnopqrstuvwxyz";
  await post("student","push/register",{token},"student2");
  db.store.get("usr/student1").fcmTokens=[token];
  for(let i=0;i<203;i++)db.seed("srm","room"+i,{
    hostCode:"student1",hostName:"name",winnerCode:"student1",winnerName:"name",
    members:[{code:"student1",name:"name"},{code:"student2",name:"other"}],status:"finished"
  });
  let after="";
  do {
    const r=await post("owner","maintenance/rooms",{after,apply:true});
    assert.equal(r.status,200);
    after=r.json.next;
  }while(after);
  env.ROOM_PARTICIPANTS_READY="1";
  assert.equal((await post("student","account/delete",{})).status,200);
  for(let i=0;i<203;i++) {
    const r=db.store.get("srm/room"+i);
    assert.equal(r.winnerName,"حساب محذوف");
    assert.equal(r.members[1].name,"other");
    assert.equal(JSON.stringify(r).includes("student1"),false);
  }
  const device=[...db.store.entries()].find(([k])=>k.startsWith("fcm_dev/"))?.[1];
  assert.equal(device?.code,"student2");
});

test("Remove one of seven uploaded pages without shifting a stale delete onto another page",async()=>{
 const {db,env,worker,post,raw}=await fixture();
 const objects=new Map();
 env.R2={put:async(k,v)=>objects.set(k,v),delete:async k=>objects.delete(k)};
 const photo=new Uint8Array(2500);photo.set([255,216,255]);
 for(let i=0;i<7;i++)assert.equal((await raw("upload?e=e&k=picture"+i,photo)).status,200);
 const path="sub/remove",body={exam:"e",index:3,key:"picture3",version:0};
 const before=await call(worker,env,"student","GET","/api/sub?exam=e");
 assert.equal(before.json.sub.pages[3].key,body.key);
 assert.equal((await post("student",path,body,"student2")).status,403);
 assert.equal((await post("student",path,{...body,code:"student1"})).status,403);
 assert.equal((await post("student",path,body)).status,200);
 assert.equal((await post("student",path,body)).status,409);
 assert.equal((await raw("replace?e=e&k=abcdefgh&i=3&expected=picture3",photo)).status,409);
 assert.equal(objects.size,6);
 assert.deepEqual(db.store.get("sub/e__student1").pages.map(x=>x.split("|")[3]),[0,1,2,4,5,6].map(i=>"picture"+i));
 assert.equal((await post("student","finish",{exam:"e"})).status,200);
 assert.equal((await post("student",path,{...body,index:0,key:"picture0"})).status,403);
});

test("Page order is atomic, scoped and survives receipt retries", async()=>{
 const {post,raw,db}=await fixture();
 const jpeg=new Uint8Array(2200);jpeg.set([255,216,255]);
 for(let i=0;i<3;i++)assert.equal((await raw("upload?e=e&k=pagekey"+i,jpeg)).status,200);
 const order=[2,0,1].map(i=>({i,key:"pagekey"+i,v:0}));
 const move=(pages,code)=>post("student","sub/order",{exam:"e",pages},code);
 assert.equal((await move(order,"student2")).status===200,false);
 assert.equal((await move([order[0],order[0],order[1]])).status,409);
 const moved=await move(order);
 assert.equal(moved.status,200);
 assert.deepEqual(moved.json.sub.pages.map(p=>p.key),order.map(p=>p.key));
 assert.equal((await move(order)).status,409);
 assert.equal((await post("student","finish",{exam:"e",pages:order})).status,409);
 const sent=await post("student","finish",{exam:"e",pages:moved.json.sub.pages});
 assert.equal(sent.json.sub.n,3);assert.ok(sent.json.sub.doneAt>0);
 assert.match(sent.json.sub.receipt,/^[a-z2-9]{12}$/);
 assert.equal((await post("student","finish",{exam:"e"})).json.sub.receipt,sent.json.sub.receipt);
 assert.equal((await move(order)).status,403);
 assert.equal(db.store.get("sub/e__student1").done,true);
});

test("Cancellation cannot hide a match or edit another player's search",async()=>{
 const {db,post}=await fixture();
 db.seed("chl","ongoing",{fromCode:"student1",toCode:"RANDOM",status:"searching",at:Date.now()});
 const cancel=code=>post("student","challenge/cancel",{id:"ongoing"},code);
 assert.equal((await cancel("student2")).status,404);
 assert.equal(db.store.get("chl/ongoing").status,"searching");
 assert.equal((await cancel("student1")).json.cancelled,true);
 assert.equal((await cancel("student1")).json.cancelled,true);
 db.seed("chl","ongoing",{fromCode:"student1",toCode:"student2",status:"matched",at:Date.now()});
 assert.equal((await cancel("student1")).status,409);
 assert.equal(db.store.get("chl/ongoing").status,"matched");
});

test("Seven photos survive a lost reply and duplicate finish without extra pages",async()=>{
  const {env,db,post,raw}=await fixture();
  const objects=new Map();
  env.R2={put:async(k,b)=>objects.set(k,b),delete:async k=>objects.delete(k)};
  const send=i=>{
    const photo=new Uint8Array(2500);photo.set([255,216,255,i]);
    return raw("upload?e=e&k=pagekey"+i,photo);
  };
  for(const batch of [[0,1],[2,3],[4,5],[6,1]]){
    const replies=await Promise.all(batch.map(send));
    assert.deepEqual(replies.map(r=>r.status),[200,200]);
  }
  const finish=()=>post("student","finish",{exam:"e"});
  assert.equal((await finish()).status,200);
  assert.equal((await finish()).status,200);
  const sub=db.store.get("sub/e__student1");
  assert.ok(sub.done);
  assert.equal(sub.pages.length,7);
  assert.equal(objects.size,7);
  assert.deepEqual(sub.pages.map(p=>p.split("|")[3]).sort(),Array.from({length:7},(_,i)=>"pagekey"+i));
  assert.ok(sub.pages.every(p=>objects.has(p.split("|")[0])));
});
