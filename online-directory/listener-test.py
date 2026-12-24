import unittest, threading, urllib.request, urllib.error, json
import listener
class DirectoryTest(unittest.TestCase):
 def test_lifecycle(self):
  listener.ROOMS.clear(); listener.RATE.clear()
  s=listener.ThreadingHTTPServer(("127.0.0.1",0),listener.Handler);s.trusted_proxies=set()
  threading.Thread(target=s.serve_forever,daemon=True).start()
  url=f"http://127.0.0.1:{s.server_port}/rooms"
  d=dict(id="a"*32,token="b"*64,port=24560,players=2,mode=5,protocol=6,name="Fred",map="Room")
  def post(data):return json.load(urllib.request.urlopen(urllib.request.Request(url,data=json.dumps(data).encode(),headers={"Content-Type":"application/json"})))
  try:
   self.assertTrue(post(d)["ok"])
   data=json.load(urllib.request.urlopen(url+"?protocol=6"))["rooms"]
   self.assertEqual(len(data),1);self.assertNotIn("token",data[0]);self.assertEqual(data[0]["address"],"127.0.0.1")
   self.assertEqual(json.load(urllib.request.urlopen(url+"?protocol=5"))["rooms"],[])
   with self.assertRaises(urllib.error.HTTPError) as e:post({**d,"token":"c"*64})
   self.assertEqual(e.exception.code,409)
   listener.ROOMS[d["id"]]["expires"]=0
   self.assertEqual(json.load(urllib.request.urlopen(url+"?protocol=6"))["rooms"],[])
  finally:s.shutdown();s.server_close()
if __name__=="__main__":unittest.main()
