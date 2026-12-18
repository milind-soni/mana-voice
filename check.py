import json,sys,wave
from pathlib import Path
from urllib.request import Request,urlopen
from urllib.error import HTTPError
host=sys.argv[1].rstrip('/')
assert host.startswith('http://127.0.0.1:')
def post(data,origin=host):
    req=Request(host+'/dictate',data=data,headers={'Origin':origin,'Content-Type':'application/octet-stream'})
    with urlopen(req,timeout=45) as r:
        return json.load(r)
for name in ('won','lost','love','task','swarm1','swarm2','wanted','blue'):
    if name.startswith("swarm") and not Path("examples/"+name+".wav").exists():continue
    with wave.open("examples/"+name+".wav","rb") as wav:
        result=post(wav.readframes(wav.getnframes()))
    print(name,result['emphasis'],result['face'],result['asr_ms'],result['qwen_ms'],flush=True)
    assert not result['error']
    assert result['raw'].casefold()==result['emphasis'].casefold()
    if name in ('task','wanted','blue'):assert not result['face']
    if name in ('swarm1','swarm2'):assert "EVERYTHING" in result['emphasis']
    if name=='wanted':assert 'WANTED' in result['emphasis']
    assert len(result["matches"])==5
    assert len({row["face"] for row in result["matches"]+result["more"]})==15
    for case,style in dict(won="celebrate",lost="sad",love="love",swarm1="hype",swarm2="hype").items():
        if name==case:
            assert result["style"]==style and result["face"]==result["matches"][0]["face"]
for origin,code in ((host,400),('https://example.org',403)):
    try:post(bytes(32000),origin)
    except HTTPError as exc:assert exc.code==code
    else:raise AssertionError("Unexpected acceptance")
print('Checks passed')
