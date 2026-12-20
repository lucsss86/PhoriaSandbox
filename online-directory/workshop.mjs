// Community packages are untrusted. Never execute them on the directory.
const reply=(data,status=200)=>Response.json(data,{status,headers:{'Cache-Control':'no-store'}});
const LEGACY_MAX=8*1024*1024, MAX_BYTES=50*1024*1024, CHUNK=480000, RAW_CHUNK=360000, BATCH=8, TYPES=['phoriaaddon','phoriamod','phoriastyle'];
const publicPem=`-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAhmf7WqLv4ZlbibhjtiPe
XGnXoy/dF8nwL69Aq3YvZdjnVKyYbI+VB3HIdqhcCTGUmWkGmMWPBzrmo7/QuXC2
gYu9SOc/OPL0USi020geJwT4mumHFaT2xAiABL3TJruME/7vpoYeDlxc81Un6IS1
eLA/3KnFdmqONLAlE8Vuzy+a8dJzWfAs6DnNfBhiVVjIdFJxr33y/l+MDmbP80no
9obw/qPkoKfikhh9JVfC3rBn1aMsRRbvhOFM53csh+YMCF4EM8bSLViaPeMNzZp5
33Q5s5XqaUnUdmkgB5k2m9UlgkRQhzLlBwBdwuqQKvkprHL/mJ7tKgyIDsZ4w6iv
fQIDAQAB
-----END PUBLIC KEY-----`;
const decode=s=>Uint8Array.from(atob(s),c=>c.charCodeAt(0));
const clean=(x,n)=>typeof x==='string'?x.replace(/[\x00-\x1f\x7f]/g,'').trim().slice(0,n):'';
const validId=x=>typeof x==='string'&&/^[a-f0-9]{32}$/.test(x);
const validB64=x=>typeof x==='string'&&x.length%4===0&&/^[A-Za-z0-9+/]*={0,2}$/.test(x);
async function signed(d){
 if(!Number.isInteger(d.time)||Math.abs(Date.now()/1000-d.time)>120||!validB64(d.signature)||d.signature.length>1024)return false;
 const key=await crypto.subtle.importKey('spki',decode(publicPem.replace(/-----[^-]+-----|\s/g,'')),{name:'RSASSA-PKCS1-v1_5',hash:'SHA-256'},false,['verify']);
 return crypto.subtle.verify('RSASSA-PKCS1-v1_5',key,decode(d.signature),new TextEncoder().encode('phoria-workshop-v1:'+d.action+':'+d.id+':'+d.time));
}
async function body(req){
 const reader=req.body?.getReader();if(!reader)throw new Error('body');
 let size=0;const parts=[];const limit=LEGACY_MAX*1.4+500000;
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.byteLength;if(size>limit){await reader.cancel();throw new Error('size');}parts.push(value);}
 const bytes=new Uint8Array(size);let at=0;for(const p of parts){bytes.set(p,at);at+=p.length;}
 return JSON.parse(new TextDecoder().decode(bytes));
}
export async function workshop(req,env){
 const db=env.DB, q=(sql,...args)=>db.prepare(sql).bind(...args);
 try{
  if(req.method==='GET'){
   const u=new URL(req.url), id=u.searchParams.get('id');
   if(id!==null){
    if(!validId(id))return reply({error:'invalid id'},400);
    const published=await q('SELECT id FROM workshop_addons WHERE id=?',id).all();
    if(!published.results.length)return reply({error:'not found'},404);
    const part=u.searchParams.get('part');
    if(part!==null){
     const start=Number(part);if(!Number.isInteger(start)||start<0||start>=Math.ceil(MAX_BYTES/RAW_CHUNK))return reply({error:'invalid part'},400);
     const {results}=await q('SELECT part,payload FROM workshop_chunks WHERE addon=? AND part>=? ORDER BY part LIMIT ?',id,start,BATCH+1).all();
     if(!results.length)return reply({error:'not found'},404);
     return reply({parts:results.slice(0,BATCH).map(x=>x.payload),next:results.length>BATCH?start+BATCH:null});
    }
    const large=await q('SELECT payload FROM workshop_chunks WHERE addon=? AND part=-2',id).all();
    if(Number(large.results[0]?.payload)>LEGACY_MAX)return reply({error:'Update Phoria to download this package'},413);
    const {results}=await q('SELECT payload FROM workshop_chunks WHERE addon=? AND part>=0 ORDER BY part',id).all();
    return results.length?reply({data:results.map(x=>x.payload).join('')}):reply({error:'not found'},404);
   }
   const offset=Math.max(0,Math.min(10000,Number(u.searchParams.get('offset'))||0));
   const {results}=await q('SELECT a.id,a.name,a.description,a.kind,a.preview,a.author,a.created,COALESCE(AVG(r.stars),0) AS rating,COUNT(r.stars) AS votes FROM workshop_addons a LEFT JOIN workshop_ratings r ON a.id=r.addon WHERE (?=1 OR NOT EXISTS(SELECT 1 FROM workshop_chunks c WHERE c.addon=a.id AND c.part=-2 AND CAST(c.payload AS INTEGER)>8388608)) GROUP BY a.id ORDER BY a.created DESC,a.id LIMIT 24 OFFSET ?',u.searchParams.get('v')==='2'?1:0,Math.floor(offset)).all();
   return reply({addons:results});
  }
  if(req.method!=='POST')return reply({error:'method not allowed'},405);
  let d;try{d=await body(req)}catch{return reply({error:'invalid or oversized request'},400);}
  if(!d||typeof d!=='object')return reply({error:'invalid request'},400);
  if(['reports','delete'].includes(d.action)){
   if(!await signed(d))return reply({error:'Creator verification required'},403);
   if(d.action==='reports'){
    const {results}=await q('SELECT r.addon,r.reason,r.detail,r.created,a.name FROM workshop_reports r LEFT JOIN workshop_addons a ON a.id=r.addon ORDER BY r.created DESC LIMIT 100').all();
    return reply({reports:results});
   }
   if(!validId(d.id))return reply({error:'invalid id'},400);
   await db.batch([q('DELETE FROM workshop_chunks WHERE addon=?',d.id),q('DELETE FROM workshop_ratings WHERE addon=?',d.id),q('DELETE FROM workshop_addons WHERE id=?',d.id)]);
   return reply({ok:true});
  }
  if(!['upload','upload_begin','upload_parts','upload_finish','rate','report'].includes(d.action))return reply({error:'invalid action'},400);
  if(!validId(d.install))return reply({error:'invalid profile'},400);
  const ip=req.headers.get('CF-Connecting-IP');if(!ip)return reply({error:'missing edge address'},400);
  const hour=Math.floor(Date.now()/3600000), now=Math.floor(Date.now()/1000);
  if(['upload_parts','upload_finish'].includes(d.action)){
   if(!validId(d.id)||!validId(d.token))return reply({error:'invalid upload'},400);
   const {results}=await q('SELECT payload FROM workshop_chunks WHERE addon=? AND part=-1',d.id).all();
   if(!results.length)return reply({error:'upload expired or completed'},404);
   const m=JSON.parse(results[0].payload);
   if(m.token!==d.token||m.install!==d.install||m.ip!==ip||m.expires<now)return reply({error:'invalid or expired upload'},403);
   const count=Math.ceil(m.size/RAW_CHUNK);
   if(d.action==='upload_parts'){
    if(!Number.isInteger(d.start)||d.start<0||!Array.isArray(d.parts)||!d.parts.length||d.parts.length>BATCH||d.start+d.parts.length>count)return reply({error:'invalid parts'},400);
    const queries=[];
    for(let j=0;j<d.parts.length;j++){
     const i=d.start+j,p=d.parts[j],wanted=Math.min(RAW_CHUNK,m.size-i*RAW_CHUNK);
     if(!validB64(p)||p.length!==Math.ceil(wanted/3)*4)return reply({error:'invalid part length'},400);
     const bytes=decode(p);
     if(bytes.length!==wanted||(i===0&&(bytes[0]!==80||bytes[1]!==75)))return reply({error:'invalid package part'},400);
     queries.push(q('INSERT OR IGNORE INTO workshop_chunks VALUES(?,?,?)',d.id,i,p));
    }
    await db.batch(queries);return reply({ok:true});
   }
   const got=await q('SELECT COUNT(*) n FROM workshop_chunks WHERE addon=? AND part>=0 AND part<?',d.id,count).all();
   if(got.results[0].n!==count)return reply({error:'upload incomplete'},409);
   await db.batch([q('INSERT INTO workshop_addons VALUES(?,?,?,?,?,?,?)',d.id,m.name,m.description,m.kind,m.preview,m.author,now),q('INSERT INTO workshop_chunks VALUES(?,?,?)',d.id,-2,String(m.size)),q('DELETE FROM workshop_chunks WHERE addon=? AND part=-1',d.id)]);
   return reply({ok:true,id:d.id});
  }
  const limit=['upload','upload_begin'].includes(d.action)?5:60;
  const rateAction=d.action==='upload_begin'?'upload':d.action;
  const rate=await q('INSERT INTO workshop_limits(ip,hour,kind,count) VALUES(?,?,?,1) ON CONFLICT(ip,hour,kind) DO UPDATE SET count=count+1 WHERE count<?',ip,hour,rateAction,limit).run();
  if(!rate.meta.changes)return reply({error:'slow down'},429);
  await q('DELETE FROM workshop_limits WHERE hour<?',hour-1).run();
  if(d.action==='upload'||d.action==='upload_begin'){
   const name=clean(d.name,80),description=clean(d.description,500),author=clean(d.author,20);
   if(!name||!description||!TYPES.includes(d.kind)||!validB64(d.preview)||d.preview.length>100000)return reply({error:'invalid package or preview'},400);
   const png=decode(d.preview);if(png.length<24||png[0]!==137||png[1]!==80||png[2]!==78||png[3]!==71)return reply({error:'PNG preview required'},400);
   const dims=new DataView(png.buffer);if(dims.getUint32(16)!==320||dims.getUint32(20)!==180)return reply({error:'preview must be 320x180'},400);
   const id=crypto.randomUUID().replaceAll('-','');
   if(d.action==='upload_begin'){
    if(!Number.isInteger(d.size)||d.size<4||d.size>MAX_BYTES)return reply({error:'Package must be no larger than 50 MB'},400);
    // Staging metadata occupies a reserved negative part, never a catalog entry.
    await q("DELETE FROM workshop_chunks WHERE addon IN (SELECT addon FROM workshop_chunks WHERE part=-1 AND CAST(json_extract(payload,'$.expires') AS INTEGER)<?)",now).run();
    const token=crypto.randomUUID().replaceAll('-','');
    await q('INSERT INTO workshop_chunks VALUES(?,?,?)',id,-1,JSON.stringify({token,install:d.install,ip,expires:now+3600,size:d.size,name,description,kind:d.kind,preview:d.preview,author})).run();
    return reply({ok:true,id,token});
   }
   if(!validB64(d.data)||d.data.length>Math.ceil(LEGACY_MAX/3)*4)return reply({error:'invalid package'},400);
   const bytes=decode(d.data);if(bytes.length<4||bytes.length>LEGACY_MAX)return reply({error:'invalid package size'},400);
   if(bytes[0]!==80||bytes[1]!==75)return reply({error:'package must be ZIP'},400);
   const queries=[q('INSERT INTO workshop_addons VALUES(?,?,?,?,?,?,?)',id,name,description,d.kind,d.preview,author,now)];
   for(let i=0;i<d.data.length;i+=CHUNK)queries.push(q('INSERT INTO workshop_chunks VALUES(?,?,?)',id,i/CHUNK,d.data.slice(i,i+CHUNK)));
   await db.batch(queries);return reply({ok:true,id});
  }
  if(!validId(d.id))return reply({error:'invalid id'},400);
  const {results}=await q('SELECT id FROM workshop_addons WHERE id=?',d.id).all();if(!results.length)return reply({error:'not found'},404);
  if(d.action==='rate'&&Number.isInteger(d.stars)&&d.stars>=1&&d.stars<=5){await q('INSERT INTO workshop_ratings VALUES(?,?,?) ON CONFLICT(addon,install) DO UPDATE SET stars=excluded.stars',d.id,d.install,d.stars).run();return reply({ok:true});}
  if(d.action==='report'&&['Inappropriate content','Malicious or broken addon','Copyright','Spam','Other'].includes(d.reason)){await q('INSERT INTO workshop_reports VALUES(?,?,?,?,?) ON CONFLICT(addon,install) DO UPDATE SET reason=excluded.reason,detail=excluded.detail,created=excluded.created',d.id,d.install,d.reason,clean(d.detail,500),now).run();return reply({ok:true});}
  return reply({error:'invalid action'},400);
 }catch{return reply({error:'Workshop unavailable'},503);}
}
