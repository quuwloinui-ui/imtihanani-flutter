import test from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker, call } from "./harness.mjs";

const worker = await loadWorker();

function seedStudent(db, code, name, prov, dream) {
  db.seed("usr", code, {
    name,
    role: "student",
    prov,
    dream,
    sub: true,
    exp: Date.now() + 9e11,
    subEnd: Date.now() + 9e11,
    trialEnd: Date.now() + 9e11,
    locked: false,
  });
}

test("Battle Royale: الضيف ممنوع والطالب لا يرى الإجابة الصحيحة قبل التسليم", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "st1", "علي الكركوكي", "كركوك", "الطب");

  const gRes = await call(worker, env, "guest", "GET", "/api/royale/active");
  assert.equal(gRes.status, 403);

  const activeRes = await call(worker, env, "student", "GET", "/api/royale/active", undefined, { code: "st1" });
  assert.equal(activeRes.status, 200);
  assert.ok(activeRes.json.room.id);
  assert.equal(activeRes.json.room.maxPlayers, 100);
  assert.equal(activeRes.json.room.question, null);

  const nonMgrCreate = await call(worker, env, "student", "POST", "/api/royale/create", { title: "غير مصرح" }, { code: "st1" });
  assert.equal(nonMgrCreate.status, 403);
});

test("Battle Royale: انضمام طالبين، إقصاء المخطئ فوراً، وبقاء المصيب مع حرب المحافظات", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "st_kirkuk", "زينب كركوك", "كركوك", "الطب");
  seedStudent(db, "st_baghdad", "مصطفى بغداد", "بغداد", "الهندسة");

  const createRes = await call(worker, env, "owner", "POST", "/api/royale/create", {
    title: "معركة الفيزياء الكبرى",
    subject: "الفيزياء",
    maxPlayers: 100,
    roundSecs: 20,
    startsAt: Date.now() + 300,
    notify: false,
    qs: [
      {
        id: "q1",
        subject: "الفيزياء",
        ch: "الفصل الأول",
        t: "وحدة قياس السعة الكهربائية هي:",
        opts: ["الفاراد", "الأوم", "التسلا", "الواط"],
        ans: 0,
        exp: "تقاس السعة الكهربائية بوحدة الفاراد (F).",
      },
      {
        id: "q2",
        subject: "الفيزياء",
        ch: "الفصل الثاني",
        t: "وحدة قياس الفيض المغناطيسي هي:",
        opts: ["الويبر", "الأمبير", "الفولت", "الهرتز"],
        ans: 0,
        exp: "يقاس الفيض المغناطيسي بوحدة الويبر (Wb).",
      },
    ],
  });
  assert.equal(createRes.status, 200);
  const roomId = createRes.json.room.id;

  const j1 = await call(worker, env, "student", "POST", "/api/royale/join", { roomId }, { code: "st_kirkuk" });
  const j2 = await call(worker, env, "student", "POST", "/api/royale/join", { roomId }, { code: "st_baghdad" });
  assert.equal(j1.status, 200);
  assert.equal(j2.status, 200);
  assert.equal(j2.json.room.playerCount, 2);

  await new Promise((r) => setTimeout(r, 360));
  const statusRes = await call(worker, env, "student", "GET", `/api/royale/status?id=${roomId}`, undefined, { code: "st_kirkuk" });
  assert.equal(statusRes.status, 200);
  assert.equal(statusRes.json.room.status, "live");
  assert.equal(statusRes.json.room.roundIndex, 0);
  assert.ok(statusRes.json.room.question);
  assert.equal(statusRes.json.room.question.ans, undefined);
  assert.equal(statusRes.json.room.question.exp, undefined);

  const a1 = await call(worker, env, "student", "POST", "/api/royale/answer", { roomId, roundIndex: 0, selectedIndex: 0 }, { code: "st_kirkuk" });
  assert.equal(a1.status, 200);
  assert.equal(a1.json.correct, true);
  assert.equal(a1.json.eliminated, false);
  assert.ok(a1.json.pointsEarned >= 100);

  const a2 = await call(worker, env, "student", "POST", "/api/royale/answer", { roomId, roundIndex: 0, selectedIndex: 2 }, { code: "st_baghdad" });
  assert.equal(a2.status, 200);
  assert.equal(a2.json.correct, false);
  assert.equal(a2.json.eliminated, true);
  assert.equal(a2.json.correctAns, 0);
  assert.ok(a2.json.exp.includes("الفاراد"));
  assert.equal(a2.json.room.aliveCount, 1);

  const retry = await call(worker, env, "student", "POST", "/api/royale/answer", { roomId, roundIndex: 0, selectedIndex: 0 }, { code: "st_baghdad" });
  assert.equal(retry.status, 403);

  const lb = await call(worker, env, "student", "GET", `/api/royale/leaderboard?id=${roomId}`, undefined, { code: "st_kirkuk" });
  assert.equal(lb.status, 200);
  assert.equal(lb.json.topPlayers[0].name, "زينب كركوك");
  assert.equal(lb.json.topGovernorates[0].prov, "كركوك");
  assert.equal(lb.json.topGovernorates[0].survivors, 1);
});

