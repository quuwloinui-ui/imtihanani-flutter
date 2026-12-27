  if (A.r === "student") {
    const social = /^\/api\/(?:friends?|study-rooms?|tribes?|clans?|tournament|challenge)(?:\/|$)/.test(p);
    if (social && (/(?:^|\/)(?:chat|messages?|send)(?:\/|$)/.test(p) ||
        ["message","messages","text","chat","content","note","comment","caption","t"].some(k => k in body))) {
      return bad("المراسلة الحرة بين الطلاب غير متاحة",403);
    }
    if (p === "/api/challenge/create" || p === "/api/challenge/random") {
      if (Array.isArray(body.qs) && body.qs.length && !(await curriculumChallenge(env,req,body))) {
        return bad("اختر أسئلة من بنك المنهج",400);
      }
      delete body.prov;
    }
    if (p === "/api/tournament/register" && body.teamName && !teamLabel(String(body.teamName).trim())) {
      return bad("اختر اسماً من القائمة",400);
    }
  }
