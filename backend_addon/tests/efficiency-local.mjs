// Run from backend_addon with Node 20+. Optional baseline: provide the previous
// local Worker module as the first argument. Only the in-memory adapter runs.
import { makeApp, call } from './harness.mjs';
import { pathToFileURL } from 'node:url';
import assert from 'node:assert/strict';

const baseline = !!process.argv[2];
const file = baseline ? pathToFileURL(process.argv[2]) : new URL('../_worker.js', import.meta.url);
const {db,env}=makeApp();
const now=Date.now(), samples=7;
const set=(col,id,data)=>db.seed(col,id,data);
const room='d_student1';
Object.assign(db.store.get('usr/student1'),{gids:['a'],grd:'grader1'});
set('gp','a',{name:'الفيزياء',graders:['grader1']});
for(let i=0;i<2000;i++) set('usr','p'+i,{role:'student',gids:[i%2?'b':'a']});
for(let i=0;i<10;i++)set('rmu','d_p'+i,{su:2,at:now});
set('rmu',room,{su:2,at:now});
for(let i=0;i<80;i++)set('exm','e'+i,{gids:[i%2?'b':'a'],start:now,mins:10,qs:[]});
for(let i=0;i<20;i++)set('sub','e'+i+'__student1',{exam:'e'+i,code:'student1',done:true});
for(let i=0;i<300;i++){
  set('royale','r'+i,{status:'finished',createdAt:now-i-10,finishedAt:now-100});
  set('chl','m'+i,{fromCode:i%2?'student1':'student2',toCode:i%2?'student2':'student1',at:now-i,status:'completed'});
}
set('royale','open',{status:'lobby',createdAt:now,startsAt:now+86400000,players:[]});
let reads, writes, transport;
globalThis.fetch=async (url,opt={})=>{
  assert.ok(['firestore.googleapis.com','oauth2.googleapis.com'].includes(new URL(url).hostname));
  await new Promise(ok=>setTimeout(ok,5));
  const res=await db.fake(url,opt);
  if(String(url).includes('firestore.googleapis.com')){
    transport++;
    if(opt.method==='GET')reads++;
    else if(/:(runQuery|batchGet)$/.test(url)){
      const list=await res.clone().json();
      reads+=Math.max(1,list.filter(x=>x.document||x.found||x.missing).length);
    } else if(res.ok)writes+=String(url).endsWith(':commit')?JSON.parse(opt.body).writes.length:1;
  }
  return res;
};
const run=async(label,run)=>{
  const timings=[];
  let result;
  for(let i=0;i<samples;i++){
    const worker=(await import(file.href+'?probe='+label+i)).default;
    reads=writes=transport=0;
    let requests=0;
    const get=async(path,role='student')=>{
      requests++;
      const res=await call(worker,env,role,'GET','/api/'+path);
      assert.equal(res.status,200,path);
      return res.json;
    };
    const start=performance.now();
    await run(get);
    timings.push(performance.now()-start);
    result={label,reads,writes,transport,requests};
  }
  timings.sort((a,b)=>a-b);
  return {...result,medianMs:+timings[3].toFixed(2)};
};
const results=[];
results.push(await run('boot',async get=>assert.equal((await get('boot')).user.code,'student1')));
results.push(await run('exams+mine',async get=>{
  const [e,m]=baseline?await Promise.all([get('exams'),get('my')]):[await get('exams?mine=1')];
  assert.equal(e.exams.length,40);assert.equal((m||e).subs.length,10);
}));
results.push(await run('grader-unread',async get=>{
  const {u}=await get('chat/unread','grader');
  assert.equal(Object.keys(u).length,6);assert.equal(u[room].n,2);assert.ok(!u.d_p1);
}));
results.push(await run('royale',async get=>assert.equal((await get('royale/active')).room.id,'open')));
results.push(await run('challenges',async get=>{
  const rows=(await get('challenges')).challenges;
  assert.equal(rows.length,30);assert.equal(rows[0].id,'m0');assert.equal(rows[29].id,'m29');
}));
console.log(JSON.stringify({baseline,samples,delayMs:5,node:process.version,results},null,2));
