import hashlib,json,os,re,unicodedata
from collections import Counter
from pathlib import Path
import numpy as np
import torch
os.environ["TOKENIZERS_PARALLELISM"]="false"
from transformers import AutoModel,AutoTokenizer
DIR=Path(__file__).parent/'expressions'
MODEL=DIR.parent/'models/all-MiniLM-L6-v2'
LEVELS=['','gentle','expressive','intense']
def key(s):
    return re.sub(r'\s+','',unicodedata.normalize('NFKC',s)).replace('\ufe0f','')
def core(s):
    return re.sub(r'[\s.。、。゚゙✩━☆✨✧*~⁎!♡♥⋆♪+｡ﾟ○]','',key(s)).replace('•','・').replace('●','・').replace('◕','・')
def eligible(s):
    clean=key(s)
    if len(clean)<4 or len(clean)>18 or len(core(s))<4:return False
    if not re.search(r'[(（༼]',s) or not re.search(r'[)）༽]',s):return False
    if re.search(r'[ァ-ヺー]',re.sub('[ノツロメミ彡]', '', clean)) or re.search('[♻⛑]',s):return False
    if sum(unicodedata.category(c).startswith('M') for c in s)>4:return False
    if re.search(r'[ぁ-ゖ一-龯]|[A-Za-z]{2}|[ァ-ヺ]{2}|[<>]{3}|[🔫🖕💀]',clean):return False
    return not any(unicodedata.category(c) in ['Cc','Cf','Co','Cn','Cs'] for c in s)

features=[
('♡♥❤💕💗💞','heart'),('炎🔥','flames'),('ﾟ゜｡','floating droplets'),('ヾﾉノヽ┗┛╯＼／','waving arms'),
('ᕦᕙᕤᕗ💪','flexed arms'),('งو٩۶','raised fists'),('っづ','reaching hands'),('✩☆✧✨★','sparkles'),
('╬ꐦ','anger mark'),('┻','flipped table'),('ಥT╥இ༎','tearful eyes'),('◉◎⊙ʘ〇','wide eyes'),('≧≦><˃˂','squeezed eyes'),
('｡。','bubbles'),('；;','sweat drop'),('◕●•','round eyes'),('˘︶','closed eyes'),('^＾','happy eyes'),('¬눈￢','side glance'),
('〃⁄','blush'),('ω꒳','cat smile'),('∀▽ᴗᗜ∇','beaming smile'),('´｀ˊˋ','soft eyes'),('◡‿ᵕ','soft smile'),
('дДロ□口','open mouth'),('ε³з','puckered lips'),('︿へ﹏︹','frowning mouth'),('・･','dot eyes'),('♪♫','music'),
('Σ∑','startled movement'),('✿❀','flower'),('✌vV','peace sign'),('✊','punch'),('°º','round marks'),('ᵔ','smiling eyes'),
('̀́','angled eyebrows'),('_','flat mouth'),('ᐛ','goofy grin'),('×','crossed eyes'),('✋','raised hand'),('⭐','star'),
]
extra_features=[
('☕🍵','warm drink'),('⭐🌟🌠','stars'),('🪽ʚɞ','wings'),('👐👏','applause'),('🤝','handshake'),('🙌','hands in the air'),
('☀🌞','sunshine'),('🎊🎉','confetti'),('🎆🎇','fireworks'),('📣','megaphone'),('🎵🎶♫','music notes'),('💦💧','sweat drops'),
('🌷🌸🌹🌼💐','flowers'),('💻⌨','computer'),('👋','wave'),('🫶','love hands'),('💪','biceps'),('😎🕶','shades'),
('⌣⩊','gentle grin'),('ᵒ○◉','big eyes'),('▽▿','broad grin'),('෴','wavy mouth'),('꒦','flowing tears'),
('ᗨᗢ','grinning'),('✎✐','pencil'),('┐┌','shrug'),('⊃⊂','open arms'),('≖ಠ','narrow eyes'),('▽∀','laughing'),
('∩','lifted hands'),('⚡💥','burst'),('ↀฅ','cat paws'),('／╱','slanting arm'),('◜◝','arched eyes'),
('̥͈','shimmering eyes'),('口Д','shouting'),('ε','kiss'),('⚑','flag'),('👍','thumbs up'),('ㆆ','blank stare')
]
def describe(s,extended=False):
    return ', '.join(label for chars,label in (features+extra_features if extended else features) if any(c in s for c in chars)) or 'simple expression'

