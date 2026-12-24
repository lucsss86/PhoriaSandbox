// Community packages are untrusted. Never execute them on the directory.
const reply=(data,status=200)=>Response.json(data,{status,headers:{'Cache-Control':'no-store'}});
const MAX_BYTES=8*1024*1024, CHUNK=480000, TYPES=['phoriaaddon','phoriamod','phoriastyle'];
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
 let size=0;const parts=[];const limit=MAX_BYTES*1.4+500000;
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
    const {results}=await q('SELECT payload FROM workshop_chunks WHERE addon=? ORDER BY part',id).all();
    return results.length?reply({data:results.map(x=>x.payload).join('')}):reply({error:'not found'},404);
   }
   const offset=Math.max(0,Math.min(10000,Number(u.searchParams.get('offset'))||0));
   const {results}=await q('SELECT a.id,a.name,a.description,a.kind,a.preview,a.author,a.created,COALESCE(AVG(r.stars),0) AS rating,COUNT(r.stars) AS votes FROM workshop_addons a LEFT JOIN workshop_ratings r ON a.id=r.addon GROUP BY a.id ORDER BY a.created DESC,a.id LIMIT 24 OFFSET ?',Math.floor(offset)).all();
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
  if(!['upload','rate','report'].includes(d.action))return reply({error:'invalid action'},400);
  if(!validId(d.install))return reply({error:'invalid profile'},400);
  const ip=req.headers.get('CF-Connecting-IP');if(!ip)return reply({error:'missing edge address'},400);
  const hour=Math.floor(Date.now()/3600000), now=Math.floor(Date.now()/1000);
  const limit=d.action==='upload'?5:60;
  const rate=await q('INSERT INTO workshop_limits(ip,hour,kind,count) VALUES(?,?,?,1) ON CONFLICT(ip,hour,kind) DO UPDATE SET count=count+1 WHERE count<?',ip,hour,d.action,limit).run();
  if(!rate.meta.changes)return reply({error:'slow down'},429);
  await q('DELETE FROM workshop_limits WHERE hour<?',hour-1).run();
  if(d.action==='upload'){
   const name=clean(d.name,80),description=clean(d.description,500),author=clean(d.author,20);
   if(!name||!description||!TYPES.includes(d.kind)||!validB64(d.data)||d.data.length>Math.ceil(MAX_BYTES/3)*4||!validB64(d.preview)||d.preview.length>100000)return reply({error:'invalid package or preview'},400);
   const bytes=decode(d.data);if(bytes.length<4||bytes.length>MAX_BYTES)return reply({error:'invalid package size'},400);
   if(bytes[0]!==80||bytes[1]!==75)return reply({error:'package must be ZIP'},400);
   const png=decode(d.preview);if(png.length<24||png[0]!==137||png[1]!==80||png[2]!==78||png[3]!==71)return reply({error:'PNG preview required'},400);
   const dims=new DataView(png.buffer);if(dims.getUint32(16)!==320||dims.getUint32(20)!==180)return reply({error:'preview must be 320x180'},400);
   const id=crypto.randomUUID().replaceAll('-','');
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
