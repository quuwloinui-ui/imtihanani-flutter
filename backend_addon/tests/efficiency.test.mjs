import {test} from 'node:test';
import assert from 'node:assert/strict';
import {makeApp, loadWorker, call} from './harness.mjs';

async function setup() {
  const {db,env}=makeApp(), worker=await loadWorker();
  const get=(path,role='student')=>call(worker,env,role,'GET','/api/'+path);
  const post=(path,role,body)=>call(worker,env,role,'POST','/api/'+path,body);
  const student=db.store.get('usr/student1');
  student.gids=['a'];
  db.seed('gp','a',{graders:['grader1']});
  db.seed('gp','b',{assts:['grader1']});
  return {db,get,post,student};
}

test('Combined overview isolates exam groups, answers and submissions after reassignment',async()=>{
  const {db,student,get}=await setup();
  const start=Date.now()-100;
  for(const id of ['a','b']){
    db.seed('exm',id,{start,mins:60,gids:[id],qs:[{n:1,max:10,modelAnswer:'private'}],aimgs:['secret']});
    for(const code of ['student1','student2'])db.seed('sub',id+'__'+code,{code,exam:id,graded:true,done:true,total:code==='student1'?9:3});
  }
  assert.equal((await get('boot')).json.user.examOverview,true);
  for(const group of ['a','b']){
    student.gids=[group];
    const {status,json}=await get('exams?mine=1');
    assert.equal(status,200);
    assert.deepEqual(json.exams.map(e=>e.id),[group]);
    assert.deepEqual(json.subs.map(s=>[s.exam,s.code,s.total]),[[group,'student1',9]]);
    assert.deepEqual(json.avg,{});
    assert.doesNotMatch(JSON.stringify(json),/private|secret|student2/);
    const account=(await get('exams?mine=1&avg=1')).json;
    assert.deepEqual(account.subs,(await get('my')).json.subs);
  }
  assert.equal((await get('exams?mine=1','grader')).json.subs,undefined);
});

test('Revocation supersedes an old grader field for rooms, read receipts and counters',async()=>{
  const {db,get,post,student}=await setup();
  student.grd='grader1';
  db.seed('rmu','d_student1',{su:7,at:8});
  db.seed('msg','m',{room:'d_student1',c:'student1',r:'student',t:'x',at:8});
  const inbox=async()=> (await get('chat/unread','grader')).json.u;
  assert.equal((await inbox()).d_student1.n,7);
  assert.equal((await get('chat?room=d_student1','grader')).status,200);
  db.seed('asgn','a__grader1',{role:'grader',active:false,canGrade:false});
  for (const group of ['a','b']) {
    student.gids=[group];
    assert.deepEqual(await inbox(),{});
    assert.equal((await get('chat?room=d_student1','grader')).status,403);
    assert.equal((await get('chat?room=g_'+group,'grader')).status,403);
    assert.equal((await post('chat/read','grader',{room:'d_student1',items:[{id:'m',ed:0}]})).status,403);
    assert.equal(db.store.get('msg/m').readEd,undefined);
    assert.deepEqual((await get('rooms','grader')).json.rooms.map(r=>r.id),['staff']);
  }
  student.gids=[];
  assert.equal((await get('chat?room=d_student1','grader')).status,200);
});

test('Direct messages do not cross between two graders who share a group',async()=>{
  const {db,get,student}=await setup();
  student.grd='other';
  db.seed('rmu','d_student1',{su:1,at:8});
  assert.equal((await get('chat?room=d_student1','grader')).status,403);
  assert.deepEqual((await get('chat/unread','grader')).json.u,{});
  assert.equal((await get('chat?room=g_a','grader')).status,200);
});

test('Inbox uses bounded membership batches rather than a roster query',async()=>{
  const {db,get}=await setup();
  for(let i=0;i<520;i++){
    db.seed('usr','u'+i,{role:'student',gids:[i%2?'b':'a']});
    db.seed('rmu','d_u'+i,{su:1,at:8});
  }
  const sizes=[];
  let rosterReads=0;
  globalThis.fetch=async(url,opt={})=>{
    if(String(url).endsWith(':batchGet')){
      const {documents}=JSON.parse(opt.body);
      if(documents[0].includes('/usr/'))sizes.push(documents.length);
    }
    if(String(url).endsWith(':runQuery')&&JSON.parse(opt.body).structuredQuery.from[0].collectionId==='usr')rosterReads++;
    return db.fake(url,opt);
  };
  const {status,json}=await get('chat/unread','grader');
  assert.equal(status,200);
  assert.equal(Object.keys(json.u).length,260);
  assert.deepEqual(sizes.sort((a,b)=>a-b),[20,500]);
  assert.equal(rosterReads,0);
});

test('Fresh account checks reject previous sessions immediately for private data',async()=>{
  const {get,student}=await setup();
  for(const path of ['rooms','prefs','friends','friends/requests','challenges','boot','exams?mine=1']){
    student.sessionGeneration='';
    assert.equal((await get(path)).status,200,path);
    student.sessionGeneration='revoked';
    assert.equal((await get(path)).status,401,path);
  }
});

test('Pending friend requests remain visible past one hundred resolved requests',async()=>{
  const {get,db}=await setup();
  for(let i=0;i<120;i++)db.seed('frndreq','a'+i,{fromCode:'u'+i,toCode:'student1',status:'accepted'});
  db.seed('frndreq','z',{fromCode:'student2',toCode:'student1',status:'pending'});
  const {json}=await get('friends/requests');
  assert.deepEqual(json.incoming.map(row=>row.id),['z']);
});

test('Challenge history still returns the newest 30 if an index is being created',async()=>{
  const {db,get}=await setup();
  for(let i=0;i<99;i++)db.seed('chl','m'+i,{fromCode:i%2?'student1':'student2',toCode:i%2?'student2':'student1',at:i+1,status:'completed'});
  let fallback=0;
  globalThis.fetch=async(url,opt={})=>{
    if(String(url).endsWith(':runQuery')){
      const q=JSON.parse(opt.body).structuredQuery;
      if(q.from[0].collectionId==='chl'&&q.orderBy){
        assert.equal(q.limit,30);fallback++;
        return Response.json({error:{status:'FAILED_PRECONDITION',message:'requires an index'}},{status:400});
      }
    }
    return db.fake(url,opt);
  };
  const {json}=await get('challenges');
  assert.equal(fallback,2);
  assert.deepEqual(json.challenges.map(row=>row.id),Array.from({length:30},(_,i)=>'m'+(98-i)));
});

test('Last completed royale is still shown for results when there is no live room',async()=>{
  const {db,get}=await setup();
  const now=Date.now();
  for(let i=0;i<12;i++)db.seed('royale','r'+i,{status:'finished',createdAt:now-500+i,finishedAt:now-10,players:[]});
  assert.equal((await get('royale/active')).json.room.id,'r11');
});
