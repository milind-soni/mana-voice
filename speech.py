import sys,os,json,time,re
from pathlib import Path
os.environ.update(HF_HUB_OFFLINE="1",TOKENIZERS_PARALLELISM="false",TRANSFORMERS_VERBOSITY="error")
import numpy as np
import torch
from transformers import WhisperConfig
from prowhistress_model import WhiStress
WEIGHTS=Path("models/ProWhistress-en-seed42")
torch.set_num_threads(4)

class Speech:
    def __init__(self):
        self.device=os.getenv("SPEECH_DEVICE","mps" if torch.backends.mps.is_available() else "cpu")
        self.m=WhiStress(config=WhisperConfig(),whisper_backbone_name='models/whisper-small.en',**json.loads((WEIGHTS/'metadata.json').read_text()))
        for module in ['additional_decoder_block','audio_feature_extractor','classifier','ctx_to_model','dec_to_ctx','enc_to_ctx','fusion_gate','stress_encoder']:
            sd=torch.load(WEIGHTS/(module+'.pt'),map_location="cpu",weights_only=True)
            getattr(self.m,module).load_state_dict(sd,strict=True)
        if self.device=="mps" and os.getenv("SPEECH_FP16")=="1":
            self.m.half()
        self.m.to(self.device)
        self.m.eval()
        self.tokenizer=self.m.processor.tokenizer
        self.special=set(self.tokenizer.all_special_ids)

    @torch.inference_mode()
    def words(self,audio):
        if len(audio)<5600 or len(audio)>336000:raise ValueError("Speak for 0.4 to 20 seconds.")
        peak=float(np.abs(audio).max())
        if peak<.002 or np.mean(audio**2)<1e-7:raise ValueError("Too quiet. Try again closer to your microphone.")
        x=self.m.processor.feature_extractor(audio/peak,sampling_rate=16000,return_tensors="pt")["input_features"].to(self.device,dtype=self.m.whisper_model.dtype)
        out=self.m.generate_dual(input_features=x,max_length=160)
        ids=out.preds[0].tolist()
        scores=out.logits[0].float().softmax(-1)[:,1].roll(1).tolist()
        words=[]
        tokens=[]
        for tid,prob in zip(ids,scores):
            if tid in self.special:continue
            text=self.tokenizer.decode([tid])
            if not words or text.startswith(" "):
                words.append(["",0])
                tokens=[]
            tokens.append(tid)
            words[-1][0]=self.tokenizer.decode(tokens)
            if any(t.isalpha() for t in text):
                words[-1][1]=max(prob,words[-1][1])
        if not words:raise ValueError("No words detected. Try again.")
        return words

def format_words(words):
    raw=''.join(w for w,p in words).strip()
    emphasis=''.join(w.upper() if p>=.5 else w for w,p in words).strip()
    return dict(raw=raw,emphasis=emphasis,words=words)

if __name__=="__main__":
    import soundfile as sf
    s=Speech()
    print('Device',s.device,flush=True)
    for file in sys.argv[1:]:
        x,sr=sf.read(file,dtype='float32')
        assert sr==16000
        start=time.monotonic()
        result=s.words(x)
        print(Path(file).name,round(time.monotonic()-start,2),[(w,round(p,3)) for w,p in result],flush=True)
