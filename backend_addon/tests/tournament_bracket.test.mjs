import test from "node:test";
import assert from "node:assert/strict";
import { makeApp, loadWorker, call } from "./harness.mjs";

const worker = await loadWorker();
function answersFor(db,id,n=2,correct=true){
 const qs=db.store.get("trn/"+id).qs.filter(q=>q.type==="mcq").slice(0,n);
 assert.equal(qs.length,n);
 return Object.fromEntries(qs.map(q=>[q.id,correct?q.ans:(q.ans+1)%q.opts.length]));
}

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

test("Tournament Bracket: الأطوار (ثنائي/رباعي) + تحكم المدير بتوقيت كل دور + شطب الفرق المقصاة حتى النهائي", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "s1", "أحمد كركوك", "كركوك", "الطب");
  seedStudent(db, "s2", "علي كركوك", "كركوك", "الطب");
  seedStudent(db, "s3", "نور بغداد", "بغداد", "الهندسة");
  seedStudent(db, "s4", "سارة بغداد", "بغداد", "الهندسة");

  // 1) المالك ينشئ بطولة ثنائية (Duo)
  const createRes = await call(worker, env, "owner", "POST", "/api/tournament/create", {
    title: "بطولة النخبة الوزارية",
    subject: "الفيزياء والكيمياء",
    mode: "duo",
    maxTeams: 8,
  });
  assert.equal(createRes.status, 200);
  const trnId = createRes.json.tournament.id;
  assert.equal(createRes.json.tournament.mode, "duo");
  assert.equal(createRes.json.tournament.teamSize, 2);

  // 2) الطالب لا يستطيع تحديد توقيت الأدوار (403)
  const deniedSched = await call(worker, env, "student", "POST", "/api/tournament/schedule-stage", {
    tournamentId: trnId,
    stage: "groups",
  }, { code: "s1" });
  assert.equal(deniedSched.status, 403);

  // 3) تسجيل الفريق الأول (أحمد + علي بكود الفريق)
  const r1 = await call(worker, env, "student", "POST", "/api/tournament/register", {
    tournamentId: trnId,
    teamName: "صقور كركوك",
  }, { code: "s1" });
  assert.equal(r1.status, 200);
  const teamCode1 = r1.json.tournament.myTeam.code;
  assert.ok(teamCode1);

  const r2 = await call(worker, env, "student", "POST", "/api/tournament/register", {
    tournamentId: trnId,
    teamCode: teamCode1,
  }, { code: "s2" });
  assert.equal(r2.status, 200);
  assert.equal(r2.json.tournament.myTeam.members.length, 2);

  // 4) تسجيل الفريق الثاني (نور + سارة)
  const r3 = await call(worker, env, "student", "POST", "/api/tournament/register", {
    tournamentId: trnId,
    teamName: "أبطال بغداد",
  }, { code: "s3" });
  assert.equal(r3.status, 200);
  const teamCode2 = r3.json.tournament.myTeam.code;
  await call(worker, env, "student", "POST", "/api/tournament/register", {
    tournamentId: trnId,
    teamCode: teamCode2,
  }, { code: "s4" });

  // 5) المالك يبدأ دور المجموعات
  const grpSched = await call(worker, env, "owner", "POST", "/api/tournament/schedule-stage", {
    tournamentId: trnId,
    stage: "groups",
    durationMins: 25,
    notify: false,
  });
  assert.equal(grpSched.status, 200);
  assert.equal(grpSched.json.tournament.stage, "groups");
  assert.equal(grpSched.json.tournament.stageSchedule.groups.durationMins, 25);
  assert.ok(grpSched.json.tournament.groups.length >= 2);

  // 6) المدير يحدد توقيت ربع النهائي ثم يُسلّم الفريقان وتُشطب الفرقة الخاسرة
  const finSched = await call(worker, env, "owner", "POST", "/api/tournament/schedule-stage", {
    tournamentId: trnId,
    stage: "quarter",
    durationMins: 15,
    notify: false,
  });
  assert.equal(finSched.status, 200);
  assert.equal(finSched.json.tournament.bracket.quarter.length, 4);

  // صقور كركوك يجيبون صح على أول سؤالين (200 نقطة) بدون علي (الغائب)
  const sub1 = await call(worker, env, "student", "POST", "/api/tournament/submit-match", {
    tournamentId: trnId,
    answers: answersFor(db,trnId),
  }, { code: "s1" });
  assert.equal(sub1.status, 200);
  assert.equal(sub1.json.score, 200);
  assert.deepEqual(sub1.json.absentMembers, ["علي كركوك"]);

  // أبطال بغداد يجيبون خطأ (0 نقطة) -> يُشطبون وتظهر defeatedBy
  const sub2 = await call(worker, env, "student", "POST", "/api/tournament/submit-match", {
    tournamentId: trnId,
    answers: answersFor(db,trnId,2,false),
  }, { code: "s3" });
  assert.equal(sub2.status, 200);
  assert.equal(sub2.json.tournament.myTeam.eliminated, true);
  assert.equal(sub2.json.tournament.myTeam.defeatedBy, "صقور كركوك");
});

