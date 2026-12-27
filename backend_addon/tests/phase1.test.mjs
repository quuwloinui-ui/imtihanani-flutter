import { test } from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker, call } from "./harness.mjs";

async function fixture() {
  const {db,env}=makeApp(), worker=await loadWorker();
  const get=(role,url,code)=>call(worker,env,role,"GET","/api/"+url,null,{code});
  const post=(role,url,b)=>call(worker,env,role,"POST","/api/"+url,b);
  const user=db.store.get("usr/student1");
  user.gids=["a"];
  db.store.get("usr/student2").gids=["b"];
  db.seed("gp","a",{graders:["grader1"],teachers:["teacher1"],assts:["assistant1"]});
  db.seed("gp","b",{graders:["other"],assts:["grader1"]});
  const record={title:"quiz",start:Date.now()-5000,mins:1,qs:[{n:"one",max:10,modelAnswer:"secret"}]};
  db.seed("exm","e",{...record,gids:["a"],qimgs:["q1"],aimgs:["a1"],answer:"secret"});
  db.seed("exm","both",{...record,gids:["a","b"]});
  db.seed("exm","hidden",{...record,gids:["b"]});
  db.seed("exm","all",{...record,gids:[]});
  for(const kind of ["a","q"])db.seed("img",kind+"1",{exam:"e",kind,d:"AAAA"});
  for(const exam of ["e","both","hidden"])for(const code of ["student1","student2"]){
    db.seed("sub",exam+"__"+code,{exam,code,done:true,pages:["f/"+code],comment:"private"});
    db.seed("pgi",code,{d:"AAAA"});
  }
  return {db,env,get,post,user,worker};
}
test("student exam list, own history and direct routes use current membership",async()=>{
  const {get,post,user}=await fixture();
  const list=await get("student","exams");
  assert.deepEqual(list.json.exams.map(e=>e.id).sort(),["all","both","e"]);
  assert.ok(!JSON.stringify(list.json).includes("secret"));
  assert.deepEqual((await get("student","my")).json.subs.map(x=>x.exam).sort(),["both","e"]);
  assert.equal((await post("student","finish",{exam:"hidden"})).status,403);
  assert.equal((await get("student","pic?id=q1")).status,200);
  user.gids=["b"];
  assert.equal((await get("student","pic?id=q1")).status,403);
  assert.equal((await get("student","sub?exam=e")).status,403);
  assert.ok(!(await get("student","exams")).json.exams.some(e=>e.id==="e"));
});
test("student can only read own submission and page, including in shared groups",async()=>{
  const {get,user}=await fixture();
  user.gids=["a","b"];
  for(const code of ["student1","student2"]){
    const status=code==="student1"?200:403;
    assert.equal((await get("student","sub?exam=both&code="+code)).status,status);
    assert.equal((await get("student","img?e=both&i=0&c="+code)).status,status);
  }
});
test("paper list, page, annotations and grade require the same assigned group",async()=>{
  const {db,get,post,user}=await fixture();
  async function check(code,status,gradeStatus=status){
    assert.equal((await get("grader","sub?exam=both&code="+code)).status,status);
    assert.equal((await get("grader","img?e=both&i=0&c="+code)).status,status);
    assert.equal((await post("grader","grade",{exam:"both",code,scores:[5]})).status,gradeStatus);
  }
  assert.deepEqual((await get("grader","subs?exam=both")).json.rows.map(x=>x.code),["student1"]);
  await check("student1",200);
  await check("student2",403);
  user.grd="other";
  await check("student1",403);
  user.grd="grader1";
  db.seed("asgn","a__grader1",{canGrade:false,role:"grader"});
  await check("student1",403,404);
  assert.notEqual((await get("grader","subs?exam=both")).status,200);
});
test("no cross-group paper or unrelated staff access even with previous assignment",async()=>{
  const {get,user}=await fixture();
  user.gids=["a","b"];user.grd="grader1";
  assert.equal((await get("grader","img?e=hidden&c=student1&i=0")).status,403);
  for(const role of ["assistant","teacher","admin"]) {
    assert.equal((await get(role,"img?e=e&c=student1&i=0")).status,403);
    assert.equal((await get(role,"sub?exam=e&code=student1")).status,403);
  }
});
test("model images follow the full submission window including grace and explicit closure",async()=>{
  const {db,get}=await fixture();
  const ex=db.store.get("exm/e");
  for(const [ago,closed,reveal] of [[-60000,false,false],[5000,false,false],[90000,false,false],[181000,false,true],[2000,true,true]]){
    ex.start=Date.now()-ago;ex.ended=closed;
    const row=(await get("student","exams")).json.exams.find(e=>e.id==="e");
    assert.deepEqual(row.aimgs,reveal?["a1"]:[]);
    assert.equal((await get("student","pic?id=a1")).status,reveal?200:403);
    assert.equal((await get("student","pic?id=q1")).status,ago<0?403:200);
  }
  db.seed("img","stray",{exam:"e",kind:"a",d:"AAAA"});
  assert.equal((await get("student","pic?id=stray")).status,403);
});
test("online quiz scoping and review only after a recorded submission",async()=>{
  const {db,get,post}=await fixture();
  for(const id of ["a","b"])db.seed("qz",id,{title:id,gids:[id],start:Date.now()-5000,mins:5,qs:[{t:"Q",opts:["A","B"],ans:1,modelAnswer:"secret",exp:"secret"}]});
  const list=(await get("student","quizzes")).json.quizzes;
  assert.deepEqual(list.map(x=>x.id),["a"]);
  assert.ok(!JSON.stringify(list).includes("secret"));
  assert.equal((await post("student","quiz/submit",{id:"b",answers:[0]})).status,404);
  assert.equal((await post("student","challenge/create",{quizId:"a",toCode:"student2"})).status,403);
  const submit=await post("student","quiz/submit",{id:"a",answers:[1]});
  assert.equal(submit.status,200);assert.equal(submit.json.review.length,1);
  assert.equal(db.store.get("qzs/a_student1").code,"student1");
});
test("students have private staff support only, no student chat or free room titles",async()=>{
  const {post,get}=await fixture();
  for(const room of ["g_a","d_student2","staff","friends","tribe","study-room"]){
    assert.equal((await post("student","chat/send",{room,t:"message"})).status,403);
  }
  assert.equal((await post("student","chat/send",{room:"d_student1",t:"support"})).status,200);
  assert.equal((await get("student","chat?room=d_student1","student2")).status,403);
  for(const route of ["friends/request","tribe/chat","clan/send","study-room/create","tournament/cheer"]){
    assert.equal((await post("student",route,{message:"no"})).status,403);
  }
  const r=await post("student","study-room/create",{friendCodes:["student2"],title:"private text"});
  assert.equal(r.status,200);assert.ok(!JSON.stringify(r.json).includes("private text"));
  assert.equal((await post("student","tournament/register",{teamName:"private text"})).status,400);
});
test("custom duels accept only curriculum text and never relay submitted labels or answers",async()=>{
  const {post,env,db}=await fixture();
  env.ASSETS.fetch=async()=>Response.json([{subject:"math",question:"1+1",answer:"2"}]);
  const data={toCode:"student2",quizTitle:"private text",subject:"math",qs:[{t:"private text",type:"written"}]};
  assert.equal((await post("student","challenge/create",data)).status,400);
  data.qs=[{t:"1+1",type:"written",modelAnswer:"private text"}];
  const r=await post("student","challenge/create",data);
  assert.equal(r.status,200);assert.ok(!JSON.stringify(r.json).includes("private text"));
  assert.equal(db.store.get("chl/"+r.json.challenge.id).qs[0].modelAnswer,"2");
});
test("staff lock is four wrong attempts per IP/device and survives a new Worker",async()=>{
  const {env}=makeApp();let w=await loadWorker();
  async function login(d,n,ip="10.0.0.1"){
    const r=await w.fetch(new Request("https://app.test/api/login",{method:"POST",headers:{"CF-Connecting-IP":ip,"content-type":"application/json"},body:JSON.stringify({c:"admin",n,d})}),env);
    return r.status;
  }
  for(let i=0;i<4;i++)assert.equal(await login("one","wrong"),401);
  assert.equal(await login("one",env.ADMIN_PASS),429);
  assert.equal(await login("two",env.ADMIN_PASS),200);
  assert.equal(await login("one",env.ADMIN_PASS,"10.0.0.2"),200);
  w=await loadWorker();
  assert.equal(await login("one",env.ADMIN_PASS),429);
});

test("Peer options rebuilt in one topic; a cross-topic true/false proposal and essay are rejected",async()=>{
  const {post,env,db}=await fixture();
  env.ASSETS.fetch=async()=>Response.json([
    ...["هل","أين","متى","كيف"].map((answer,i)=>({subject:"عربي",chapter:"النحو",topic:"استفهام",question:"س"+i,answer})),
    {subject:"عربي",chapter:"النحو",topic:"نفي",question:"سالب",answer:"لن"},
    {subject:"عربي",chapter:"النحو",topic:"استفهام",question:"مقال",answer:"طويل ".repeat(30)}
  ]);
  const send=q=>post("student","challenge/create",{toCode:"student2",subject:"عربي",qs:[q]});
  const r=await send({type:"mcq",t:"س0",opts:["هل","لن"]});
  assert.equal(r.status,200);
  const q=db.store.get("chl/"+r.json.challenge.id).qs[0];
  assert.deepEqual(new Set(q.opts),new Set(["هل","أين","متى","كيف"]));
  assert.equal(q.opts[q.ans],"هل");
  assert.equal((await send({type:"tf",t:"س0\n\nالإجابة المقترحة: لن"})).status,400);
  assert.equal((await send({type:"written",t:"مقال"})).status,400);
});
