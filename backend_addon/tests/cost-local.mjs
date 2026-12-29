// Local Worker with a fake Firestore transport. No production endpoints.
import {makeApp,loadWorker,call} from "./harness.mjs";
import assert from "node:assert/strict";
import {performance} from "node:perf_hooks";
const {db,env}=makeApp(),worker=await loadWorker();
let reads=0,calls=0;
globalThis.fetch=async(url,opts={})=>{
 await new Promise(done=>setTimeout(done,5));
 const response=await db.fake(url,opts);
 if(String(url).includes("firestore.googleapis.com")){
  calls++;
  if(opts.method==="GET")reads++;
  else if(String(url).includes(":runQuery"))reads+=Math.max(1,(await response.clone().json()).length);
 }
 return response;
};
const now=Date.now();
for(let j=0;j<100;j++)db.seed("royale","old"+j,{createdAt:now-j-500,status:"finished",finishedAt:now-j});
db.seed("royale","game",{status:"lobby",startsAt:now+3600000,createdAt:now,players:[{code:"s0",alive:true}]});
for(const gid of ["a","b"]){
 db.seed("qz",gid,{gids:[gid],title:gid,subject:gid,qs:[],start:now,mins:10});
 db.seed("qbk",gid,{gids:[gid],subject:gid,t:gid,type:"mcq",opts:["1","2","3","4"],ans:0});
}
await call(worker,env,"student","GET","/api/royale/active");
for(const [index,path] of ["bank","quizzes","millionaire/meta","royale/active"].entries()){
 const times=[],startReads=reads,startCalls=calls;
 for(let i=0;i<10;i++){
  await Promise.all(Array.from({length:50},async(_,j)=>{
   const code="s"+(i*50+j),gid=j%2?"a":"b",id=code+"_"+index;
   const who=index===3?code:id;
   db.seed("usr",who,{name:who,role:"student",gids:[gid],subEnd:now+1e8,exp:now+1e8});
   const t=performance.now(),r=await call(worker,env,"student","GET","/api/"+path,null,{code:who});
   times.push(performance.now()-t);
   assert.equal(r.status,200);
   if(index===3){
    assert.equal(r.json.room.id,"game");assert.equal(r.json.room.joined,who==="s0");
   }else{
    const rows=r.json.questions??r.json.quizzes??r.json.items;
    assert.equal(rows.length,1);
    if(index===1) assert.equal(rows[0].id,gid);
    assert.equal(rows[0].subject??rows[0].title??rows[0].name,gid);
   }
  }));
 }
 times.sort((a,b)=>a-b);
 console.log(JSON.stringify({path,n:times.length,reads:reads-startReads,calls:calls-startCalls,p50:times[249],p95:times[474],p99:times[494]}));
}
