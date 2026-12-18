import torch,json
from ranker import Ranker
from contextual import Context,CASES
from pathlib import Path
torch.set_num_threads(4)
context=Context()
engine=Ranker()
extra=["okay this is fine SWARM IT swarm THE HECK out of it","Swarm EVERYTHING to the maximum capacity!","You swarm it HARD! Keep swarming it! I want EVERYTHING swarmed!","I can't believe it, we lost him.","I can't believe it, we won.","I love this.","Create a new React APPLICATION with TypeScript.","I WANTED the blue one.","I wanted the blue one.","Phew, that was close!","I'm so nervous about tomorrow.","We won the match!","Let's GO, give it everything you've got!","Please, I'm begging you.","I'm proud of you.","I really need a hug.","Ugh, not again.","Thank you so much!","Let's get this over with.","Can you make a happy face icon?"]
rows=[]
try:
    for text in [*extra,*CASES]:
        result=engine.suggest(text,context,sum(w.isupper() and len(w)>1 for w in text.split()))
        rows.append(dict(text=text,**result))
        print(text,result['style'],result['face'] or '-',flush=True)
finally:context.close()
Path('expressions/trials.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2))
