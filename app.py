import http.server,json,os,sys,threading,time,webbrowser,re,signal
from pathlib import Path
import numpy as np
from speech import Speech,format_words
from contextual import Context
from ranker import Ranker
ROOT=Path(__file__).parent
LOCK=threading.Lock()
FILES={"/":("index.html","text/html; charset=utf-8"),"/mic.js":("mic.js","text/javascript"),"/ui.js":("ui.js","text/javascript")}
for name in ("blue","wanted","love","task","swarm1","swarm2","won","lost"):
    FILES["/"+name+".wav"]=("examples/"+name+".wav","audio/wav")

def interpret(data):
    t=time.monotonic()
    audio=np.frombuffer(data,dtype='<i2').astype('float32')/32768.
    result=format_words(speech.words(audio))
    t1=time.monotonic()
    try:
        result.update(ranker.suggest(result['emphasis'],context,sum(score>=.5 for _,score in result['words'])))
        result['error']=False
    except (OSError,ValueError,KeyError,IndexError):
        result.update(style="plain",face="",suggested="",matches=[],error=True)
    result.update(asr_ms=round(1000*(t1-t)),qwen_ms=round(1000*(time.monotonic()-t1)))
    return result

class Local(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, data, code=200, mime="application/json"):
        self.send_response(code)
        self.send_header("Content-Type", mime)
        self.send_header("Permissions-Policy", "microphone=(self)")
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Content-Security-Policy", "default-src 'self'; style-src 'unsafe-inline'; script-src 'self' 'unsafe-inline'; media-src 'self' blob:; img-src data:; frame-ancestors 'none'")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.headers.get("Host") != host or self.path not in FILES:
            return self.send(b"{}", 404)
        path, mime = FILES[self.path]
        self.send((ROOT / path).read_bytes(), 200, mime)

    def do_POST(self):
        if (self.path!="/dictate" or self.headers.get("Host")!=host or self.headers.get("Origin")!="http://"+host or self.headers.get("Content-Type")!="application/octet-stream"):
            return self.send(b"{}",403)
        try:
            length=int(self.headers.get("Content-Length","0"))
            if length<2 or length%2 or length>672000:raise ValueError("Choose up to 20 seconds of speech.")
            buf=self.rfile.read(length)
            with LOCK:
                result=interpret(buf)
        except ValueError as exc:
            return self.send(json.dumps(dict(error=str(exc))).encode(),400)
        except Exception as exc:
            print("Inference error:",type(exc).__name__,flush=True)
            return self.send(b'{"error":"Local transcription failed. Try again with a shorter clip."}',500)
        self.send(json.dumps(result).encode())

if __name__=="__main__":
    signal.signal(signal.SIGTERM,lambda *_:sys.exit(0))
    context=Context()
    speech=Speech()
    ranker=Ranker()
    import wave
    with wave.open("examples/love.wav","rb") as warm:
        interpret(warm.readframes(warm.getnframes()))
    with http.server.ThreadingHTTPServer(("127.0.0.1",int(os.getenv("INFLECTION_PORT","0"))),Local) as server:
        host="127.0.0.1:"+str(server.server_port)
        url="http://"+host+"/"
        print(url,flush=True)
        if "--test" not in sys.argv:webbrowser.open(url)
        print("Leave this window open. Press Control-C to quit.",flush=True)
        try:server.serve_forever()
        except KeyboardInterrupt:pass
