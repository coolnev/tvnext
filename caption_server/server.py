"""Private, one-stream TVNext EN-RU pilot. In-memory audio only."""
from collections import deque
import asyncio, hmac, os, re, time, zlib
from contextlib import asynccontextmanager
from pathlib import Path
import numpy as np
from fastapi import FastAPI, Request, HTTPException
from faster_whisper import WhisperModel
import ctranslate2
import sentencepiece

ROOT = Path(os.getenv("MODEL_DIR", "/opt/tvnext-captions/models"))
MAX_PCM = 55*3200
RATE = 16000
THREADS = max(1,min(16,int(os.getenv("THREADS","4"))))

class Engine:
    def __init__(self):
        self.asr = WhisperModel(str(ROOT/"base.en"), device="cpu", compute_type="int8",
                                cpu_threads=THREADS, local_files_only=True)
        self.tok=sentencepiece.SentencePieceProcessor(model_file=str(ROOT/"m2m/spm.128k.model"))
        self.mt=ctranslate2.Translator(str(ROOT/"m2m"),device="cpu",compute_type="int8",
                                      intra_threads=THREADS)
        self.last = None

    def translate(self, text):
        tokens=["__en__"]+self.tok.encode(text,out_type=str)
        result=self.mt.translate_batch([tokens],target_prefix=[["__ru__"]],beam_size=3,
                    max_decoding_length=min(96,2*len(tokens)+10),no_repeat_ngram_size=4)
        return self.tok.decode(result[0].hypotheses[0][1:]).strip()[:400]

    def process(self, pcm, session, seq, overlap):
        start=time.monotonic()
        prev=self.last
        paired=prev and prev[0]==session and prev[1]+1==seq and start-prev[2]<16
        audio=np.frombuffer(pcm,dtype="<i2").astype(np.float32)/32768
        if np.max(np.abs(audio))<0.003: return {"text":""}
        if paired:
            audio=np.concatenate((prev[4],audio[overlap:]))
        segments,_=self.asr.transcribe(audio,language="en",beam_size=2,temperature=0.0,
                      word_timestamps=True,condition_on_previous_text=False,
                      no_repeat_ngram_size=5,max_new_tokens=60,
                      vad_filter=True,vad_parameters=dict(min_silence_duration_ms=350,speech_pad_ms=200))
        words=[w for seg in segments for w in (seg.words or [])]
        # An isolated zero-duration word can be genuine; runs at the very
        # end of a clip are often invented by the recognizer.
        while words and words[-1].end<=words[-1].start:
            words.pop()
        if paired:
            # Drop the already translated prefix, but retain words at a cut.
            edge=len(prev[4])/RATE
            words=[w for w in words if w.end>edge-0.65]
            norm=lambda s: re.findall(r"[a-z0-9']+",s.lower())
            old=norm(prev[3])
            early=[w for w in words if w.start < edge+0.2]
            for i in range(len(early),0,-1):
                prefix=norm(" ".join(w.word for w in early[:i]))
                if prefix and old[-len(prefix):]==prefix:
                    words=words[i:]
                    break
            else:
                words=[w for w in words if w.end>edge+0.04]
        en="".join(w.word for w in words).strip()[:360]
        if paired and len(prev)>5 and prev[5]:
            en=(prev[5]+" "+en).strip()
        full=en
        pending=""
        parts=re.split(r"(?<=[.!?])\s+",en)
        if len(parts)>1 and not en.endswith((".", "!", "?")) and len(parts[-1].split())<=3:
            pending=parts.pop()
            en=" ".join(parts)
        en=en[:1].upper()+en[1:]
        mid=time.monotonic()
        if not en: return {"text":""}
        ru=self.translate(en)
        stop=time.monotonic()
        self.last=(session,seq,stop,full,audio[-38400:].copy(),pending)
        return {"text":ru,"speech_ms":round(1000*(mid-start)),"translation_ms":round(1000*(stop-mid))}

engine=None
token=""
busy=asyncio.Lock()
samples=deque(maxlen=30)

@asynccontextmanager
async def lifespan(app):
    global engine,token
    token=Path(os.environ["KEY_FILE"]).read_text().strip()
    if not re.fullmatch("[0-9]{16}",token): raise ValueError("Invalid server configuration")
    engine=Engine()
    async def expire():
        while True:
            await asyncio.sleep(4)
            if engine.last and time.monotonic()-engine.last[2]>=16: engine.last=None
    cleanup=asyncio.create_task(expire())
    try: yield
    finally: cleanup.cancel()

app=FastAPI(lifespan=lifespan,docs_url=None,redoc_url=None,openapi_url=None)

def authorize(req):
    if not token or not hmac.compare_digest(req.headers.get("authorization","").encode(),("Bearer "+token).encode()):
        raise HTTPException(401)

@app.get("/ready")
async def ready(req: Request):
    authorize(req)
    return {"text":"ready"}

def decode(raw):
    obj=zlib.decompressobj()
    try: pcm=obj.decompress(raw, MAX_PCM+1)
    except zlib.error: raise HTTPException(400)
    if not obj.eof or obj.unused_data or len(pcm)>MAX_PCM or len(pcm)<3200 or len(pcm)%3200:
        raise HTTPException(400)
    return pcm

@app.get("/stats")
async def stats(req: Request):
    authorize(req)
    return {"recent_speech_clips":len(samples),
            "average_ms":round(sum(ms for ms,_ in samples)/max(1,len(samples))),
            "slower_than_live":sum(ms>span for ms,span in samples)}

@app.post("/translate")
async def translate(req: Request):
    authorize(req)
    sid=req.headers.get("x-session","")
    if not re.fullmatch(r"[a-f0-9-]{36}",sid): raise HTTPException(400)
    try:
        seq=int(req.headers["x-sequence"])
        overlap=int(req.headers["x-overlap"])
        size=int(req.headers["content-length"])
    except (ValueError, KeyError): raise HTTPException(400)
    if seq<0 or overlap not in (0,9600) or not 1<=size<=MAX_PCM+1024: raise HTTPException(413)
    if "transfer-encoding" in req.headers: raise HTTPException(400)
    if busy.locked(): raise HTTPException(429)
    try: raw=await asyncio.wait_for(req.body(),6)
    except asyncio.TimeoutError: raise HTTPException(408)
    if len(raw)!=size: raise HTTPException(400)
    pcm=decode(raw)
    if busy.locked(): raise HTTPException(429)
    async with busy:
        result=await asyncio.to_thread(engine.process,pcm,sid,seq,overlap)
        if "speech_ms" in result:
            samples.append((result["speech_ms"]+result["translation_ms"],(len(pcm)//2-overlap)/16))
        return result
