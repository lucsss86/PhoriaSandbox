import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {readFileSync} from 'node:fs';
import worker from './worker.mjs';
const db=new DatabaseSync(':memory:'); db.exec(readFileSync(new URL('./schema.sql',import.meta.url),'utf8'));
const env={DB:{prepare(sql){return {bind(...args){return {async run(){return {meta:{changes:db.prepare(sql).run(...args).changes}}},async all(){return {results:db.prepare(sql).all(...args)}}}}}}}};
const room={id:'a'.repeat(32),token:'b'.repeat(64),name:'Brazil Skatepark',players:1,port:24560,mode:4,map:'Room',protocol:5};
async function post(data,ip='203.0.113.10'){const req=new Request('https://example.com/rooms',{method:'POST',headers:{'Content-Type':'application/json','CF-Connecting-IP':ip},body:JSON.stringify(data)});Object.defineProperty(req,'cf',{value:{country:'BR',continent:'SA'}});return worker.fetch(req,env)}
async function list(protocol=5){return (await worker.fetch(new Request('https://example.com/rooms?protocol='+protocol),env)).json()}
assert.equal((await post({...room,address:'fake'})).status,200);
let rows=(await list()).rooms;assert.equal(rows.length,1);assert.equal(rows[0].address,'203.0.113.10');assert.equal(rows[0].region,'South America');assert.equal(rows[0].country,'BR');assert.ok(!('token' in rows[0]));
assert.equal((await post({...room,players:3})).status,200);assert.equal((await list()).rooms[0].players,3);
assert.equal((await post({...room,token:'c'.repeat(64),players:4})).status,409);assert.equal((await list()).rooms[0].players,3);
assert.equal((await post({...room,players:5})).status,400);assert.equal((await list(6)).rooms.length,0);
for(let i=1;i<8;i++)assert.equal((await post({...room,id:i.toString(16).repeat(32)})).status,200);
assert.equal((await post({...room,id:'9'.repeat(32)})).status,409);
assert.equal((await post({...room,players:2})).status,200);
db.exec('UPDATE rooms SET expires=0');assert.equal((await list()).rooms.length,0);
assert.equal((await post(room)).status,200);assert.equal((await list()).rooms.length,1);
console.log('PASS: registration, region, address ownership, heartbeat, token privacy, validation, protocol, per-IP limit, expiration');
