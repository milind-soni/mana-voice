import json
import statistics
import struct
import subprocess
import sys
import time
import wave
import numpy as np

def clip(name):
    with wave.open("examples/"+name+".wav","rb") as audio:
        assert audio.getnchannels()==1 and audio.getsampwidth()==2
        samples=np.frombuffer(audio.readframes(audio.getnframes()),"<i2")
        return struct.pack("<I",audio.getframerate())+(samples.astype("<f4")/32768).tobytes()

def measure():
    samples={name:clip(name) for name in ["love","lost","won","task","wanted"]}
    start=time.perf_counter()
    proc=subprocess.Popen([sys.executable,"-Bu","mac_worker.py"],stdin=subprocess.PIPE,stdout=subprocess.PIPE)
    elapsed=[]
    try:
        assert json.loads(proc.stdout.readline())['ready']
        print("Worker ready ms",round((time.perf_counter()-start)*1000))
        for lap in range(3):
            for name,packet in samples.items():
                start=time.perf_counter()
                proc.stdin.write(struct.pack("<I",len(packet))+packet)
                proc.stdin.flush()
                reply=json.loads(proc.stdout.readline())
                ms=round((time.perf_counter()-start)*1000)
                assert reply.get('raw') and not reply.get('degraded'),reply.get("problem")
                elapsed.append(ms)
                print(name,ms,reply["emphasis"],reply["face"])
        print("Worker milliseconds", "n",len(elapsed),"median",statistics.median(elapsed),"mean",round(statistics.mean(elapsed)),"max",max(elapsed))
    finally:
        proc.stdin.close()
        proc.wait(10)

if __name__=="__main__":
    measure()
