import {workshop} from "./workshop.mjs";
const TTL = 65;
const regions = { AF:'Africa', AN:'Antarctica', AS:'Asia', EU:'Europe', NA:'North America', OC:'Oceania', SA:'South America' };
const reply = (body, status=200) => Response.json(body, {status, headers:{'Cache-Control':'no-store'}});
const validInt = (n, a, b) => Number.isInteger(n) && n>=a && n<=b;
const clean = (s, limit) => typeof s === 'string' ? s.replace(/[\x00-\x1f\x7f]/g,'').trim().slice(0,limit) : '';
export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if(url.pathname === '/workshop') return workshop(req,env);
    if(url.pathname !== '/rooms') return reply({error:'not found'},404);
    const now = Math.floor(Date.now()/1000);
    try {
      if(req.method==='GET') {
        const protocol=Number(url.searchParams.get('protocol'));
        if(!validInt(protocol,1,10000)) return reply({error:'invalid protocol'},400);
        const {results}=await env.DB.prepare('SELECT id,address,port,name,players,mode,map,protocol,country,region FROM rooms WHERE protocol=? AND expires>? ORDER BY players DESC,expires DESC,id LIMIT 200').bind(protocol,now).all();
        return reply({rooms:results});
      }
      if(req.method!=='POST') return reply({error:'method not allowed'},405);
      if(!req.headers.get('content-type')?.includes('application/json')) return reply({error:'JSON required'},415);
      if(Number(req.headers.get('content-length'))>4096) return reply({error:'too large'},413);
      const reader=req.body?.getReader();
      if(!reader) return reply({error:'missing body'},400);
      const decoder=new TextDecoder(); let raw='', bytes=0;
      while(true) { const {done,value}=await reader.read(); if(done) break; bytes+=value.byteLength; if(bytes>4096){await reader.cancel();return reply({error:'too large'},413);} raw+=decoder.decode(value,{stream:true}); }
      raw+=decoder.decode();
      let data; try{data=JSON.parse(raw)}catch{return reply({error:'invalid JSON'},400)}
      if(!data || typeof data!=='object' || !/^[a-f0-9]{32}$/.test(data.id??'') || !/^[a-f0-9]{64}$/.test(data.token??'') || !validInt(data.port,1024,65535) || data.port===24561 || !validInt(data.players,1,4) || ![0,2,4,5].includes(data.mode) || !validInt(data.protocol,1,10000)) return reply({error:'invalid room'},400);
      // Cloudflare supplies the edge-observed address; ignore any claimed address in JSON.
      const address=req.headers.get('CF-Connecting-IP')??'';
      if(!/^[0-9a-f:.]{3,45}$/i.test(address)) return reply({error:'missing edge address'},400);
      const country=/^[A-Z]{2}$/.test(req.cf?.country??'') ? req.cf.country : 'XX';
      const region=regions[req.cf?.continent]??'Unknown';
      const name=clean(data.name,40)||'Delirium'; const map=clean(data.map,64)||'Room';
      // Expire abandoned rooms and bound active entries per public IP. Token never appears in GET.
      await env.DB.prepare('DELETE FROM rooms WHERE expires<=?').bind(now).run();
      const sql=`INSERT INTO rooms(id,token,address,port,name,players,mode,map,protocol,country,region,expires)
        SELECT ?,?,?,?,?,?,?,?,?,?,?,? WHERE (SELECT COUNT(*) FROM rooms WHERE address=? AND expires>?)<8 OR EXISTS(SELECT 1 FROM rooms WHERE id=? AND token=? AND address=?)
        ON CONFLICT(id) DO UPDATE SET address=excluded.address,port=excluded.port,name=excluded.name,players=excluded.players,mode=excluded.mode,map=excluded.map,protocol=excluded.protocol,country=excluded.country,region=excluded.region,expires=excluded.expires WHERE rooms.token=excluded.token`;
      const r=await env.DB.prepare(sql).bind(data.id,data.token,address,data.port,name,data.players,data.mode,map,data.protocol,country,region,now+TTL,address,now,data.id,data.token,address).run();
      if(r.meta.changes!==1) return reply({error:'room limit or ownership conflict'},409);
      return reply({ok:true,ttl:TTL});
    } catch (_) {return reply({error:'directory temporarily unavailable'},503);}
  }
};
