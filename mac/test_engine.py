import json,sys,subprocess,struct,wave,os
import numpy as np
from scipy.signal import resample_poly
p=subprocess.Popen([sys.executable,"-Bu","mac_worker.py"],stdin=subprocess.PIPE,stdout=subprocess.PIPE)
def receive():
    return json.loads(p.stdout.readline())
def send(data):
    p.stdin.write(struct.pack('<I',len(data))+data)
    p.stdin.flush()
    return receive()
try:
    assert receive()['ready']
    for n in [1,2,3]:
        r=send(bytes([n]))
        assert len(r["choices"])==15 and r['face'] and not r['degraded']
        print(r['emphasis'],r['face'],flush=True)
    for rate in (44100,48000):
        with wave.open('examples/won.wav','rb') as f:
            raw=np.frombuffer(f.readframes(f.getnframes()),'<i2').astype('float32')/32768.
        audio=resample_poly(raw,rate,16000).astype('<f4').tobytes()
        r=send(struct.pack('<I',rate)+audio)
        print(rate,r['emphasis'],r['face'],flush=True)
        assert "won" in r["emphasis"].lower()
    assert send(struct.pack('<I',16000)+bytes(64000)).get('problem')
    print('Audio checks passed')
finally:
    p.stdin.close()
    p.wait(8)