test("Tournament Pro: بدء المالك الحصري، القائد والاستعداد، توسيع الشجرة، إدارة الأعضاء، الإقصاء العشوائي، والمشاهدة مع التشجيع", async () => {
  const { env, db } = makeApp();
  for (let i = 1; i <= 12; i++) {
    seedStudent(db, `p${i}`, `طالب ${i}`, "بغداد", "الطب");
  }
  seedStudent(db, "spec1", "متفرج مباشر", "البصرة", "الهندسة");

  // 1) إنشاء بطولة بسعة موسّعة (32 فريق)
  const createRes = await call(worker, env, "owner", "POST", "/api/tournament/create", {
    title: "كأس العراق الموسّع",
    mode: "duo",
    maxTeams: 32,
  });
  assert.equal(createRes.status, 200);
  assert.equal(createRes.json.tournament.maxTeams, 32);
  assert.equal(createRes.json.tournament.questionsPerRound, 15);
  const trnId = createRes.json.tournament.id;

  // 2) تسجيل 10 فرق (باستخدام 10 طلاب + قائد + عضو)
  const r1 = await call(worker, env, "student", "POST", "/api/tournament/register", {
    tournamentId: trnId,
    teamName: "نسور الرافدين",
  }, { code: "p1" });
  assert.equal(r1.status, 200);
  assert.equal(r1.json.tournament.myTeam.isCaptain, true);
  const team1Code = r1.json.tournament.myTeam.code;
  const team1Id = r1.json.tournament.myTeam.id;

  // انضمام p2 كعضو (ليس قائد)
  const r2 = await call(worker, env, "student", "POST", "/api/tournament/register", {
    tournamentId: trnId,
    teamCode: team1Code,
  }, { code: "p2" });
  assert.equal(r2.json.tournament.myTeam.isCaptain, false);

  // العضو غير القائد لا يستطيع تغيير اسم الفريق (403)
  const renameDenied = await call(worker, env, "student", "POST", "/api/tournament/rename-team", {
    tournamentId: trnId,
    teamName: "اسم مرفوض",
  }, { code: "p2" });
  assert.equal(renameDenied.status, 403);

  // القائد يغير اسم الفريق (200)
  const renameOk = await call(worker, env, "student", "POST", "/api/tournament/rename-team", {
    tournamentId: trnId,
    teamName: "أسود بغداد",
  }, { code: "p1" });
  assert.equal(renameOk.status, 200);
  assert.equal(renameOk.json.tournament.myTeam.name, "أسود بغداد");

  // الاستعداد قبل البدء
  const ready1 = await call(worker, env, "student", "POST", "/api/tournament/ready", {
    tournamentId: trnId,
    ready: true,
  }, { code: "p1" });
  assert.equal(ready1.status, 200);
  assert.equal(ready1.json.tournament.myTeam.readyCount, 1);

  // تسجيل فرق أخرى لتوسيع الشجرة
  for (let i = 3; i <= 10; i++) {
    await call(worker, env, "student", "POST", "/api/tournament/register", {
      tournamentId: trnId,
      teamName: `فريق ${i}`,
    }, { code: `p${i}` });
  }

  // 3) المدير (admin) لا يستطيع بدء البطولة (حصري للمالك فقط -> 403)
  const adminStart = await call(worker, env, "admin", "POST", "/api/tournament/start", {
    tournamentId: trnId,
    stage: "groups",
  });
  assert.equal(adminStart.status, 403);

  // 4) المالك يبدأ البطولة (200)
  const ownerStart = await call(worker, env, "owner", "POST", "/api/tournament/start", {
    tournamentId: trnId,
    stage: "groups",
    durationMins: 20,
    notify: false,
  });
  assert.equal(ownerStart.status, 200);
  assert.equal(ownerStart.json.started, true);
  assert.equal(ownerStart.json.tournament.stage, "groups");
  assert.equal(ownerStart.json.tournament.allTeams.length, 9);

  // 5) المدير يضيف عضو جديد (p11) ويزيل عضواً أثناء دور المجموعات
  const addMem = await call(worker, env, "admin", "POST", "/api/tournament/manage-members", {
    tournamentId: trnId,
    action: "add",
    studentCode: "p11",
  });
  assert.equal(addMem.status, 200);
  assert.equal(addMem.json.tournament.teamCount, 10);

  const remMem = await call(worker, env, "admin", "POST", "/api/tournament/manage-members", {
    tournamentId: trnId,
    action: "remove",
    studentCode: "p11",
  });
  assert.equal(remMem.status, 200);
  assert.equal(remMem.json.tournament.teamCount, 9);

  // 6) بعد المجموعات، المدير يحدد وقت دور الـ 16 (round16) للشجرة الموسّعة
  const r16Sched = await call(worker, env, "admin", "POST", "/api/tournament/schedule-stage", {
    tournamentId: trnId,
    stage: "round16",
    durationMins: 15,
    notify: false,
  });
  assert.equal(r16Sched.status, 200);
  assert.equal(r16Sched.json.tournament.bracket.round16.length, 8);

  // 7) المتفرج يدخل للمشاهدة المباشرة ويشجع فريقاً
  const spectateView = await call(worker, env, "student", "GET", `/api/tournament/active?id=${trnId}`, null, { code: "spec1" });
  assert.equal(spectateView.status, 200);
  assert.equal(spectateView.json.tournament.canSpectate, true);
  assert.equal(spectateView.json.tournament.isSpectator, true);

  const cheerRes = await call(worker, env, "student", "POST", "/api/tournament/cheer", {
    tournamentId: trnId,
    teamId: team1Id,
  }, { code: "spec1" });
  assert.equal(cheerRes.status, 200);
  assert.equal(cheerRes.json.cheers, 1);

  // 8) إقصاء عشوائي لفريق وشطبه من الشجرة
  const elimRand = await call(worker, env, "owner", "POST", "/api/tournament/eliminate-team", {
    tournamentId: trnId,
    random: true,
    reason: "إقصاء عشوائي",
  });
  assert.equal(elimRand.status, 200);
  assert.ok(elimRand.json.eliminatedTeamId);
  const elimTeam = elimRand.json.tournament.allTeams.find((t) => t.id === elimRand.json.eliminatedTeamId);
  assert.equal(elimTeam.eliminated, true);
});

