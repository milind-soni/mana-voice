import getpass, http.client,json
from contextual import CASES,PROMPT,LABELS
key=getpass.getpass("Temporary Cerebras key (hidden) ")
conn=http.client.HTTPSConnection("api.cerebras.ai",timeout=40)
examples=CASES[:14]
data=dict(model="qwen-3.8-27b",max_completion_tokens=1024,temperature=0.2,top_p=1,stream=False,reasoning_effort="medium",messages=[dict(role='system',content=PROMPT+"For this batch, output a JSON array with one label per message, in input order. No commentary."),dict(role="user",content=json.dumps(examples))])
conn.request("POST","/v1/chat/completions",json.dumps(data),{"Authorization":"Bearer "+key,"Content-Type":"application/json"})
del key
response=conn.getresponse()
print('HTTP',response.status)
try:
    payload=json.load(response)
    if response.status!=200:
        print('Error code',str(payload.get("error",{}).get("code","unknown"))[:40])
    else:
        content=payload["choices"][0]["message"]["content"]
        result=json.loads(content[content.index('['):content.rindex(']')+1])
        if len(result)==len(examples) and all(r in LABELS for r in result):
            for line,label in zip(examples,result):print(line,label)
        else:print('Invalid batch')
except Exception:print("No valid label array returned.")
finally:conn.close()
