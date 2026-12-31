"""Run locally inside the project venv. No TV, network or model downloads needed."""
import unittest, zlib, asyncio, uuid, time
from types import SimpleNamespace
import server
from fastapi import HTTPException
from starlette.requests import Request

class TestApi(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        server.token="0"*16
        server.engine=SimpleNamespace(process=lambda *args: {"text":"ok"})
        self.pcm=b"\0"*176000
        self.buf=zlib.compress(self.pcm)

    def req(self, **kw):
        h={"authorization":"Bearer "+server.token,"content-length":str(len(self.buf)),
           "x-session":str(uuid.uuid4()),"x-sequence":"0","x-overlap":"0"}
        h.update(kw)
        async def receive(): return dict(type="http.request",body=self.buf)
        return Request({"type":"http","headers":[(k.encode(),v.encode()) for k,v in h.items()]},receive)
    async def test_auth(self):
        with self.assertRaises(HTTPException) as ex: await server.translate(self.req(authorization="wrong"))
        self.assertEqual(ex.exception.status_code,401)
        self.assertEqual(await server.ready(self.req()),{"text":"ready"})
    async def test_body(self):
        self.assertEqual(await server.translate(self.req()),{"text":"ok"})
        for raw in [zlib.compress(self.pcm+b"\0"*3200),self.buf+b"bad",self.buf[:-1],b"bad"]:
            with self.assertRaises(HTTPException): server.decode(raw)
    async def test_headers(self):
        for item in [{"x-overlap":"2"},{"x-session":"a"},{"content-length":"9999999"}]:
            with self.assertRaises(HTTPException): await server.translate(self.req(**item))
    async def test_busy(self):
        async with server.busy:
            with self.assertRaises(HTTPException) as ex: await server.translate(self.req())
            self.assertEqual(ex.exception.status_code,429)
    def test_overlap(self):
        obj=object.__new__(server.Engine)
        obj.last=("one",1,time.monotonic(),"last night",server.np.zeros(9600))
        words=[SimpleNamespace(start=0.1,end=0.55,word=" night"),SimpleNamespace(start=1,end=1.3,word=" again")]
        obj.asr=SimpleNamespace(transcribe=lambda *a,**kw:([SimpleNamespace(words=words)],None))
        obj.translate=lambda s:s
        self.assertEqual(obj.process(b"\1"*3200,"one",2,9600)["text"],"Again")
        self.assertEqual(obj.process(b"\1"*3200,"two",3,9600)["text"],"Night again")
if __name__=="__main__": unittest.main()