test("Tournament Extras: بطاقة الإنقاذ، التبديل الاحتياطي، نجم الجولة، والملخص التلقائي", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "u1", "قائد كركوك", "كركوك", "الطب");
  seedStudent(db, "u2", "عضو غائب", "كركوك", "الطب");
  seedStudent(db, "u3", "لاعب احتياطي", "كركوك", "الطب");
  seedStudent(db, "u4", "خصم بغداد", "بغداد", "الهندسة");

  const cRes = await call(worker, env, "owner", "POST", "/api/tournament/create", {
    title: "بطولة الأبطال",
    mode: "duo",
    maxTeams: 8,
  });
  const trnId = cRes.json.tournament.id;

  const r1 = await call(worker, env, "student", "POST", "/api/tournament/register", {
    tournamentId: trnId,
    teamName: "نسور كركوك",
  }, { code: "u1" });
  const t1Code = r1.json.tournament.myTeam.code;
  await call(worker, env, "student", "POST", "/api/tournament/register", {
    tournamentId: trnId,
    teamCode: t1Code,
  }, { code: "u2" });

  await call(worker, env, "student", "POST", "/api/tournament/register", {
    tournamentId: trnId,
    teamName: "صقور بغداد",
  }, { code: "u4" });

  // القائد يستبدل العضو الغائب باللاعب الاحتياطي
  const subRes = await call(worker, env, "student", "POST", "/api/tournament/substitute", {
    tournamentId: trnId,
    studentCode: "u3",
    replaceCode: "u2",
  }, { code: "u1" });
  assert.equal(subRes.status, 200);
  assert.equal(subRes.json.substituted, true);
  assert.ok(subRes.json.tournament.myTeam.members.some((m) => m.name === "لاعب احتياطي"));

  // بدء المجموعات ثم النهائي مباشرة
  await call(worker, env, "owner", "POST", "/api/tournament/start", {
    tournamentId: trnId,
    stage: "groups",
    notify: false,
  });
  await call(worker, env, "owner", "POST", "/api/tournament/schedule-stage", {
    tournamentId: trnId,
    stage: "final",
    notify: false,
  });

  // تسليم النهائي: نسور كركوك يفوزون (200) وصقور بغداد يخسرون (0)
  const s1 = await call(worker, env, "student", "POST", "/api/tournament/submit-match", {
    tournamentId: trnId,
    answers: answersFor(db,trnId),
  }, { code: "u1" });
  assert.equal(s1.status, 200);
  assert.equal(s1.json.tournament.roundMvps.final.score, 200);

  const s2 = await call(worker, env, "student", "POST", "/api/tournament/submit-match", {
    tournamentId: trnId,
    answers: answersFor(db,trnId,2,false),
  }, { code: "u4" });
  assert.equal(s2.status, 200);
  assert.equal(s2.json.tournament.stage, "finished");
  assert.ok(s2.json.tournament.summary);
  assert.equal(s2.json.tournament.summary.champion.name, "نسور كركوك");
  assert.equal(s2.json.tournament.summary.runnerUp.name, "صقور بغداد");
  assert.ok(s2.json.tournament.victoryCard);
  assert.equal(s2.json.tournament.victoryCard.isChampion, true);
  assert.equal(s2.json.tournament.victoryCard.winsCount, 1);
  assert.ok(s2.json.tournament.victoryCard.shareText.includes("نسور كركوك"));

  // بطاقة الإنقاذ تعيد الفريق الخاسر
  const wcRes = await call(worker, env, "owner", "POST", "/api/tournament/wildcard", {
    tournamentId: trnId,
  });
  assert.equal(wcRes.status, 200);
  assert.equal(wcRes.json.revivedTeamName, "صقور بغداد");
});

