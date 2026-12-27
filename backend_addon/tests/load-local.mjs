// In-process Worker only. No real hosts, keys, credentials or network adapters.
import {makeApp,loadWorker,call} from "./harness.mjs";
import {performance} from "node:perf_hooks";
const users=Number(process.argv[2]||5000),width=1000;
if(![5000,10000].includes(users))throw Error("5000 or 10000");
const {env,db}=makeApp();
const worker=await loadWorker();
const now=Date.now(),total=10000;
const user=i=>"p"+String(i).padStart(5,"0");
const group=i=>"sr_g"+Math.floor(i/10);
let reads=0,writes=0,conflicts=0,fireCalls=0;
globalThis.fetch=async(url,opt={})=>{
  const u=new URL(url);
  if(!["firestore.googleapis.com","oauth2.googleapis.com"].includes(u.hostname))throw Error("network denied");
  await new Promise(r=>setTimeout(r,2));
  const res=await db.fake(url,opt);
  if(u.hostname.startsWith("firestore")){
    fireCalls++;
    if(!res.ok&&res.status!==404)conflicts++;
    if(opt.method==="GET")reads++;
    else if(u.pathname.endsWith(":runQuery")||u.pathname.endsWith(":batchGet"))reads+=Math.max(1,(await res.clone().json()).length);
    else if(res.ok)writes+=u.pathname.endsWith(":commit")?JSON.parse(opt.body).writes.length:1;
  }
  return res;
};
function room(id,codes,at,active){
 const r={id,createdAt:at,mode:"group",hostCode:codes[0],status:active?"active":"finished",
   members:codes.map(code=>({code,name:code,status:active?"active":"left",durationSec:active?0:120})),
   memberCodes:codes,roomOrder:(active?"1":"0")+String(at).padStart(15,"0")+"_"+id};
 db.seed("srm",id,r);
 for(const c of codes)db.indexed.get(c).push(["srm/"+id,db.store.get("srm/"+id)]);
}
for(let i=0;i<total;i++){
 const code=user(i);
 db.seed("usr",code,{role:"student",gids:[i%2?"A":"B"],name:code,exp:now+86400000,subEnd:now+86400000});
 db.indexed.set(code,[]);
 room("sr_h"+i,[code],now-1000000-i,false);
}
for(let i=0;i<total;i+=10)room(group(i),Array.from({length:10},(_,j)=>user(i+j)),now-i,true);
for(const title of ["A","B"])db.seed("exm","exam"+title,{gids:[title],title,qs:[],start:now-1000,mins:30});
const results=[];
async function wave(label,path,check,post=false){
 let active=0,peak=0,bad=0,invalid=0,elapsed=[],statuses={};
 const before=[reads,writes,fireCalls,conflicts],start=performance.now();
 for(let offset=0;offset<users;offset+=width){
  await Promise.all(Array.from({length:width},async(_,j)=>{
   const i=offset+j,t=performance.now();peak=Math.max(peak,++active);
   try{
    const r=await call(worker,env,"student",post?"POST":"GET","/api/"+path(i),post?{active:true}:null,{code:user(i)});
    statuses[r.status]=(statuses[r.status]||0)+1;
    if(r.status!==200)bad++;else if(!check(r.json,i))invalid++;
   }catch(e){if(!bad)console.error(e);bad++;}
   finally{active--;elapsed.push(performance.now()-t);}
  }));
 }
 const ms=performance.now()-start;
 elapsed.sort((a,b)=>a-b);
 const pct=p=>Math.round(elapsed[Math.ceil(p*users)-1]);
 const row={label,peak,bad,invalid,statuses,p50:pct(.5),p95:pct(.95),p99:pct(.99),ms:Math.round(ms),rps:Math.round(users*1000/ms),reads:reads-before[0],writes:writes-before[1],fireCalls:fireCalls-before[2],conflicts:conflicts-before[3]};
 results.push(row);console.error(JSON.stringify(row));
}
await wave("rooms",()=>"study-rooms",(r,i)=>r.rooms.length===2&&r.rooms[0].id===group(i)&&r.rooms[1].id==="sr_h"+i);
await wave("status",i=>"study-room/status?id="+group(i),(r,i)=>r.room.id===group(i)&&r.room.members.some(m=>m.code===user(i)));
await wave("pulse",()=>"study/pulse",r=>r.ok,true);
await wave("ranking",()=>"tribe/ranking",r=>Array.isArray(r.items)&&r.items.length<=20);
await wave("exams",()=>"exams",(r,i)=>r.exams.length===1&&r.exams[0].title===(i%2?"A":"B"));
const pairs=[...db.store].filter(([k])=>k.startsWith("pairs_"));
let symmetric=0;
for(const [k,v] of pairs){
 const [col,c]=k.split("/");
 if(c!==v.peer&&db.store.get(col+"/"+v.peer)?.peer===c)symmetric++;
}
const report={users,registered:total,rooms:11000,width,node:process.version,results,symmetric,maxRSSKiB:process.resourceUsage().maxRSS};
console.log(JSON.stringify(report,null,2));
if(results.some(r=>r.bad||r.invalid||r.peak!==width)||symmetric!==users)process.exitCode=1;
