import test from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker, call } from "./harness.mjs";

const worker = await loadWorker();

function seedStudent(db, code, name, prov) {
  db.seed("usr", code, {
    name,
    role: "student",
    prov,
    sub: true,
    exp: Date.now() + 9e11,
    subEnd: Date.now() + 9e11,
    trialEnd: Date.now() + 9e11,
    locked: false,
  });
}

test("Chapter Boss Raid: إطلاق غارة فصل + ضربات متتالية (Combo) حتى إسقاط الزعيم", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "r1", "مهاجم كركوك", "كركوك");

  // الطالب لا يستطيع إنشاء غارة (403)
  const denied = await call(worker, env, "student", "POST", "/api/raid/create", {
    subject: "الفيزياء",
    chapter: "الفصل الأول",
  }, { code: "r1" });
  assert.equal(denied.status, 403);

  // المدير يطلق غارة بطاقة 300 نقطة
  const cRes = await call(worker, env, "owner", "POST", "/api/raid/create", {
    subject: "الفيزياء",
    chapter: "المتسعات",
    bossMaxHp: 300,
    notify: false,
    qs: [
      { id: "rq1", type: "mcq", t: "س1", opts: ["أ", "ب"], ans: 0 },
      { id: "rq2", type: "tf", t: "س2", ans: 0 },
      { id: "rq3", type: "mcq", t: "س3", opts: ["ج", "د"], ans: 0 },
    ],
  });
  assert.equal(cRes.status, 200);
  const raidId = cRes.json.raid.id;
  assert.equal(cRes.json.raid.bossHp, 300);

  // ضربة أولى صحيحة (-100)
  const a1 = await call(worker, env, "student", "POST", "/api/raid/attack", {
    raidId,
    questionId: "rq1",
    answer: 0,
  }, { code: "r1" });
  assert.equal(a1.status, 200);
  assert.equal(a1.json.correct, true);
  assert.equal(a1.json.damage, 100);
  assert.equal(a1.json.raid.bossHp, 200);

  // ضربة ثانية خاطئة -> تصفير الـ Combo
  const a2 = await call(worker, env, "student", "POST", "/api/raid/attack", {
    raidId,
    questionId: "rq2",
    answer: 1,
  }, { code: "r1" });
  assert.equal(a2.json.correct, false);
  assert.equal(a2.json.combo, 0);

  // ضربتان متتاليتان صحيحتان لإسقاط الزعيم
  await call(worker, env, "student", "POST", "/api/raid/attack", {
    raidId,
    questionId: "rq2",
    answer: 0,
  }, { code: "r1" });
  const a4 = await call(worker, env, "student", "POST", "/api/raid/attack", {
    raidId,
    questionId: "rq3",
    answer: 0,
  }, { code: "r1" });
  assert.equal(a4.json.raid.bossHp, 0);
  assert.equal(a4.json.raid.status, "defeated");
});

test("Ministerial Blitz 100s: بدء 100 ثانية + خمس نقاط للصح وخصم خمس للخطأ + لوحة الصدارة", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "b1", "نور البصرة", "البصرة");

  const startRes = await call(worker, env, "student", "POST", "/api/blitz/start", {
    subject: "شامل وزاري",
  }, { code: "b1" });
  assert.equal(startRes.status, 200);
  assert.equal(startRes.json.timeLeftMs, 100000);
  assert.ok(startRes.json.question);
  const sid = startRes.json.sessionId;
  const q1 = startRes.json.question;

  // إجابة على السؤال الأول (يتحدث العداد والنتيجة)
  const ansRes = await call(worker, env, "student", "POST", "/api/blitz/answer", {
    sessionId: sid,
    questionId: q1.id,
    answer: q1.type === "written" ? "نسبة الشحنة" : 0,
  }, { code: "b1" });
  assert.equal(ansRes.status, 200);
  assert.equal(ansRes.json.score,ansRes.json.correct?5:-5);assert.ok(ansRes.json.timeLeftMs<=100000);

  const lbRes = await call(worker, env, "student", "GET", "/api/blitz/leaderboard", null, { code: "b1" });
  assert.equal(lbRes.status, 200);
  assert.ok(lbRes.json.leaderboard.length >= 1);
});

