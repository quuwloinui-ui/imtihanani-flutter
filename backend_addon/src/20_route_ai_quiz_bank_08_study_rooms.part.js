// ═════════ غرفة الدراسة أونلاين (عداد وإحصائيات فقط + حتى 9 أصدقاء + 1v1 عشوائي + الفائز من يخرج أخيراً) ═════════
if (p === "/api/study-rooms" && req.method === "GET") {
  const myCode=A.c.toLowerCase();
  const cursor=url.searchParams.get("after")||"";
  if(cursor&&!/^[01]\d{15}_[a-zA-Z0-9_-]{1,160}$/.test(cursor))return bad("مؤشر غير صالح");
  const limit=Math.min(30,Math.max(1,Math.floor(Number(url.searchParams.get("limit"))||20)));
  const rows=await memo("srPage:"+myCode+":"+limit+":"+cursor,4000,()=>boundedQuery(env,"srm",{
    where:{fieldFilter:{field:{fieldPath:"memberCodes"},op:"ARRAY_CONTAINS",value:enc(myCode)}},
    orderBy:[{field:{fieldPath:"roomOrder"},direction:"DESCENDING"}],
    ...(cursor?{startAt:{values:[enc(cursor)],before:false}}:{})
  },limit+1));
  const mine=rows.slice(0,limit).filter(r=>r.members?.some(m=>sameCode(m.code,myCode)));
  const next=rows.length>limit?rows[limit-1].roomOrder:"";
  let wins = 0;
  let totalSec = 0;
  for (const r of mine) {
    if (String(r.winnerCode || "").toLowerCase() === myCode) wins++;
    const me = (r.members || []).find((m) => String(m.code || "").toLowerCase() === myCode);
    if (me && me.durationSec) totalSec += Number(me.durationSec || 0);
  }
  return J({
    rooms: mine.map(studyRoomView),next,
    stats: {
      totalRooms: mine.filter((r) => r.status === "finished").length,
      wins,
      totalMinutes: Math.round(totalSec / 60),
    },
  });
}

