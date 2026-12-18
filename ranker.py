import hashlib,json,re
from difflib import SequenceMatcher
import numpy as np
from expression_index import DIR, Encoder,core

CUES={
    'hype':'Fired up, intense rallying cry. Go hard, maximum power, give it everything you have.',
    'celebrate':'Triumph and celebration. We won, we did it, we made it!',
    'joy':'Joy, cheerful happiness, delightful excitement.',
    'love':'Love and affection, cute, caring, sweet or affectionate.',
    'sad':'Sadness, loss or heartbreak. Feeling sad, crying or disappointed.',
    'annoyed':'Annoyed or unimpressed, frustration and irritation.',
    'angry':'Furious shouting, angry and outraged.',
    'surprise':'Wow, genuinely surprised and amazed.',
    'amused':'Playful joking, laughing at something funny.',
    'nervous':'Nervous, worried, afraid or anxious.',
    'pleading':'Pleading, begging or apologizing.',
    'relief':'Relief, relaxed and peaceful. What a relief.',
}
class Ranker:
    def __init__(self):
        content=(DIR/'faces.json').read_bytes()
        self.rows=json.loads(content)
        with np.load(DIR/'embeddings.npz',allow_pickle=False) as f:
            if f['sha256'].item()!=hashlib.sha256(content).hexdigest():
                raise ValueError('Rebuild the expression index.')
            self.vec=f['vectors']
            self.prototypes=f['prototypes']
            by_example={s:i for i,s in enumerate(f['examples'])}
            self.mapping=np.array([by_example[r['example']] for r in self.rows])
        if len(self.vec)!=5000 or len(self.vec)!=len(self.rows) or {r['style'] for r in self.rows}!=set(CUES):
            raise ValueError('Unexpected expression vocabulary.')
        self.enc=Encoder()
        self.cues=dict(zip(CUES,self.enc.encode(list(CUES.values())),strict=True))
        self.level=np.array([r['level'] for r in self.rows])
        self.styles=np.array([r['style'] for r in self.rows])
        self.hearts=np.array([bool(re.search('[♡♥❤]',r['face'])) for r in self.rows])
        self.length_cost=.005*np.array([max(0,len(r["face"])-10) for r in self.rows])
        self.cores=[core(row['face']) for row in self.rows]
        self.curated=np.array([r['source']=='curated' for r in self.rows])
    def suggest(self,text,context,emphases=0):
        style=context.classify(text)
        strong=emphases>=2 or '!' in text and emphases>0
        vector=self.enc.encode([text])[0]
        similarity=np.einsum('ij,j->i',self.vec,vector)
        affinity=np.einsum('ij,j->i',self.prototypes,vector)[self.mapping]
        nearest=int(affinity.argmax())
        nearest_style=self.rows[nearest]['style']
        rally_score=affinity[(self.styles=='hype') & (self.level==3)].max()
        plausible_rally=rally_score>=.22 and rally_score>=affinity[nearest]-.055
        if strong and plausible_rally and style in ('joy','annoyed','celebrate','surprise','plain'):
            if context.rally(text)=='hype':
                style='hype'
        if affinity[nearest]>.59 and style not in ('hype','angry'):
            if nearest_style=='surprise' and style in ('joy','plain') and affinity[nearest]>.62:
                style='surprise'
            elif nearest_style!='surprise' and (style!='celebrate' or nearest_style=='joy'):
                style=nearest_style
        cue=self.cues.get(style,vector)
        strength=3 if strong or style in ('hype','celebrate','angry') else (1 if style=='plain' else 2)
        scores=.46*similarity+.34*affinity+.20*np.einsum('ij,j->i',self.vec,cue)+.17*(self.styles==style)-.033*abs(self.level-strength)+.048*self.curated
        if style=="love" and re.search(r"\b(love|adore|heart)\b",text,re.I):
            scores+=.08*self.hearts
        if style=='hype':
            scores-=.03*self.curated
        scores-=self.length_cost
        if not np.isfinite(scores).all():raise ValueError('Invalid embedding')
        shortlist=[]
        seen={}
        taken=[]
        for i in np.argsort(-scores):
            row=self.rows[i]
            if len(shortlist)>=5 and row['style']!=shortlist[0]['style']:continue
            if seen.get(row['meaning'],0)>=(2 if len(shortlist)<5 else 7):continue
            if any(SequenceMatcher(None,self.cores[i],other).ratio()>.76 for other in taken):continue
            taken.append(self.cores[i])
            if not shortlist:best=i
            seen[row['meaning']]=seen.get(row['meaning'],0)+1
            close=bool(row['style']==style and scores[best]-scores[i]<.085 and abs(self.level[i]-self.level[best])<=1)
            shortlist.append(dict(face=row['face'],style=row['style'],meaning=row['meaning'],close=close))
            if len(shortlist)==15:break
        auto=style!='plain' and self.styles[best]==style and (affinity[best]>=.34 or similarity[best]>=.35 or style=='hype' and strong)
        if TASK.search(text) or NEGATIVE.search(text) and style in ('joy','love','celebrate','amused','hype'):
            auto=False
        return dict(style=style,face=shortlist[0]['face'] if auto else '',suggested=shortlist[0]['face'],matches=shortlist[:5],more=shortlist[5:])

TASK=re.compile(r"^(?:please |can you |could you |would you |let.s )?(?:make|write|explain|show|update|change|rewrite|summari[sz]e|create|build|send|open|edit|fix|add|translate|print|deploy|generate|tell me|design|move|run|remove|rename|check)\b",re.I)
NEGATIVE=re.compile(r"\b(?:not|never|don.t|didn.t|hate|lost|failed|broken|broke|sad|upset|angry)\b",re.I)