test("Iraq Territory Conquest: إعلان غزو علمي + قتال المهاجم والمدافع + احتلال المحافظة على الخريطة", async t => {
  const start=Math.floor(Date.now()/10800000)*10800000;
  let now=start+1000;t.mock.method(Date,"now",()=>now);
  const { env, db } = makeApp();
  seedStudent(db, "k_att", "مهاجم كركوك", "كركوك");
  seedStudent(db, "b_def", "مدافع بغداد", "بغداد");

  // 1) جلب الخريطة (18 محافظة)
  const mapRes = await call(worker, env, "student", "GET", "/api/conquest/map", null, { code: "k_att" });
  assert.equal(mapRes.status, 200);
  assert.equal(mapRes.json.conquest.territories.length, 18);

  // 2) كركوك تعلن غزواً علمياً على بغداد في الفيزياء
  const launchRes = await call(worker, env, "student", "POST", "/api/conquest/launch", {
    targetProv: "بغداد",
    subject: "الفيزياء",
    notify: false,
  }, { code: "k_att" });
  assert.equal(launchRes.status, 200);
  assert.equal(launchRes.json.launched, true);
  const invId = launchRes.json.invasionId;
  const bgd = launchRes.json.conquest.territories.find((t) => t.prov === "بغداد");
  assert.equal(bgd.status, "under_attack");
  assert.ok(bgd.activeInvasion.questions.length > 0);

  seedStudent(db,"other","test","النجف");
  assert.equal((await call(worker,env,"student","POST","/api/conquest/fight",{invasionId:invId,side:"defender",prov:"بغداد"},{code:"other"})).status,403);
  assert.equal(bgd.activeInvasion.endsAt,start+1800000);
  // 3) المهاجم (كركوك) يجيب صح على سؤالين
  const ansA = {};
  for (const q of bgd.activeInvasion.questions) {
    if (q.type==="mcq") ansA[q.id]=db.store.get("conquest/iraq_map").activeInvasions[0].qs.find(x=>x.id===q.id).ans;
  }
  const f1 = await call(worker, env, "student", "POST", "/api/conquest/fight", {
    invasionId: invId,
    answers: ansA,
  }, { code: "k_att" });
  assert.equal(f1.status, 200);
  assert.equal(f1.json.side, "attacker");
  assert.ok(f1.json.score >= 100);

  // 4) المدافع (بغداد) يخطئ (0 نقطة)
  const f2 = await call(worker, env, "student", "POST", "/api/conquest/fight", {
    invasionId: invId,
    answers: { ry_def_1: -1 },
  }, { code: "b_def" });
  assert.equal(f2.status, 200);
  assert.equal(f2.json.side, "defender");
  assert.equal(f2.json.score, 0);

  // 5) حسم المعركة -> كركوك تحتل بغداد وتتصدر الخريطة (محافظتان)
  const resRes = await call(worker, env, "owner", "POST", "/api/conquest/resolve", {
    invasionId: invId,
  });
  assert.equal(resRes.status, 200);
  const bgdAfter = resRes.json.conquest.territories.find((t) => t.prov === "بغداد");
  assert.equal(bgdAfter.controllerProv, "كركوك");
  assert.equal(bgdAfter.isOccupied, true);
  assert.equal(resRes.json.conquest.dominanceLeaderboard[0].prov, "كركوك");
  assert.equal(resRes.json.conquest.dominanceLeaderboard[0].controlled, 2);
});