test("Tournament Governorate Battle: تصفيات كل محافظة ثم تأهل الأفضل + قرعة النظام على مستوى العراق", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "k1", "بطل كركوك 1", "كركوك", "الطب");
  seedStudent(db, "k2", "فريق كركوك 2", "كركوك", "الهندسة");
  seedStudent(db, "b1", "بطل بغداد 1", "بغداد", "الطب");
  seedStudent(db, "b2", "فريق بغداد 2", "بغداد", "الهندسة");

  // إنشاء بطولة بنظام باتل المحافظات (يتأهل أفضل 1 فريق من كل محافظة)
  const createRes = await call(worker, env, "owner", "POST", "/api/tournament/create", {
    title: "كأس محافظات العراق",
    mode: "solo",
    scope: "governorate",
    qualifiersPerGov: 1,
    maxTeams: 32,
  });
  assert.equal(createRes.status, 200);
  assert.equal(createRes.json.tournament.scope, "governorate");
  assert.equal(createRes.json.tournament.qualifiersPerGov, 1);
  const trnId = createRes.json.tournament.id;

  // تسجيل فريقين من كركوك وفريقين من بغداد
  await call(worker, env, "student", "POST", "/api/tournament/register", { tournamentId: trnId, prov: "كركوك" }, { code: "k1" });
  await call(worker, env, "student", "POST", "/api/tournament/register", { tournamentId: trnId, prov: "كركوك" }, { code: "k2" });
  await call(worker, env, "student", "POST", "/api/tournament/register", { tournamentId: trnId, prov: "بغداد" }, { code: "b1" });
  await call(worker, env, "student", "POST", "/api/tournament/register", { tournamentId: trnId, prov: "بغداد" }, { code: "b2" });

  // المالك يبدأ تصفيات المحافظات -> مجموعتان: تصفيات محافظة كركوك و تصفيات محافظة بغداد
  const startRes = await call(worker, env, "owner", "POST", "/api/tournament/start", {
    tournamentId: trnId,
    stage: "groups",
    notify: false,
  });
  assert.equal(startRes.status, 200);
  assert.equal(startRes.json.tournament.groups.length, 2);
  assert.ok(startRes.json.tournament.groups.some((g) => g.name.includes("كركوك")));
  assert.ok(startRes.json.tournament.groups.some((g) => g.name.includes("بغداد")));

  // k1 و b1 يحققان نقاطاً أعلى في محافظتيهما
  await call(worker, env, "student", "POST", "/api/tournament/submit-match", {
    tournamentId: trnId,
    answers: answersFor(db,trnId),
  }, { code: "k1" });
  await call(worker, env, "student", "POST", "/api/tournament/submit-match", {
    tournamentId: trnId,
    answers: answersFor(db,trnId,1),
  }, { code: "b1" });

  // المدير يجري قرعة نهائيات العراق -> يتأهل k1 و b1 فقط ويُشطب الباقون وتُسجّل القرعة
  const drawRes = await call(worker, env, "admin", "POST", "/api/tournament/gov-draw", {
    tournamentId: trnId,
    notify: false,
  });
  assert.equal(drawRes.status, 200);
  assert.equal(drawRes.json.drawn, true);
  assert.equal(drawRes.json.nextStage, "final");
  assert.equal(drawRes.json.tournament.drawDone, true);
  assert.equal(drawRes.json.tournament.drawLog.length, 1);
  assert.equal(drawRes.json.tournament.aliveTeamCount, 2);
});

