import {test} from 'node:test';
import assert from 'node:assert/strict';
import {makeApp, loadWorker, call} from './harness.mjs';

const dm = 'd_student1';
const item = (id, ed=0) => ({id, ed});
async function fixture() {
  const {db, env} = makeApp();
  const worker = await loadWorker();
  Object.assign(db.store.get('usr/student1'), {grd:'grader1',gids:['phy']});
  db.seed('gp','phy',{graders:['grader1'],name:'Physics'});
  const seed=(id,c,r,room=dm,at=1)=>db.seed('msg',id,{c,r,room,at,t:'message'});
  seed('one','student1','student');
  seed('two','grader1','grader',dm,2);
  seed('other','student2','student','d_student2');
  seed('group','grader1','grader','g_phy');
  seed('team','grader1','grader','staff');
  const post=(role,path,body)=>call(worker,env,role,'POST','/api/chat/'+path,body);
  const read=(role,items,room=dm)=>post(role,'read',{room,items});
  const feed=async(role,v='',room=dm)=>
    (await call(worker,env,role,'GET','/api/chat?room='+room+'&v='+encodeURIComponent(v))).json;
  const msg=id=>db.store.get('msg/'+id);
  const commits=()=>db.calls.filter(x=>x.endsWith(':commit')).length;
  return {db,read,feed,post,msg,commits};
}

test('Opening a feed does not mark it read. Only the opposite side can confirm a DM, both directions',async()=>{
  const {read,feed,msg}=await fixture();
  const original={...msg('one')};
  const student=await feed('student');
  assert.equal(student.msgs[0].read,false);
  assert.equal(student.msgs[1].canAck,true);
  assert.equal((await feed('student',student.v)).same,true);
  await feed('grader');
  await read('student',[item('one')]);
  await read('owner',[item('two')]);
  assert.equal(msg('one').readEd,undefined);
  assert.equal(msg('two').readEd,undefined);
  assert.equal((await read('grader',[item('one')])).status,200);
  const updated=await feed('student',student.v);
  assert.equal(updated.msgs[0].read,true);
  assert.equal(updated.msgs[1].read,undefined);
  assert.equal((await read('student',[item('two')])).status,200);
  const grader=await feed('grader');
  assert.equal(grader.msgs[1].read,true);
  assert.equal(grader.msgs[0].canAck,undefined);
  assert.equal(grader.msgs[0].read,undefined);
  assert.deepEqual(msg('one'),{...original,readEd:0});
});

test('Receipts reject unassigned rooms, malformed batches and self-confirmation. Foreign ids reveal nothing',async()=>{
  const {read,msg,commits}=await fixture();
  const before=commits();
  for (const role of ['grader','student']) {
    assert.equal((await read(role,[item('other')],'d_student2')).status,403);
  }
  assert.equal((await read('student',[item('team')],'staff')).status,403);
  for (const list of [[],null,[item('bad/id')],[item('two',-2)],[item('two','0')],[null],[item('two'),item('two')],Array.from({length:31},(_,i)=>item(String(i)))]) {
    assert.equal((await read('student',list)).status,400);
  }
  const a=await read('grader',[item('other'),item('two')]);
  const b=await read('grader',[item('missing')]);
  assert.deepEqual(a.json,b.json);
  assert.equal(msg('other').readEd,undefined);
  assert.equal(commits(),before);
});

test('Only visible ids change. One commit per batch, no repeat writes and stale edits stay unread',async()=>{
  const {db,read,post,feed,msg,commits}=await fixture();
  db.seed('msg','photo',{room:dm,c:'grader1',r:'grader',at:3,img:'picture',x_lk:['student1']});
  db.seed('msg','hidden',{room:dm,c:'grader1',r:'grader',at:4});
  const before=commits();
  const list=[item('two'),item('photo')];
  assert.equal((await read('student',list)).status,200);
  assert.equal(commits(),before+1);
  assert.equal(msg('hidden').readEd,undefined);
  assert.deepEqual(msg('photo').x_lk,['student1']);
  await read('student',list);
  assert.equal(commits(),before+1);
  assert.equal((await post('grader','edit',{id:'two',t:'updated'})).status,200);
  await read('student',[item('two')]);
  const author=await feed('grader');
  assert.equal(author.msgs.find(m=>m.id==='two').read,false);
  const ed=msg('two').ed;
  assert.ok(ed>0);
  await read('student',[item('two',ed)]);
  assert.equal((await feed('grader',author.v)).msgs.find(m=>m.id==='two').read,true);
  assert.equal(msg('two').t,'updated');
  assert.equal(msg('two').h.length,1);
});

test('Group and team double ticks require a different authorized member. News and unrelated groups stay isolated',async()=>{
  const {read,feed,msg}=await fixture();
  assert.equal((await read('student',[item('group')],'g_other')).status,403);
  assert.equal((await read('student',[item('group')],'news')).status,403);
  await read('grader',[item('team')],'staff');
  assert.equal(msg('team').readEd,undefined);
  await read('owner',[item('team')],'staff');
  assert.equal((await feed('grader','','staff')).msgs[0].read,true);
  assert.equal((await feed('student','','g_phy')).w,false);
  await read('student',[item('group')],'g_phy');
  assert.equal((await feed('grader','','g_phy')).msgs[0].read,true);
});

test('A concurrent edit aborts a receipt write. A later read of the new revision succeeds',async()=>{
  const {db,read,post,msg}=await fixture();
  const orig=globalThis.fetch;
  let intercept=true;
  globalThis.fetch=async(url,init)=>{
    if(intercept && String(url).endsWith(':commit') && init.body.includes('readEd')){
      intercept=false;
      await post('grader','edit',{id:'two',t:'more'});
    }
    return orig(url,init);
  };
  try {
    assert.equal((await read('student',[item('two')])).status,503);
    assert.equal(msg('two').readEd,undefined);
    assert.equal(msg('two').t,'more');
    assert.equal((await read('student',[item('two',msg('two').ed)])).status,200);
    assert.equal(db.store.get('msg/two').readEd,msg('two').ed);
  } finally { globalThis.fetch=orig; }
});
