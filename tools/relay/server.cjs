'use strict';
const http = require('node:http');
const { randomBytes, timingSafeEqual } = require('node:crypto');
const { WebSocketServer, WebSocket } = require('ws');

const local = process.env.LOCAL_TEST === '1';
const secret = Buffer.from(process.env.HOST_KEY || '');
if (secret.length < 16) throw Error('Set HOST_KEY to a private random value of at least 16 characters');
const rooms = new Map();
const server = http.createServer((req, res) => {
  res.writeHead(req.url === '/health' ? 200 : 404);
  res.end(req.url === '/health' ? 'Fern Hollow relay v1' : '');
});
const wss = new WebSocketServer({server, path:'/fern/v1', maxPayload: 4*1024*1024, perMessageDeflate:false});
const notify = (s, text) => { if (s.readyState === WebSocket.OPEN) s.send(text); };
function leave(s) {
  const room = s.room;
  if (!room) return;
  s.room = null;
  if (room.host === s) {
    rooms.delete(room.code);
    for (const guest of room.guests.values()) guest.close(4001,'Host left');
  } else {
    room.guests.delete(s.id);
    notify(room.host, 'LEFT '+s.id);
  }
}
function register(s, text) {
  const [verb, arg = ''] = text.split(' ');
  if (verb === 'HOST') {
    const key = Buffer.from(arg);
    if (key.length !== secret.length || !timingSafeEqual(key, secret)) return s.close(4002,'Invalid host key');
    if (rooms.size >= 16) return s.close(4003,'Relay full');
    const code = randomBytes(8).toString('hex').toUpperCase();
    s.id = 1;
    s.room = {host:s, code, guests:new Map(), next:2};
    rooms.set(code, s.room);
    notify(s, 'READY 1 '+code);
  } else if (verb === 'JOIN') {
    const room = rooms.get(arg);
    if (!room || room.host.readyState !== WebSocket.OPEN) return s.close(4004,'Invite expired');
    if (room.guests.size >= 3) return s.close(4005,'World full');
    s.id = room.next++;
    s.room = room;
    room.guests.set(s.id,s);
    notify(room.host,'PEER '+s.id);
    notify(s,'READY '+s.id+' '+arg);
  } else s.close(4006,'Invalid request');
}
wss.on('connection', s => {
  if (wss.clients.size > 80) return s.terminate();
  s.alive = true;
  s.on('pong', () => { s.alive = true; });
  const timeout = setTimeout(() => { if (!s.room) s.terminate(); },10000);
  s.on('error', () => s.terminate());
  s.on('close', () => { clearTimeout(timeout); leave(s); });
  let reset = Date.now(), bytes = 0, packets = 0;
  s.on('message', (buf,binary) => {
    if (s.readyState !== WebSocket.OPEN) return;
    if (Date.now()-reset >= 1000) { reset = Date.now(); packets = bytes = 0; }
    bytes += buf.length;
    if (++packets>3500 || bytes>8388608) return s.close(4007,'Limit exceeded');
    const room = s.room;
    if (!room) {
      if (binary || buf.length>256) return s.close(4006,'Expected handshake');
      return register(s,buf.toString());
    }
    if (!binary) {
      if (s === room.host && buf.length<32 && /^KICK [0-9]+$/.test(buf.toString()))
        room.guests.get(Number(buf.toString().slice(5)))?.close(4008,'Removed');
      return;
    }
    if (buf.length<7 || buf[5]>2 || (s!==room.host && buf.length>65536)) return s.close(4006,'Bad frame');
    const target = buf.readInt32LE();
    const destinations = s===room.host
      ? (target>0 ? [room.guests.get(target)] : [...room.guests.values()].filter(g=>g.id!==-target))
      : [room.host];
    // Never trust a client-supplied sender ID or forward guest-to-guest.
    buf.writeInt32LE(s.id);
    for (const dst of destinations) {
      if (!dst || dst.readyState !== WebSocket.OPEN) continue;
      if (dst.bufferedAmount>4194304) { dst.close(4007,'Slow connection'); continue; }
      if (dst.bufferedAmount>131072 && buf[5]!==2) continue;
      dst.send(buf);
    }
  });
});
setInterval(() => {
  for (const s of wss.clients) {
    if (!s.alive) { s.terminate(); continue; }
    s.alive = false;
    s.ping();
  }
}, 20000).unref();
server.listen(Number(process.env.PORT || 8080),local?'127.0.0.1':'0.0.0.0',()=>{
  console.log('Relay ready');
  if (local && process.send) process.send(server.address().port);
});