test("Tournament Trap: اختيار سؤال فخ من المنهج حصرياً وإرساله للخصم", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "t1", "لاعب أول", "كركوك", "الطب");
  seedStudent(db, "t2", "لاعب ثانٍ", "بغداد", "الهندسة");

  const cRes = await call(worker, env, "owner", "POST", "/api/tournament/create", {
    title: "بطولة الفخاخ المنهجية",
    mode: "solo",
    maxTeams: 8,
  });
  const trnId = cRes.json.tournament.id;

  await call(worker, env, "student", "POST", "/api/tournament/register", { tournamentId: trnId }, { code: "t1" });
  await call(worker, env, "student", "POST", "/api/tournament/register", { tournamentId: trnId }, { code: "t2" });

  await call(worker, env, "owner", "POST", "/api/tournament/start", { tournamentId: trnId, stage: "groups", notify: false });
  await call(worker, env, "owner", "POST", "/api/tournament/schedule-stage", { tournamentId: trnId, stage: "final", notify: false });

  // جلب مرشحي المنهج (بدون تسريب الإجابة)
  const candRes = await call(worker, env, "student", "GET", `/api/tournament/trap-candidates?tournamentId=${trnId}`, null, { code: "t1" });
  assert.equal(candRes.status, 200);
  assert.ok(candRes.json.candidates.length > 0);
  assert.equal(candRes.json.candidates[0].ans, undefined);

  // رفض أي سؤال خارج المنهج (400)
  const badTrap = await call(worker, env, "student", "POST", "/api/tournament/set-trap", {
    tournamentId: trnId,
    questionId: "custom_fake_q",
  }, { code: "t1" });
  assert.equal(badTrap.status, 400);

  // زرع سؤال فخ من المنهج للخصم t2
  const okTrap = await call(worker, env, "student", "POST", "/api/tournament/set-trap", {
    tournamentId: trnId,
    questionId: candRes.json.candidates[0].id,
  }, { code: "t1" });
  assert.equal(okTrap.status, 200);
  assert.equal(okTrap.json.trapSet, true);

  // الخصم t2 يرى سؤال الفخ ضمن أسئلته ويحصل على نقاطه عند الحل الصحيح
  const viewT2 = await call(worker, env, "student", "GET", `/api/tournament/active?id=${trnId}`, null, { code: "t2" });
  const trapQ = viewT2.json.tournament.questions.find((q) => q.isTrap === true);
  assert.ok(trapQ);
  assert.equal(trapQ.trapFrom, "لاعب أول");
});

