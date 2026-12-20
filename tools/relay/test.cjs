'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { fork } = require('node:child_process');
const { once } = require('node:events');
const { randomBytes } = require('node:crypto');
const WebSocket = require('ws');

test('Fern Hollow private relay', { timeout: 12000 }, async t => {
  const key = randomBytes(24).toString('hex');
  const server = fork(require.resolve('./server.cjs'),[],{
    env:{...process.env, HOST_KEY:key, LOCAL_TEST:'1', PORT:'0'},silent:true
  });
  const sockets = [];
  t.after(()=>{
    for (const s of sockets) s.terminate();
    server.kill();
  });
  const [port] = await once(server,'message');
  async function connect(text, failure) {
    const s = new WebSocket('ws://127.0.0.1:'+port+'/fern/v1');
    sockets.push(s);
    await once(s,'open');
    const reply = once(s,failure?'close':'message');
    s.send(text);
    const [response] = await reply;
    if (failure) { assert.equal(response,failure); return; }
    const [ok,id,token] = response.toString().split(' ');
    assert.equal(ok,'READY');
    return {s,id:Number(id),token};
  }
  await connect('HOST bad',4002);
  await connect('JOIN ABCD',4004);
  const host = await connect('HOST '+key);
  const join = 'JOIN '+host.token;
  const first = await connect(join);
  const second = await connect(join);
  await connect(join);
  await connect(join,4005);
  const msg = once(host.s,'message');
  const frame = Buffer.from([second.id,0,0,0,3,1,7]);
  first.s.send(frame);
  const [packet] = await msg;
  assert.equal(packet.readInt32LE(),first.id);
  assert.deepEqual(packet.subarray(4),frame.subarray(4));
  const answer = once(first.s,'message');
  host.s.send(packet);
  assert.equal((await answer)[0].readInt32LE(),1);
  const removed = once(first.s,'close');
  host.s.send('KICK '+first.id);
  assert.equal((await removed)[0],4008);
  await connect(join);
  const closed = once(second.s,'close');
  host.s.close();
  assert.equal((await closed)[0],4001);
  await connect(join,4004);
});
