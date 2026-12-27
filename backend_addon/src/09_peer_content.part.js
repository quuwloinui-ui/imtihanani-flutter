function teamLabel(value) {
  return /^(?:(?:صقور|أبطال|نسور|أسود|أطباء|نجوم) (?:الرافدين|العراق|بغداد|كركوك|البصرة|نينوى|الأنبار|النجف|كربلاء|واسط|بابل|ديالى|ذي قار|المثنى|القادسية|ميسان|صلاح الدين|دهوك|أربيل|السليمانية|حلبجة)|فريق [0-9]{1,3})$/.test(value);
}

// Reconstruct peer challenges from packaged curriculum, never forward a submitted message.
async function curriculumChallenge(env, req, body) {
  if (!body.qs.length || body.qs.length > 30) return false;
  const index = await curriculumIndex(env,req);
  return rebuildChallenge(index,body);
}
async function curriculumIndex(env,req){
  return memo("peer-curriculum-v1", 600000, async () => {
    const asset = new URL("/assets/assets/data/ministerial_questions_2027.json", req.url);
    const res = await env.ASSETS.fetch(new Request(asset));
    if (!res.ok) throw new Error("Missing question bank");
    const rows = await res.json();
    const byText = new Map(), bySubject = new Map();
    let id=0;
    for (const row of rows) {
      id++;
      const subject = row.subject, question = row.question.trim(), answer = row.answer.trim();
      const option = answer.replace(/\s+/g," ");
      if(row.needsEducationalReview||!option||option.length>95||question.length>180||option.split(/\s+/).length>16)continue;
      const short=option;
      const group=JSON.stringify([subject,row.chapter,row.topic]);
      if (!bySubject.has(group)) bySubject.set(group,new Set());
      bySubject.get(group).add(short);
      const key=subject+"\n"+question;
      if(byText.has(key)&&(byText.get(key)?.group!==group||byText.get(key)?.short!==short)){byText.set(key,null);continue;}
      byText.set(key,{id,subject,ch:row.chapter,topic:row.topic,question,answer,short,group});
    }
    return {byText,bySubject};
  });
}
function rebuildChallenge(index,body){
  const subject = body.subject;

  const result = [];
  for (const raw of body.qs) {
    if (!raw || typeof raw.t !== "string") return false;
    const type = raw.type;
    if (!["mcq","tf","fill","written"].includes(type)) return false;
    const separator = "\n\nالإجابة المقترحة: ";
    const text = type === "tf" ? raw.t.split(separator)[0] : raw.t;
    const row = index.byText.get(subject+"\n"+text.trim());
    if (!row) return false;
    const choices=index.bySubject.get(row.group);
    let t = row.question, opts = [], ans = 0;
    if (type === "mcq") {
      const other = Array.isArray(raw.opts) ? raw.opts.filter(o => choices.has(o) && o !== row.short) : [];
      const alternatives = new Set(other);
      for (const o of choices) {
        if (alternatives.size >= 3) break;
        if (o !== row.short) alternatives.add(o);
      }
      if(alternatives.size<3)return false;
      opts = [...alternatives].slice(0,3);
      ans = Number.isInteger(raw.ans) && raw.ans >= 0 && raw.ans <= opts.length ? raw.ans : 0;
      opts.splice(ans,0,row.short);
    } else if (type === "tf") {
      const proposed = raw.t.split(separator)[1];
      if(!choices.has(proposed))return false;
      const shown=proposed;
      t += separator + shown;
      ans = shown === row.short ? 0 : 1;
      opts = ["صح","خطأ"];
    }
    result.push({type,t,opts,ans,modelAnswer:row.answer,exp:row.answer,pts:10});
  }
  body.qs = result;
  body.quizId = "custom_" + subject;
  body.quizTitle = "تحدي " + subject;
  return true;
}

// Only complete answers from the same chapter and topic can be used as distractors.
async function curriculumPool(env,req,subject,chapter=""){
  if(!env.ASSETS)return [];
  let index;
  try{index=await curriculumIndex(env,req);}catch(_){return [];}
  const out=[];
  for(const row of shuffleIds(Array.from(index.byText.values()))){
    if(!row||!row.topic||!row.ch||(subject&&subject!=="شامل وزاري"&&row.subject!==subject)||
      (chapter&&chapter!=="كل الفصول"&&!row.ch.includes(chapter)))continue;
    const a=row.short, key=normArSimple(a);
    const wrong=Array.from(index.bySubject.get(row.group)).filter(/** @param {string} x */x=>
      normArSimple(x)!==key&&/[ء-ي]/.test(a)===/[ء-ي]/.test(x)&&/[0-9٠-٩]/.test(a)===/[0-9٠-٩]/.test(x)&&
      Math.max(a.length,x.length)<=3*Math.min(a.length,x.length));
    if(!wrong.length)continue;
    const near=shuffleIds(wrong).sort((x,y)=>Math.abs(x.length-a.length)-Math.abs(y.length-a.length));
    const info={id:"min_"+row.id,subject:row.subject,ch:row.ch,topic:row.topic,exp:a};
    if(near.length>=3&&Math.random()<0.75){
      const opts=shuffleIds([a,...near.slice(0,3)]);
      out.push({...info,t:row.question,type:"mcq",opts,ans:opts.indexOf(a)});
    }else{
      const ans=Math.random()<0.5?1:0;
      out.push({...info,t:row.question+"\n\nالإجابة المقترحة: "+(ans?near[0]:a),type:"tf",opts:["صح","خطأ"],ans});
    }
    if(out.length>=60)break;
  }
  return out;
}
