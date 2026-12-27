import {test} from "node:test";
import assert from "node:assert/strict";
import {makeApp,loadWorker,call} from "./harness.mjs";

test("profile updates both phones, preserves missing fields and permits clearing",async()=>{
 const {db,env}=makeApp(),worker=await loadWorker();
 const save=body=>call(worker,env,'student','POST','/api/profile/update',{name:'علي',...body});
 const result=await save({sph:'٠٧٧١ ٢٣٤ ٥٦٧٨',pph:'+964-7701234567',role:'admin'});
 assert.equal(result.status,200);
 assert.equal(result.json.user.sph,'07712345678');
 assert.equal(result.json.user.pph,'+9647701234567');
 assert.equal(result.json.user.role,'student');
 assert.equal((await save({pph:'bad'})).status,400);
 const updated=await save({sph:''});
 assert.equal(updated.json.user.pph,'+9647701234567');
 assert.equal(db.store.get('usr/student1').sph,'');
});
test("expired student renewal reference opens only the right account for administration",async()=>{
 const {db,env}=makeApp(),worker=await loadWorker();
 const user=db.store.get('usr/student1');
 user.exp=user.subEnd=user.trialEnd=Date.now()-10000;
 const boot=await call(worker,env,'student','GET','/api/boot');
 const cookie=boot.headers.get("set-cookie").split(";")[0];
 const afterBoot=path=>worker.fetch(new Request("https://app.test/api/"+path,{headers:{cookie}}),env);
 assert.equal((await afterBoot("subscription/status")).status,200);
 assert.equal((await afterBoot("exams")).status,403);
 const status=()=>call(worker,env,'student','GET','/api/subscription/status');
 const ref=(await status()).json.renewalRef;
 assert.match(ref,/^[a-f0-9]{32}$/);
 assert.equal((await status()).json.renewalRef,ref);
 const resolve=(role,id=ref)=>call(worker,env,role,'POST','/api/subscription/resolve',{ref:id});
 for(const r of ['student','grader','teacher'])assert.equal((await resolve(r)).status,403);
 assert.equal((await resolve('admin','student1')).status,400);
 const result=await resolve('admin');
 assert.equal(result.status,200);
 assert.equal(result.json.user.code,'student1');
 assert.equal(result.json.user.subActive,false);
});
