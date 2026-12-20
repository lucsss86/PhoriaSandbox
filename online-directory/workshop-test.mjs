import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {readFileSync} from 'node:fs';
import worker from './worker.mjs';
const db=new DatabaseSync(':memory:');
db.exec(readFileSync(new URL('./schema.sql',import.meta.url),'utf8'));
const env={DB:{prepare(sql){return {bind(...args){return {async run(){return {meta:{changes:db.prepare(sql).run(...args).changes}}},async all(){return {results:db.prepare(sql).all(...args)}}}}}},async batch(rows){db.exec('BEGIN');try{for(const row of rows)await row.run();db.exec('COMMIT')}catch(e){db.exec('ROLLBACK');throw e}}}};
const call=(d,query='')=>worker.fetch(new Request('https://example.com/workshop'+query,d?{method:'POST',headers:{'Content-Type':'application/json','CF-Connecting-IP':'203.0.113.10'},body:JSON.stringify(d)}:{}),env);
const preview=Buffer.alloc(24);preview.set([137,80,78,71,13,10,26,10]);preview.writeUInt32BE(320,16);preview.writeUInt32BE(180,20);
const data=Buffer.concat([Buffer.from('PK'),Buffer.alloc(900000)]).toString('base64');
const upload={action:'upload',install:'a'.repeat(32),name:'Test',description:'Test package',author:'Player',kind:'phoriaaddon',preview:preview.toString('base64'),data};
let r=await call(upload);assert.equal(r.status,200);const {id}=await r.json();
assert.equal((await(await call(null,'?id='+id)).json()).data,data);
assert.equal((await(await call()).json()).addons.length,1);
assert.equal((await call({action:'rate',install:upload.install,id,stars:5})).status,200);
assert.equal((await call({action:'rate',install:upload.install,id,stars:3})).status,200);
assert.equal((await(await call()).json()).addons[0].rating,3);
assert.equal((await call({action:'report',install:upload.install,id,reason:'Spam',detail:'test'})).status,200);
assert.equal(db.prepare('SELECT count(*) n FROM workshop_reports').get().n,1);
assert.equal((await call({action:'delete',id,time:Math.floor(Date.now()/1000),signature:Buffer.alloc(256).toString('base64')})).status,403);
assert.equal((await call({action:'reports',id:'all'})).status,403);
assert.equal((await call({...upload,kind:'exe'})).status,400);
assert.equal((await call({...upload,data:'AAAA'})).status,400);
assert.equal((await call({action:'rate',install:upload.install,id,stars:6})).status,400);
assert.equal((await call({action:'report',install:upload.install,id,reason:'invalid'})).status,400);
assert.equal((await call({action:'bad',install:upload.install})).status,400);
assert.equal((await call(null,'?id='+id)).status,200);
console.log('PASS: workshop upload, chunk download, catalog, rating replacement, reporting, unauthenticated moderation rejection, input validation');
// Exact 50 MiB transfer through the v2 API, including legacy visibility.
const size=50*1024*1024, raw=360000;
r=await call({...upload,action:'upload_begin',size:size+1});assert.equal(r.status,400);
r=await call({...upload,action:'upload_begin',size});assert.equal(r.status,200);
const session=await r.json();const meta={install:upload.install,id:session.id,token:session.token};
assert.equal((await call(null,'?id='+session.id+'&part=0')).status,404);
assert.equal((await call({...meta,action:'upload_finish'})).status,409);
const n=Math.ceil(size/raw);
for(let start=0;start<n;start+=8){
 const parts=[];
 for(let i=start;i<Math.min(start+8,n);i++){
  const b=Buffer.alloc(Math.min(raw,size-i*raw),i%251);if(i===0)b.write('PK');parts.push(b.toString('base64'));
 }
 if(start===0)assert.equal((await call({...meta,token:'f'.repeat(32),action:'upload_parts',start,parts})).status,403);
 assert.equal((await call({...meta,action:'upload_parts',start,parts})).status,200);
}
assert.equal((await call({...meta,action:'upload_finish'})).status,200);
assert.equal((await call(null,'?id='+session.id)).status,413);
assert.equal((await(await call()).json()).addons.length,1);
assert.equal((await(await call(null,'?v=2')).json()).addons.length,2);
let received=0, idx=0;
while(true){
 const batch=await(await call(null,'?id='+session.id+'&part='+idx)).json();
 for(const str of batch.parts){const b=Buffer.from(str,'base64');assert.equal(b.length,Math.min(raw,size-idx*raw));assert.equal(b[b.length-1],idx%251);received+=b.length;idx++;}
 if(batch.next===null)break;assert.equal(batch.next,idx);
}
assert.equal(received,size);
console.log('PASS: exact 50 MiB upload/download, oversized rejection, staged session authorization and legacy compatibility');