test("Battle Royale: سعة 400-500 طالب + اختيار الفصل + قفل البطولة على الطالب حتى يفتحها المدير", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "s1", "طالب نينوى", "نينوى", "الهندسة");

  // المدير يجهز بطولة بسعة 400 طالب وفصل محدد وهي مقفولة (openNow: false)
  const created = await call(worker, env, "owner", "POST", "/api/royale/create", {
    title: "بطولة الفصل الأول الكبرى",
    subject: "الفيزياء",
    chapter: "الفصل الأول",
    maxPlayers: 400,
    openNow: false,
    qs: [
      { id: "q1", subject: "الفيزياء", ch: "الفصل الأول", t: "س1", opts: ["أ", "ب"], ans: 0, exp: "ش1" },
      { id: "q2", subject: "الفيزياء", ch: "الفصل الأول", t: "س2", opts: ["أ", "ب"], ans: 1, exp: "ش2" },
    ],
  });
  assert.equal(created.status, 200);
  const roomId = created.json.room.id;
  assert.equal(created.json.room.maxPlayers, 400);
  assert.equal(created.json.room.chapter, "الفصل الأول");
  assert.equal(created.json.room.status, "draft");
  assert.equal(created.json.room.lockedForStudents, true);

  // الطالب لا يستطيع الانضمام ولا فتحها ولا بدء جولة
  const joinLocked = await call(worker, env, "student", "POST", "/api/royale/join", { roomId }, { code: "s1" });
  assert.equal(joinLocked.status, 403);
  const stuOpen = await call(worker, env, "student", "POST", "/api/royale/open", { roomId }, { code: "s1" });
  assert.equal(stuOpen.status, 403);
  const stuStart = await call(worker, env, "student", "POST", "/api/royale/start-now", { roomId }, { code: "s1" });
  assert.equal(stuStart.status, 403);

  // المدير يفتح البطولة للطلاب ثم ينضم الطالب ويبدأها المدير
  const opened = await call(worker, env, "owner", "POST", "/api/royale/open", { roomId });
  assert.equal(opened.status, 200);
  assert.equal(opened.json.room.status, "lobby");
  assert.equal(opened.json.room.lockedForStudents, false);

  const joinOk = await call(worker, env, "student", "POST", "/api/royale/join", { roomId, prov: "نينوى" }, { code: "s1" });
  assert.equal(joinOk.status, 200);
  assert.equal(joinOk.json.joined, true);

  const started = await call(worker, env, "owner", "POST", "/api/royale/start-now", { roomId });
  assert.equal(started.status, 200);
  assert.equal(started.json.room.status, "live");
});

test("Simultaneous players can join and answer without losing a seat or resetting the battle",async()=>{
  const {env,db}=makeApp();
  const ids=["red","blue","green"];
  for(const id of ids) seedStudent(db,id,id,"بغداد","طب");
  const roomId="simultaneous";
  db.seed("royale",roomId,{id:roomId,status:"lobby",players:[],startsAt:Date.now()+120000,roundSecs:20,maxPlayers:10,
    qs:[{t:"س",type:"mcq",opts:["أ","ب"],ans:0},{t:"ص",type:"mcq",opts:["أ","ب"],ans:1}]});
  const send=(code,path,fields={})=>call(worker,env,"student","POST","/api/royale/"+path,{roomId,...fields},{code});
  for(const r of await Promise.all(ids.map(code=>send(code,"join"))))assert.equal(r.status,200);
  const started=await call(worker,env,"owner","POST","/api/royale/start-now",{roomId});
  assert.equal(started.json.room.playerCount,3);
  assert.equal((await send("red","answer",{selectedIndex:99,roundIndex:0})).status,400);
  for(const r of await Promise.all(ids.map(code=>send(code,"answer",{selectedIndex:0,roundIndex:0}))))assert.equal(r.status,200);
  for(const code of ids){
    const view=await call(worker,env,"student","GET","/api/royale/status?id="+roomId,undefined,{code});
    assert.ok(view.json.room.score>0);
  }
  assert.equal((await call(worker,env,"owner","POST","/api/royale/start-now",{roomId})).status,409);
});
