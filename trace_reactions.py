from ranker import Ranker
from contextual import Context
import numpy as np, torch
torch.set_num_threads(4)
c=Context()
r=Ranker()
lines=["Wow THIS IS so GOOD","Wow this is so good","Wow, this is SO GOOD!","This is SO GOOD","I LOVE THIS","This was SO FUNNY","What a BEAUTIFUL DAY","This IS AMAZING", "THIS IS SO CUTE", "OH MY GOD","I'M SO HAPPY", "This is PERFECT", "I can't believe how good this is!", "okay this is fine SWARM IT swarm THE HECK out of it","You swarm it HARD! Keep swarming it! I want EVERYTHING swarmed!","Swarm EVERYTHING to the maximum capacity!", "Let's GO, give it everything you've got!", "I am SO SAD", "I REALLY MISS YOU", "This is NOT good", "Make ONLY the button BLUE"]
try:
 for text in lines:
    f=r.suggest(text,c,sum(w.isupper() for w in text.split()))
    if text.startswith("Wow"):assert f["style"]=="joy" and f["face"] and "🔥" not in f["face"]
    if "swarm" in text.lower():assert f["style"]=="hype" and f["face"]
    print(text,f['style'],f['face'],[m['face'] for m in f['matches'] if m['close']],flush=True)
finally:c.close()
