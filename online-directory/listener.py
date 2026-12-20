#!/usr/bin/env python3
"""Phoria room directory. Use TLS directly or a trusted reverse proxy."""
import argparse, json, secrets, time, threading, ssl, re, ipaddress
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit, parse_qs
from collections import defaultdict
TTL=65
ROOMS={}
LOCK=threading.Lock()
RATE=defaultdict(list)
def prune(now):
    for key in list(ROOMS):
        if ROOMS[key]["expires"]<=now: del ROOMS[key]
    for ip in list(RATE):
        RATE[ip]=[x for x in RATE[ip] if now-x<60]
        if not RATE[ip]: del RATE[ip]
def text(value,maxlen,default):
    return ''.join(c for c in value if c.isprintable()).strip()[:maxlen] or default if isinstance(value,str) else default
def integer(x, lo, hi):
    return type(x) is int and lo<=x<=hi
class Handler(BaseHTTPRequestHandler):
    protocol_version="HTTP/1.0"
    def setup(self):
        super().setup(); self.connection.settimeout(8)
    def reply(self,status,body):
        data=json.dumps(body,separators=(",",":")).encode()
        self.send_response(status); self.send_header("Content-Type","application/json"); self.send_header("Cache-Control","no-store"); self.send_header("Content-Length",str(len(data))); self.end_headers(); self.wfile.write(data)
    def do_GET(self):
        url=urlsplit(self.path)
        if url.path=="/health": return self.reply(200,{"ok":True})
        if url.path!="/rooms": return self.reply(404,{"error":"not found"})
        try: protocol=int(parse_qs(url.query)["protocol"][0])
        except (KeyError,ValueError,IndexError): return self.reply(400,{"error":"invalid protocol"})
        with LOCK:
            prune(time.time())
            rows=[{k:v for k,v in r.items() if k not in ("token","expires")} for r in ROOMS.values() if r["protocol"]==protocol]
        self.reply(200,{"rooms":sorted(rows,key=lambda r:-r["players"])[:200]})
    def do_POST(self):
        if urlsplit(self.path).path!="/rooms":return self.reply(404,{"error":"not found"})
        if "application/json" not in self.headers.get("Content-Type",""):return self.reply(415,{"error":"JSON required"})
        try:
            n=int(self.headers.get("Content-Length","0"))
            if not 0<n<=4096:return self.reply(413,{"error":"invalid body length"})
            d=json.loads(self.rfile.read(n))
            if not isinstance(d,dict):raise ValueError()
        except (ValueError, json.JSONDecodeError,TimeoutError):return self.reply(400,{"error":"invalid room"})
        ip=self.client_address[0]
        # Only accept a forwarded address from an explicitly configured trusted proxy.
        if ip in self.server.trusted_proxies:
            try:ip=str(ipaddress.ip_address(self.headers.get("X-Real-IP","")))
            except ValueError:return self.reply(400,{"error":"missing trusted proxy address"})
        if not isinstance(d.get("id"),str) or not re.fullmatch(r"[a-f0-9]{32}",d["id"]) or not isinstance(d.get("token"),str) or not re.fullmatch(r"[a-f0-9]{64}",d["token"]) or not integer(d.get("port"),1024,65535) or d["port"]==24561 or not integer(d.get("players"),1,4) or d.get("mode") not in (0,2,4,5) or not integer(d.get("protocol"),1,10000):return self.reply(400,{"error":"invalid room"})
        now=time.time()
        with LOCK:
            prune(now)
            rates=RATE[ip]
            if len(rates)>=60:return self.reply(429,{"error":"rate limited"})
            rates.append(now)
            old=ROOMS.get(d["id"])
            if old and not secrets.compare_digest(old["token"],d["token"]):return self.reply(409,{"error":"ownership conflict"})
            if not old and (len(ROOMS)>=5000 or sum(r["address"]==ip for r in ROOMS.values())>=8):return self.reply(409,{"error":"room limit"})
            ROOMS[d["id"]]={"id":d["id"],"token":d["token"],"address":ip,"port":d["port"],"name":text(d.get("name"),40,"Phoria"),"players":d["players"],"mode":d["mode"],"map":text(d.get("map"),64,"Room"),"protocol":d["protocol"],"country":"XX","region":"Unknown","expires":now+TTL}
        return self.reply(200,{"ok":True,"ttl":TTL})
def main():
    p=argparse.ArgumentParser();p.add_argument("--bind",default="127.0.0.1");p.add_argument("--port",type=int,default=8443);p.add_argument("--cert");p.add_argument("--key");p.add_argument("--trusted-proxy",action="append",default=[]);a=p.parse_args()
    if bool(a.cert)!=bool(a.key):p.error("provide cert and key together")
    if not a.cert and a.bind not in ("127.0.0.1","::1"):p.error("public bind requires TLS certificate")
    server=ThreadingHTTPServer((a.bind,a.port),Handler);server.trusted_proxies=set(a.trusted_proxy)
    if a.cert:
        ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);ctx.load_cert_chain(a.cert,a.key);server.socket=ctx.wrap_socket(server.socket,server_side=True)
    print(f"Phoria directory listening on {a.bind}:{a.port}",flush=True);server.serve_forever()
if __name__=="__main__":main()