test("الغارة: السؤال نفسه لا يضرب الزعيم مرتين لنفس الطالب", async () => {
  const worker = await loadWorker();
  const { env, db } = makeApp();
  seedStudent(db, "r9", "طالب", "كركوك");
  const c = await call(worker, env, "owner", "POST", "/api/raid/create", { subject: "ف", chapter: "ب", bossMaxHp: 1000, notify: false, qs: [{ id: "a", type: "mcq", t: "س", opts: ["أ", "ب"], ans: 0 }, { id: "b", type: "mcq", t: "س2", opts: ["أ", "ب"], ans: 0 }] });
  const hit = () => call(worker, env, "student", "POST", "/api/raid/attack", { raidId: c.json.raid.id, questionId: "a", answer: 0 }, { code: "r9" });
  assert.ok((await hit()).json.damage > 0);
  const again = await hit();
  assert.equal(again.status, 200);
  assert.equal(again.json.damage, 0);
});

test("الأصدقاء: تخمين أكواد الطلاب محدود بالمحاولات الخاطئة يومياً", async () => {
  const worker = await loadWorker();
  const { env, db } = makeApp();
  seedStudent(db, "e1", "طالب", "كركوك");
  const go = (path, body) => call(worker, env, "student", "POST", path, body, { code: "e1" });
  for (let i = 0; i < 12; i++) assert.equal((await go("/api/friends/add", { code: "none" + i })).status, 404);
  for (let i = 0; i < 8; i++) assert.equal((await go("/api/study-room/create", { friendCodes: ["zz" + i] })).status, 404);
  assert.equal((await go("/api/friends/add", { code: "none99" })).status, 429);
});

test("Monthly standings cap reads at twenty and count exact rank beyond them",async()=>{
  const {env,db}=makeApp(),m=new Date(Date.now()+10800000).toISOString().slice(0,7);
  seedStudent(db,"ranker","Rank","بغداد");
  for(let i=0;i<35;i++)db.seed("season_"+m,"row"+i,{name:"row"+i,score:10+i});
  db.seed("season_"+m,"ranker",{name:"Rank",score:2});
  const res=await call(worker,env,"student","GET","/api/quiz/monthly-leaderboard",null,{code:"ranker"});
  assert.equal(res.json.top20.length,20);
  assert.equal(res.json.top20[0].score,44);
  assert.equal(res.json.myRank,36);
});
test("Study uses elapsed server time, pairs students, ignores offline gaps",async t=>{
  let now=Math.floor(Date.now()/3600000)*3600000+60000;t.mock.method(Date,"now",()=>now);
  const {env,db}=makeApp();
  const pulse=code=>call(worker,env,"student","POST","/api/study/pulse",{active:true,seconds:99999},{code});
  for(const c of ["pa","pb"]){seedStudent(db,c,c,"بغداد");assert.equal((await pulse(c)).status,200);}
  now+=60000;await pulse("pa");now+=300000;await pulse("pa");
  const r=await call(worker,env,"student","GET","/api/study/status",null,{code:"pa"});
  assert.equal(r.json.today,60);assert.equal(r.json.monthly,60);assert.ok(r.json.rival);
  assert.equal(r.json.active.length,1);
});
test("Closed raid window rejects launches",async t=>{
  const now=Math.floor(Date.now()/10800000)*10800000+1800000;t.mock.method(Date,"now",()=>now);
  const {env,db}=makeApp();seedStudent(db,"outside","test","بغداد");
  assert.equal((await call(worker,env,"student","POST","/api/conquest/launch",{targetProv:"كركوك"},{code:"outside"})).status,409);
});

