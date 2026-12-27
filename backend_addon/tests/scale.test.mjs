import test from "node:test";
import assert from "node:assert/strict";
import {makeApp,loadWorker,call} from "./harness.mjs";
async function fixture(){
  const worker=await loadWorker(),{db,env}=makeApp();
  const get=(path,code="student1")=>call(worker,env,"student","GET","/api/"+path,null,{code});
  const post=(path,body,role="student")=>call(worker,env,role,"POST","/api/"+path,body);
  return {db,get,post};
}
test("Legacy rooms: owner preview, bounded migration, repeat, paginated ties and isolation past 500",async()=>{
 const {db,get,post}=await fixture();
 for(let i=0;i<641;i++){
  const code=i<65?"STUDENT1":"student2";
  db.seed("srm","sr_"+String(i).padStart(4,"0"),{members:[{code,status:"left"}],status:"finished",createdAt:100,secret:"no"});
 }
 const path="maintenance/rooms";
 assert.equal((await post(path,{apply:true})).status,403);
 const preview=await post(path,{},"owner");
 assert.equal(preview.json.needed,100);
 assert.equal(db.store.get("srm/sr_0000").roomOrder,undefined);
 for(const expected of [641,0]){
   let after="",changed=0;
   do{
     const r=await post(path,{after,apply:true},"owner");
     assert.equal(r.status,200);
     assert.ok(r.json.scanned<=100);
     changed+=r.json.updated;after=r.json.next;
   }while(after);
   assert.equal(changed,expected);
 }
 let next="",ids=[];
 do{
   const r=await get("study-rooms?limit=13&after="+next);
   assert.equal(r.status,200);assert.ok(r.json.rooms.length<=13);
   assert.ok(r.json.rooms.every(x=>!x.secret&&x.members[0].code==="STUDENT1"));
   ids.push(...r.json.rooms.map(x=>x.id));next=r.json.next;
 }while(next);
 assert.equal(ids.length,65);assert.equal(new Set(ids).size,65);
 assert.equal(ids.at(-1),"sr_0000");
 assert.equal((await get("study-rooms?after=oops")).status,400);
});
test("Status cache deduplicates shared reads, rechecks membership and invalidates on change",async()=>{
 const {db,get,post}=await fixture();
 const empty=await get("study-rooms");assert.equal(empty.json.rooms.length,0);
 const r=await post("study-room/create",{friendCodes:["student2"]});
 const id=r.json.room.id,path="study-room/status?id="+id;
 assert.equal((await get("study-rooms")).json.rooms.length,1);
 const requests=await Promise.all(Array.from({length:20},()=>get(path)));
 assert.ok(requests.every(x=>x.json.room.status==="waiting"));
 assert.equal(db.calls.filter(x=>x.endsWith("/srm/"+id)).length,2);
 db.seed("usr","outside",{role:"student",exp:Date.now()+1e9,subEnd:Date.now()+1e9});
 assert.equal((await get(path,"outside")).status,403);
 await post("study-room/leave",{roomId:id});
 assert.equal((await get(path)).json.room.status,"finished");
});
test("Random pairing skips expired invitations and unrelated waiting groups",async()=>{
 const {db,post}=await fixture();
 for(let i=0;i<550;i++)db.seed("srm","g"+i,{status:"waiting",mode:"group",availableUntil:0});
 db.seed("srm","old",{status:"waiting",mode:"random1v1",availableUntil:Date.now()-1});
 db.seed("srm","fresh",{status:"waiting",mode:"random1v1",hostCode:"student2",members:[{code:"student2"}],createdAt:Date.now(),availableUntil:Date.now()+60000});
 const res=await post("study-room/random",{});
 assert.equal(res.json.room.id,"fresh");
 assert.deepEqual(db.store.get("srm/fresh").memberCodes,["student2","student1"]);
});
test("Reuse only this request's account read, never cached grants, across student group changes",async()=>{
 for(const path of ["bank","quizzes","millionaire/meta"]){
  const {db,get}=await fixture();
  const student=gids=>db.seed("usr","student1",{role:"student",subEnd:Date.now()+1e9,exp:Date.now()+1e9,gids});
  db.seed("qbk","only",{gids:["a"],subject:"Math",t:"example",type:"mcq",opts:["1","2","3","4"],ans:1});
  db.seed("qz","only",{gids:["a"],title:"Math",qs:[],start:Date.now(),mins:10});
  const fetchCount=async()=>{
   const res=await get(path);assert.equal(res.status,200);
   return (res.json.questions??res.json.quizzes??res.json.items).length;
  };
  student(["a"]);assert.equal(await fetchCount(),1);
  assert.equal(db.calls.filter(x=>x.endsWith("/usr/student1")).length,1,path);
  student(["b"]);assert.equal(await fetchCount(),0);
  student(["a"]);assert.equal(await fetchCount(),1);
 }
});
test("Concurrent royale discovery shares work but never personal views or later snapshots",async()=>{
 const {db,get}=await fixture();
 const room={status:"lobby",createdAt:Date.now(),startsAt:Date.now()+900000,players:[{code:"student1",alive:true}]};
 db.seed("royale","r1",room);
 const fake=db.fake;
 let queries=0;
 globalThis.fetch=async(url,opt)=>{
  if(String(url).includes(":runQuery")){
   queries++;
   await new Promise(resolve=>setTimeout(resolve,25));
  }
  return fake(url,opt);
 };
 const path="royale/active";
 const [a,b]=await Promise.all([get(path),get(path,"student2")]);
 assert.equal(a.json.room.joined,true);
 assert.equal(b.json.room.joined,false);
 assert.equal(queries,1);
 db.seed("royale","r1",{...room,players:[]});
 assert.equal((await get(path)).json.room.joined,false);
 assert.equal(queries,2);
});
