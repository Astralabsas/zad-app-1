"""بيقسم تسجيل واحد كامل لجمل السكريبت، عند أطول سكوت بين كل جملتين.
python tools/split_take.py <take.wav> <take.json بتوقيت Whisper> <فولدر الناتج>"""
import json,os,re,sys,difflib
import numpy as np
from scipy.io import wavfile
H=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..');wav,js,out=sys.argv[1:4]
# كلام بيكتبه Whisper بشكل تاني
ALIAS={'تساوي':'تسعه','والتساوي':'والتسعه','اربع':'اربعه','24':'اربعه','696':'ستميه','42':'اثنين','نسيوا':'نسوا','تشوفوه':'تشوفه','توقفوه':'توقفه','زاده':'زادو','زادوا':'زادو','وزاده':'وزادو','18':'ثمنطعش','16':'ستطعش','100':'ميه','11':'حدعش','40':'اربعين','2':'اثنين','وسال':'واسال','شيله':'شايله','ياكل':'ياكل','يكون':'ياكل','راتبنا':'راتبنا','ثلاثه':'الثلاثه','عندنه':'عندنا','قائمه':'قايمه','القائمه':'القايمه','مايخلي':'يخلي','557':'خمسميه','29':'تسعه','اتنين':'اثنين','3':'ثلاث'}
def norm(w):
    w=re.sub(r'[^\u0621-\u064A0-9]','',w)
    for a,b in(('أ','ا'),('إ','ا'),('آ','ا'),('ى','ي'),('ة','ه')):w=w.replace(a,b)
    return ALIAS.get(w,w)
L=json.load(open(H+'/'+os.environ.get('LINES','lines.json'),encoding='utf-8'));W=json.load(open(js));r,a=wavfile.read(wav);a=a.astype(float)/32768
S=[(norm(w),k) for k,l in enumerate(L) for w in l['text'].split()];hit={}
for i,j,m in difflib.SequenceMatcher(None,[s[0] for s in S],[norm(w['word']) for w in W],autojunk=False).get_matching_blocks():
    for q in range(m):hit[i+q]=j+q
hop=int(r*.01);e=np.array([np.sqrt(np.mean(a[i:i+hop]**2)) for i in range(0,len(a)-hop,hop)]);quiet=e<max(.004,np.percentile(e,95)*.035)
cuts=[0.]
for k in range(len(L)-1):
    lo=max(cuts[-1]+.35,W[max(j for i,j in hit.items() if S[i][1]==k)]['start']);hi=W[min(j for i,j in hit.items() if S[i][1]==k+1)]['end']
    best=(0,None);n=int(lo*100)
    while n<int(hi*100) and n<len(quiet):
        m=n
        while m<len(quiet) and m<int(hi*100) and quiet[m]:m+=1
        if m-n>best[0]:best=(m-n,(n+m)/200)
        n=max(m,n+1)
    print(f"{L[k]['id']} ← {best[0]*10}ms سكوت عند {best[1]}");cuts.append(best[1])
cuts.append(len(a)/r);os.makedirs(out,exist_ok=True)
for k,l in enumerate(L):
    s,f=cuts[k],cuts[k+1];wavfile.write(f"{out}/{l['id']}.wav",r,(a[int(s*r):int(f*r)]*32767).astype('int16'))
    json.dump([dict(word=w['word'],start=w['start']-s,end=w['end']-s) for w in W if s-.05<=w['start']<f],open(f"{out}/{l['id']}.json",'w'),ensure_ascii=False)
