import sys
import gc
import json
import signal
import select
import time
from math import gcd
import struct
import wave
from pathlib import Path
from contextual import Context

def emit(**record):
    print(json.dumps(record,ensure_ascii=False),flush=True)

def convert(samples,rate):
    import numpy as np
    from scipy.signal import resample_poly
    if not 8000<=rate<=384000 or len(samples)>rate*21:
        raise ValueError("Check the microphone format.")
    if len(samples)<int(.35*rate):
        raise ValueError("Hold both keys a little longer.")
    if not np.isfinite(samples).all():
        raise ValueError("Invalid microphone signal.")
    if rate!=16000:
        div=gcd(rate,16000)
        samples=resample_poly(samples,16000//div,rate//div)
    return (np.clip(samples,-1,1)*32767).astype('<i2').tobytes()

def process(buf):
    import app
    import numpy as np
    if len(buf)==1 and buf[0] in (1,2,3):
        path=Path("examples")/["","love.wav","swarm1.wav","won.wav"][buf[0]]
        if buf[0]==2 and not path.exists():path=Path("examples/lost.wav")
        with wave.open(str(path),"rb") as f:
            pcm=f.readframes(f.getnframes())
    else:
        rate=struct.unpack("<I",buf[:4])[0]
        pcm=convert(np.frombuffer(buf[4:],dtype='<f4'),rate)
    result=app.interpret(pcm)
    return dict(raw=result["raw"],emphasis=result["emphasis"],face=result["face"],
        choices=result["matches"]+result.get("more",[]),degraded=result["error"])

def load_models():
    context=Context(wait=False)
    import app
    app.context=context
    app.speech=app.Speech()
    app.ranker=app.Ranker()
    context.wait_ready()
    if not select.select([sys.stdin],[],[],0)[0]:
        process(bytes([1]))
    emit(ready=True)

def release_models():
    import app
    import torch
    import atexit
    app.context.close()
    atexit.unregister(app.context.close)
    app.context=app.speech=app.ranker=None
    gc.collect()
    if torch.backends.mps.is_available():
        torch.mps.empty_cache()

def main():
    signal.signal(signal.SIGTERM,lambda *_:sys.exit(0))
    load_models()
    resident=True
    last_run=time.monotonic()
    while True:
        header=sys.stdin.buffer.read(4)
        if len(header)!=4:return
        n=struct.unpack('<I',header)[0]
        if n>33000000:return
        buf=sys.stdin.buffer.read(n)
        if len(buf)!=n:return
        if buf==b'\x04':
            if resident:
                release_models()
                resident=False
            continue
        if not resident:
            load_models()
            resident=True
            last_run=time.monotonic()
        if buf==b'\0':
            if time.monotonic()-last_run>=60 and not select.select([sys.stdin],[],[],0)[0]:
                process(bytes([1]))
                last_run=time.monotonic()
            continue
        try:emit(**process(buf))
        except ValueError as e:emit(problem=str(e)[:90])
        except Exception:emit(problem="Couldn’t transcribe. Try a shorter phrase.")
        else:last_run=time.monotonic()

if __name__=="__main__":
    main()