def collect(target=5000):
    raw=json.loads((DIR/'catalog.json').read_text())
    palette=json.loads((DIR/'palette.json').read_text())
    specs=[]
    primary=(DIR/'meanings.txt').read_text().splitlines()
    for line in primary+(DIR/'extra.txt').read_text().splitlines():
        meta,desc,example=line.split('|')
        style,level,*tags=meta.split()
        specs.append((style,int(level),tags,desc,example))
    groups={tag:i for i,(_,_,tags,_,_) in enumerate(specs) for tag in tags}
    pools=[[] for _ in specs]
    for tag,faces in [('meramera',['(ง🔥Д🔥)ง']),('power',['ᕦ(ò_óˇ)ᕤ']),('love',['(♡‿♡)']),('yatta',['٩(ˊᗜˋ*)و']),('cry',['(╥﹏╥)']),('happy-tears',['ヽ(；▽；)ノ']),('tired',['(－ω－)']),('ho',['( ˘ω˘ )'])]:
        pools[groups[tag]].extend((f,'curated') for f in faces)
    assignment=dict(Upbeat='smile happy waai',Forceful='kiri fight angry',Averse='jitome mukatsuku kuyashii',Tense='sweat aseru scary',Subdued='sad sabishii uwaan',Calm='relax',Curious='hatena',Surprised='surprise',Playful='wink',Affectionate='love',Relieved='yokatta',Shy='shy',Confused='wakaranai',Amused='ahaha')
    for label,tiers in palette.items():
        for tag,faces in zip(assignment[label].split(),tiers,strict=True):
            for face in faces:
                if face in ('ᕦ(ò_óˇ)ᕤ','ヽ(；▽；)ノ'):continue
                if face in ('(づ｡◕‿‿◕｡)づ','(っ˘з(˘⌣˘ )'):
                    pools[groups['hug']].append((face,'curated'))
                    continue
                pools[groups[tag]].append((face,'curated'))
    for i,(_,_,tags,_,_) in enumerate(specs):
        lists=[raw['tags'][tag] for tag in tags]
        for j in range(max(map(len,lists))):
            for ids,tag in zip(lists,tags):
                if j<len(ids):
                    face=raw['faces'][ids[j]]
                    if eligible(face):pools[i].append((face,tag))
    seen=set()
    descriptions=set()
    rows=[]
    while len(rows)<target:
        extended=len(rows)>=1280
        limit=target if extended else min(1280,target)
        count=len(specs) if extended else len(primary)
        n=len(rows)
        for (style,level,tags,desc,example),pool in zip(specs[:count],pools[:count]):
            while pool:
                s,source=pool.pop(0)
                if core(s) in seen:continue
                detail=describe(s,extended)
                text=f"{desc}. {example}. {LEVELS[level].capitalize()} {style}. {detail}."
                if text in descriptions:continue
                descriptions.add(text)
                seen.add(core(s))
                rows.append(dict(face=s,style=style,level=level,meaning=desc,example=example,source=source,description=text))
                break
            if len(rows)>=limit:break
        if n==len(rows):break
    return rows

class Encoder:
    def __init__(self):
        self.tok=AutoTokenizer.from_pretrained(MODEL,local_files_only=True)
        self.model=AutoModel.from_pretrained(MODEL,local_files_only=True,use_safetensors=True).eval()
    @torch.inference_mode()
    def encode(self,texts):
        chunks=[]
        for i in range(0,len(texts),32):
            x=self.tok(texts[i:i+32],padding=True,truncation=True,max_length=256,return_tensors='pt')
            h=self.model(**x).last_hidden_state
            mask=x['attention_mask'][:,:,None]
            pooled=(h*mask).sum(1)/mask.sum(1).clamp_min(1)
            chunks.append(torch.nn.functional.normalize(pooled,dim=-1).numpy())
        return np.concatenate(chunks)
if __name__=='__main__':
    torch.set_num_threads(4)
    rows=collect()
    print(len(rows),Counter(r['style'] for r in rows),flush=True)
    assert len(rows)==len({core(r['face']) for r in rows})==len({r['description'] for r in rows})==5000
    encoder=Encoder()
    vectors=encoder.encode([r['description'] for r in rows])
    assert np.isfinite(vectors).all() and np.allclose(np.linalg.norm(vectors,axis=1),1)
    unique=len(np.unique(vectors,axis=0))
    print(vectors.shape,unique,flush=True)
    assert unique==len(rows)
    examples=list(dict.fromkeys(r['example'] for r in rows))
    prototypes=encoder.encode(examples)
    content=json.dumps(rows,ensure_ascii=False,indent=2).encode()
    (DIR/'faces.json').write_bytes(content)
    np.savez_compressed(DIR/'embeddings.npz',vectors=vectors,examples=examples,prototypes=prototypes,sha256=hashlib.sha256(content).hexdigest(),model=MODEL.name)
