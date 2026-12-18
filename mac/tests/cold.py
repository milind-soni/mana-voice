from pathlib import Path
import json
import os
import struct
import subprocess
import sys
import time
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from benchmark import clip

def send(data):
    proc.stdin.write(struct.pack("<I",len(data))+data)
    proc.stdin.flush()

def read():
    return json.loads(proc.stdout.readline())

def check(name,press):
    send(sample)
    assert read()["ready"]
    result=read()
    assert "won" in result["emphasis"].lower() and len(result['choices'])==15
    print(name,"through first result ms",round((time.monotonic()-press)*1000))

sample=clip("won")
t=time.monotonic()
proc=subprocess.Popen([sys.executable,"-Bu","mac_worker.py"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,
                      env=dict(os.environ,SPEECH_FP16="1",HF_HUB_OFFLINE="1",PYTORCH_ENABLE_MPS_FALLBACK="1"))
try:
    check("Cold, queued before ready",t)
    send(b'\x04')
    time.sleep(3)
    for i in range(2):
        t=time.monotonic()
        send(b'\0')
        check("Resume from standby",t)
        send(b'\0')
        send(sample)
        assert "won" in read()["emphasis"].lower()
        send(b'\x04')
        time.sleep(3)
finally:
    proc.stdin.close()
    proc.wait(timeout=15)
assert proc.returncode==0
print("Passed cold queue, standby, warm-up and exit")
