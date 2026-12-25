"""بيقصّر السكتات الطويلة جوه كل جملة (من غير ما يلمس سرعة الكلام) ويظبط توقيت الكلمات. python tools/tighten.py <فولدر الجمل>"""
import glob,json,sys
import numpy as np
from scipy.io import wavfile
for f in sorted(glob.glob(sys.argv[1]+'/*.wav')):
    r,a=wavfile.read(f);h=int(r*.01);x=a.astype(float)/32768;e=np.array([np.sqrt(np.mean(x[i:i+h]**2)) for i in range(0,len(x)-h,h)]);q=e<max(.004,np.percentile(e,95)*.035)
    keep=[];cuts=[];i=0;last=0
    while i<len(q):
        j=i
        while j<len(q) and q[j]:j+=1
        n=(j-i)*.01
        if n>.3 and i>0 and j<len(q):
            w=.3+.22*min(1,(n-.3)/.9);c0=i*.01+w/2;c1=j*.01-w/2;keep.append((last,int(c0*r)));last=int(c1*r);cuts.append((c0,c1))
        i=max(j,i+1)
    keep.append((last,len(a)));fd=int(r*.006);o=None
    for s,t in keep:
        p=a[s:t].astype(float)
        if o is None:o=p
        else:
            k=np.linspace(0,1,fd);o[-fd:]=o[-fd:]*(1-k)+p[:fd]*k;o=np.concatenate([o,p[fd:]])
    M=lambda t:t-sum(max(0,min(t,b)-a_) for a_,b in cuts)
    W=json.load(open(f[:-3]+'json'))
    for w in W:w['start'],w['end']=M(w['start']),M(w['end'])
    json.dump(W,open(f[:-3]+'json','w'),ensure_ascii=False);wavfile.write(f,r,o.astype('int16'));print(f.split('/')[-1],round(len(a)/r,2),'→',round(len(o)/r,2))