test("Tournament Patterns: الصح والخطأ + الكيبورد (تعاريف وتعاليل فقط) بتوزيع عشوائي متساوٍ للطرفين", async () => {
  const { env, db } = makeApp();
  seedStudent(db, "m1", "متسابق أول", "كركوك", "الطب");
  seedStudent(db, "m2", "متسابق ثانٍ", "بغداد", "الهندسة");

  // إنشاء بطولة تعتمد على الأسئلة الافتراضية المتوازنة (تضم mcq + tf + تعاريف + تعاليل)
  const cRes = await call(worker, env, "owner", "POST", "/api/tournament/create", {
    title: "بطولة الأنماط المتوازنة",
    mode: "solo",
    questionsPerRound: 12,
    maxTeams: 8,
  });
  assert.equal(cRes.status, 200);
  const pat = cRes.json.tournament.patternSummary;
  assert.ok(pat.tf >= 1);
  assert.equal(pat.definition, pat.reason);
  assert.ok(pat.definition >= 1);
  const trnId = cRes.json.tournament.id;

  await call(worker, env, "student", "POST", "/api/tournament/register", { tournamentId: trnId }, { code: "m1" });
  await call(worker, env, "student", "POST", "/api/tournament/register", { tournamentId: trnId }, { code: "m2" });

  await call(worker, env, "owner", "POST", "/api/tournament/start", { tournamentId: trnId, stage: "groups", notify: false });
  await call(worker, env, "owner", "POST", "/api/tournament/schedule-stage", { tournamentId: trnId, stage: "final", notify: false });

  // كلا الطرفين يستلمان نفس العدد من التعاريف والتعاليل والصح والخطأ
  const v1 = await call(worker, env, "student", "GET", `/api/tournament/active?id=${trnId}`, null, { code: "m1" });
  const v2 = await call(worker, env, "student", "GET", `/api/tournament/active?id=${trnId}`, null, { code: "m2" });
  assert.equal(v1.json.tournament.questions.length, v2.json.tournament.questions.length);

  const qs1 = v1.json.tournament.questions;
  const defs1 = qs1.filter((q) => q.type === "written" && q.kind === "definition");
  const rsns1 = qs1.filter((q) => q.type === "written" && q.kind === "reason");
  assert.equal(defs1.length, rsns1.length);

  // إجابة m1 على سؤال تعريف بالكيبورد + سؤال صح وخطأ
  const answers = {};
  for (const q of qs1) {
    if (q.id === "ry_w_def_1") answers[q.id] = "النسبة بين سعة المتسعة بوجود العازل إلى سعتها بوجود الفراغ";
    else if (q.id === "ry_tf_2") answers[q.id] = 0;
  }
  const sub1 = await call(worker, env, "student", "POST", "/api/tournament/submit-match", {
    tournamentId: trnId,
    answers,
  }, { code: "m1" });
  assert.equal(sub1.status, 200);
  assert.ok(sub1.json.score >= 100);

  // التحقق من رفض الأسئلة الكتابية التي ليست تعريفاً ولا تعليلاً
  const badCreate = await call(worker, env, "owner", "POST", "/api/tournament/create", {
    title: "اختبار تصفية الكيبورد",
    mode: "solo",
    qs: [
      { id: "w_bad", type: "written", t: "احسب قيمة التيار في الدائرة", modelAnswer: "5 أمبير" },
      { id: "q1", type: "tf", t: "الماء مركب قطبي", ans: 0 },
      { id: "q2", type: "mcq", t: "وحدة التيار", opts: ["أمبير", "فولت"], ans: 0 },
    ],
  });
  assert.equal(badCreate.status, 200);
  assert.equal(badCreate.json.tournament.patternSummary.definition, 0);
  assert.equal(badCreate.json.tournament.patternSummary.reason, 0);

  // التحقق من استبعاد التعاريف والتعاليل التي تتجاوز 3 أسطر
  const longCreate = await call(worker, env, "owner", "POST", "/api/tournament/create", {
    title: "اختبار حد 3 أسطر",
    mode: "solo",
    qs: [
      { id: "w_long_def", type: "written", kind: "definition", t: "عرّف الظاهرة:", modelAnswer: "سطر 1\nسطر 2\nسطر 3\nسطر 4" },
      { id: "w_long_rsn", type: "written", kind: "reason", t: "علل ما يأتي:", modelAnswer: "أ".repeat(190) },
      { id: "w_ok_def", type: "written", kind: "definition", t: "عرّف السعة:", modelAnswer: "نسبة الشحنة إلى فرق الجهد" },
      { id: "q_tf", type: "tf", t: "الماء مركب قطبي", ans: 0 },
    ],
  });
  assert.equal(longCreate.status, 200);
  assert.equal(longCreate.json.tournament.patternSummary.definition, 1);
  assert.equal(longCreate.json.tournament.patternSummary.reason, 0);
});