if (p === "/api/study-room/create" && req.method === "POST") {
  if (!ipRate("srmc|" + A.c, 15, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const title = "غرفة دراسة مركّزة";
  const rawCodes = Array.isArray(body.friendCodes) ? body.friendCodes : [];
  const myCode = String(A.c || "").toLowerCase();
  const uniqueCodes = [];
  for (const raw of rawCodes) {
    const c = String(raw || "").trim().toLowerCase();
    if (!c || c === myCode || uniqueCodes.includes(c)) continue;
    uniqueCodes.push(c);
    if (uniqueCodes.length >= 9) break; // المضيف + 9 أصدقاء = 10 كحد أقصى
  }
  if (!uniqueCodes.length) return bad("اختر صديقاً واحداً على الأقل (حتى 9 أصدقاء)");

  const now = Date.now();
  const members = [{
    code: A.c,
    name: A.n || A.c,
    role: "host",
    status: "active",
    joinedAt: now,
    leftAt: null,
    durationSec: 0,
  }];

  for (const fc of uniqueCodes) {
    const u = await fget(env, "usr", fc).catch(() => null);
    if (!u || u.role !== "student" || u.locked) return ipRate("miss|" + A.c, 20, 86400000) ? bad("الصديق غير موجود أو غير متاح: " + fc.toUpperCase(), 404) : bad("تجاوزت حد المحاولات الخاطئة اليوم", 429);
    members.push({
      code: u.code || fc,
      name: u.name || fc.toUpperCase(),
      role: "guest",
      status: "invited", // يتطلب موافقة قبل الدخول
      joinedAt: null,
      leftAt: null,
      durationSec: 0,
    });
  }

  const id = "sr_" + genCode();
  const room = {
    id,
    title,
    mode: "group",
    hostCode: A.c,
    hostName: A.n || A.c,
    status: "waiting",
    createdAt: now,
    startedAt: null,
    finishedAt: null,
    maxMembers: 10,
    winnerCode: "",
    winnerName: "",
    members,
  };
  Object.assign(room,roomIndex(room));
  await fset(env, "srm", id, room);
  invalidateStudy(room);
  return J({ room: studyRoomView(room) });
}

if (p === "/api/study-room/respond" && req.method === "POST") {
  const roomId = String(body.roomId || "").trim();
  const accept = body.accept === true;
  if (!roomId) return bad("معرف الغرفة مطلوب");
  const doc = await versionedDoc(env,"srm",roomId);
  const room = doc.value;
  if (!room) return bad("الغرفة غير موجودة", 404);
  if (room.status === "finished") return bad("انتهت هذه الغرفة", 400);

  const myCode = String(A.c || "").toLowerCase();
  const members = Array.isArray(room.members) ? room.members : [];
  const idx = members.findIndex((m) => String(m.code || "").toLowerCase() === myCode);
  if (idx < 0) return bad("أنت غير مدعو لهذه الغرفة", 403);
  if (members[idx].status !== "invited") return J({ room: studyRoomView(room) });

  const now = Date.now();
  if (accept) {
    const activeCount = members.filter((m) => m.status === "active").length;
    if (activeCount >= Math.min(10,Number(room.maxMembers || 10))) return bad("الغرفة ممتلئة", 400);
    members[idx].status = "active";
    members[idx].joinedAt = now;
    if (room.status === "waiting") {
      room.status = "active";
      room.startedAt = now;
      for (const m of members) {
        if (m.status === "active") m.joinedAt = now;
      }
    }
  } else {
    members[idx].status = "rejected";
    const remainingOpen = members.filter((m) => m.role === "guest" && (m.status === "invited" || m.status === "active"));
    if (room.status === "waiting" && remainingOpen.length === 0) {
      room.status = "finished";
      room.finishedAt = now;
    }
  }
  room.members = members;
  Object.assign(room,roomIndex(room));
  if (!await doc.save(room)) return bad("تغيّرت الغرفة، أعد المحاولة",409);
  invalidateStudy(room);
  return J({ room: studyRoomView(room) });
}

if (p === "/api/study-room/random" && req.method === "POST") {
  if (!ipRate("srmr|" + A.c, 20, 60000)) return bad("طلبات كثيرة، انتظر قليلاً", 429);
  const now=Date.now(),myCode=A.c.toLowerCase();
  const waiting=await availableRooms(env,now);
  const own=waiting.find(r=>sameCode(r.hostCode,myCode));
  if(own)return J({matched:false,room:studyRoomView(own)});
  for(const candidate of waiting.sort(()=>Math.random()-.5).slice(0,4)){
    const snap=await versionedDoc(env,"srm",candidate.id);
    const room=snap.value;
    if(!room||room.status!=="waiting"||room.mode!=="random1v1"||room.members.length!==1||
       room.availableUntil<=now||sameCode(room.hostCode,myCode))continue;
    room.members[0].joinedAt=now;
    room.members.push({code:A.c,name:A.n||A.c,role:"guest",status:"active",joinedAt:now,leftAt:null,durationSec:0});
    room.status="active";
    room.startedAt=now;
    Object.assign(room,roomIndex(room));
    if(await snap.save(room)){
      invalidateStudy(room);
      return J({matched:true,room:studyRoomView(room)});
    }
  }
    const id = "sr_" + genCode();
    const room = {
      id,
      title: "دراسة عشوائية 1v1",
      mode: "random1v1",
      hostCode: A.c,
      hostName: A.n || A.c,
      status: "waiting",
      createdAt: now,
      startedAt: null,
      finishedAt: null,
      maxMembers: 2,
      winnerCode: "",
      winnerName: "",
      members: [{
        code: A.c,
        name: A.n || A.c,
        role: "host",
        status: "active",
        joinedAt: now,
        leftAt: null,
        durationSec: 0,
      }],
    };
    Object.assign(room,roomIndex(room));
  await fset(env, "srm", id, room);
    invalidateStudy(room);
    return J({ matched: false, room: studyRoomView(room) });

}

if (p === "/api/study-room/status" && req.method === "GET") {
  const id = String(url.searchParams.get("id") || "").trim();
  if (!id) return bad("معرف الغرفة مطلوب");
  const room = await memo("sr:"+id,2200,()=>fget(env,"srm",id));
  if (!room) return bad("الغرفة غير موجودة", 404);
  const myCode = String(A.c || "").toLowerCase();
  const isMember = Array.isArray(room.members) && room.members.some((m) => String(m.code || "").toLowerCase() === myCode);
  if (!isMember && !MGR.includes(A.r)) return bad("غير مصرح", 403);
  return J({ room: studyRoomView(room) });
}

if (p === "/api/study-room/leave" && req.method === "POST") {
  const roomId = String(body.roomId || "").trim();
  if (!roomId) return bad("معرف الغرفة مطلوب");
  const doc = await versionedDoc(env,"srm",roomId);
  const room = doc.value;
  if (!room) return bad("الغرفة غير موجودة", 404);

  const now = Date.now();
  const myCode = String(A.c || "").toLowerCase();
  const members = Array.isArray(room.members) ? room.members : [];
  const me = members.find((m) => String(m.code || "").toLowerCase() === myCode);
  if (!me) return bad("لست عضواً في هذه الغرفة", 403);

  if (room.status === "waiting") {
    me.status = "left";
    me.leftAt = now;
    if (String(room.hostCode || "").toLowerCase() === myCode) {
      room.status = "finished";
      room.finishedAt = now;
    }
  } else if (room.status === "active" && me.status === "active") {
    me.status = "left";
    me.forfeited = true;
    me.leftAt = now;
    me.durationSec = Math.max(0, Math.floor((now - Number(me.joinedAt || room.startedAt || now)) / 1000));

    const remainingActive = members.filter((m) => m.status === "active");
    if (remainingActive.length === 1) {
      // آخر من يبقى في الغرفة (يخرج أخيراً) هو الفائز
      const last = remainingActive[0];
      last.durationSec = Math.max(me.durationSec + 1, Math.floor((now - Number(last.joinedAt || room.startedAt || now)) / 1000) + 1);
      last.leftAt = now;
      room.winnerCode = last.code;
      room.winnerName = last.name;
      room.status = "finished";
      room.finishedAt = now;
    } else if (remainingActive.length === 0) {
      room.winnerCode = "";
      room.winnerName = "";
      room.status = "finished";
      room.finishedAt = now;
    }
  }

  room.members = members;
  Object.assign(room,roomIndex(room));
  if (!await doc.save(room)) return bad("تغيّرت الغرفة، أعد المحاولة",409);
  invalidateStudy(room);
  return J({ room: studyRoomView(room) });
}