test("Previous monthly cup remains after rollover; new season starts empty",async()=>{
 const {env,db}=makeApp();
 seedStudent(db,"cup","Cup","بغداد");
 db.seed("season_2020-12","cup",{name:"Cup",correct:60});
 const view=s=>call(worker,env,"student","GET","/api/quiz/monthly-leaderboard?metric=correct"+s,null,{code:"cup"});
 assert.equal((await view("&month=2020-12")).json.cup,1);
 assert.equal((await view("")).json.myRank,0);
 assert.equal((await view("&month=2020-12")).json.myScore,60);
});
test("Friend request cancellation, mutual consent for hours, and bilateral removal",async()=>{
 const {env,db}=makeApp();
 for(const c of ["fa","fb"])seedStudent(db,c,c,"بغداد");
 const post=(code,path,body)=>call(worker,env,"student","POST","/api/"+path,body,{code});
 assert.equal((await post("fa","friends/request",{code:"fb"})).status,200);
 assert.equal((await post("fb","friends/cancel",{code:"fa"})).status,404);
 assert.equal((await post("fa","friends/cancel",{code:"fb"})).status,200);
 assert.equal((await post("fb","friends/respond",{fromCode:"fa"})).status,404);
 assert.equal((await post("fa","study/friend",{code:"fb"})).status,403);
 await post("fa","friends/request",{code:"fb"});
 assert.equal((await post("fb","friends/respond",{fromCode:"fa"})).status,200);
 assert.equal((await post("fa","study/friend",{code:"fb"})).status,200);
 assert.equal((await post("fa","friends/remove",{code:"fb"})).status,200);
 assert.deepEqual(db.store.get("frnd/fb").list,[]);
 assert.deepEqual(db.store.get("frnd/fa").list,[]);
});
test("Occupied province can reclaim in a later slot by defending",async t=>{
 let now=Math.floor(Date.now()/10800000)*10800000+1000;t.mock.method(Date,"now",()=>now);
 const {env,db}=makeApp();seedStudent(db,"home","Home","بغداد");
 const go=(path,body)=>call(worker,env,"student",body?"POST":"GET","/api/conquest/"+path,body,{code:"home"});
 await go("map");
 db.seed("conquest","iraq_map",{territories:{"بغداد":{controllerProv:"كركوك"}},activeInvasions:[],history:[]});
 const launch=await go("launch",{targetProv:"بغداد",notify:false});
 assert.equal(launch.status,200);
 const battle=db.store.get("conquest/iraq_map").activeInvasions[0];
 const q=battle.qs.find(x=>x.type==="mcq");
 const fight=await go("fight",{invasionId:battle.id,answers:{[q.id]:q.ans}});
 assert.equal(fight.json.side,"defender");now+=1800000;
 assert.equal((await go("map")).json.conquest.territories.find(x=>x.prov==="بغداد").controllerProv,"بغداد");
});
test("Blitz correct then incorrect keep one fixed deadline and net zero",async()=>{
 const {env,db}=makeApp();seedStudent(db,"fast","Fast","بغداد");
 const play=(path,body)=>call(worker,env,"student","POST","/api/blitz/"+path,body,{code:"fast"});
 const start=await play("start",{}),sessionId=start.json.sessionId;
 const session=db.store.get("blitz/"+sessionId);
 const [x,y]=session.qs;
 const good=await play("answer",{sessionId,questionId:x.id,answer:x.type==="written"?x.modelAnswer:x.ans});
 assert.equal(good.json.score,5);
 const wrong=await play("answer",{sessionId,questionId:y.id,answer:""});
 assert.equal(wrong.json.score,0);
 assert.equal(db.store.get("blitz/"+sessionId).endsAt,start.json.endsAt);
});

test("Simultaneous raid hits are accumulated and solved questions are per player",async()=>{
  const worker=await loadWorker();
  const {env,db}=makeApp();
  for(const id of ["left","right"])seedStudent(db,id,id,"نينوى");
  db.seed("raid","r",{id:"r",status:"active",bossHp:1000,bossMaxHp:1000,attackers:[],qs:[
    {id:"a",type:"mcq",t:"س",opts:["أ","ب"],ans:0,pts:10},
    {id:"b",type:"mcq",t:"ص",opts:["أ","ب"],ans:0,pts:10}
  ]});
  const hit=(code,questionId)=>call(worker,env,"student","POST","/api/raid/attack",{raidId:"r",questionId,answer:0},{code});
  const [a,b]=await Promise.all([hit("left","a"),hit("right","b")]);
  assert.equal(a.status,200);assert.equal(b.status,200);
  const after=await hit("left","a");
  assert.equal(after.json.raid.bossHp,1000-a.json.damage-b.json.damage);
  assert.deepEqual(after.json.raid.questions.map(q=>q.solved),[true,false]);
});
