import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {makeApp, loadWorker, call} from './harness.mjs';

async function setup() {
  const {db,env}=makeApp(), w=await loadWorker();
  const room="d_student1";
  db.seed('msg','m1',{room, c:'grader1',r:'grader',t:'original',at:1});
  db.seed('msg','m2',{room:'d_student2',c:'student2',t:'private',at:2});
  const post=(body)=>call(w,env,'student','POST','/api/chat/send',{room,t:'reply',...body});
  const get=async()=> (await call(w,env,'student','GET','/api/chat?room='+room)).json.msgs;
  return {db,room,post,get};
}

test('Chat links a reply to the authorized room and never stores a quoted body',async()=>{
  const {post, get, db}=await setup();
  assert.equal((await post({replyTo:'m1',quote:'fake'})).status,200);
  const messages=await get();
  assert.equal(messages.length,2);
  const reply=messages.find(x=>x.replyTo==='m1');
  assert.equal(reply.t,'reply');
  assert.equal(messages.at(-1).id,reply.id,'latest reply follows existing messages even with legacy ids');
  const record=db.store.get('msg/'+reply.id);
  assert.equal(record.replyTo,'m1');
  assert.doesNotMatch(JSON.stringify(record),/original|fake/);
  assert.equal((await post({t:'not a reply'})).status,200);
});
test('Unavailable references do not reveal other students or create attachments',async()=>{
  const {post,get,db}=await setup();
  for(const replyTo of ['m2','missing']) {
    const r=await post({replyTo,img:'/9j/'+ 'A'.repeat(110)});
    assert.equal(r.status,404);
    assert.doesNotMatch(JSON.stringify(r.json),/student2|private/);
  }
  for(const replyTo of ['m/1', {},'a'.repeat(97)]) assert.equal((await post({replyTo})).status,400);
  assert.equal((await post({room:'d_student2',replyTo:'m2'})).status,403);
  assert.equal([...db.store.keys()].some(k=>k.startsWith('cimg/')),false);
  assert.equal((await get()).length,1);
});

test('Both web headers and the Worker allow local photo previews without broadening script sources', async()=>{
  const {env}=makeApp(), worker=await loadWorker();
  env.ASSETS={fetch:async()=>new Response('<main></main>',{headers:{'content-type':'text/html'}})};
  const response=await worker.fetch(new Request('https://example.invalid/'),env,{});
  const csp=response.headers.get('content-security-policy');
  const headers=readFileSync(new URL('../../web/_headers', import.meta.url),'utf8');
  assert.equal(response.status,200);
  assert.equal(csp,headers.match(/Content-Security-Policy:\s*(.+)/i)[1].trim());
  const connect=csp.match(/connect-src ([^;]+)/)[1].split(/\s+/);
  assert.ok(connect.includes('blob:'));
  assert.ok(!connect.includes('*'));
  assert.doesNotMatch(csp.match(/script-src ([^;]+)/)[1],/blob:|\*/);
});
