"""بيجهّز صوت الراوي: قص السكوت، تسريع بسيط، ومطابقة كلام السكريبت مع توقيت Whisper.
python tools/voice.py <فولدر الراوي> <سرعة> <أمر ffmpeg...>"""
import json,os,re,subprocess,sys,difflib,tempfile
import numpy as np
from scipy.io import wavfile
H=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..');src,speed,ff=sys.argv[1],float(sys.argv[2]),sys.argv[3:]
# كلام بيكتبه Whisper بشكل تاني
ALIAS={'تساوي':'تسعه','والتساوي':'والتسعه','اربع':'اربعه','24':'اربعه','696':'ستميه','42':'اثنين','نسيوا':'نسوا','تشوفوه':'تشوفه','توقفوه':'توقفه','زاده':'زادو','زادوا':'زادو','وزاده':'وزادو','18':'ثمنطعش','16':'ستطعش','100':'ميه','11':'حدعش','40':'اربعين','2':'اثنين','وسال':'واسال','شيله':'شايله','ياكل':'ياكل','يكون':'ياكل','راتبنا':'راتبنا','ثلاثه':'الثلاثه','عندنه':'عندنا','قائمه':'قايمه','القائمه':'القايمه','مايخلي':'يخلي','557':'خمسميه','29':'تسعه','اتنين':'اثنين','3':'ثلاث'}
def norm(w):
    w=re.sub(r'[^\u0621-\u064A0-9]','',w)
    for a,b in(('أ','ا'),('إ','ا'),('آ','ا'),('ى','ي'),('ة','ه')):w=w.replace(a,b)
    return ALIAS.get(w,w)
res=[]
EP=os.environ.get('EP','');SR=H+'/src/'+(EP+'/' if EP else '');VD='v_'+EP if EP else 'v';os.makedirs(SR,exist_ok=True);os.makedirs(H+'/public/'+VD,exist_ok=True)
LN=EP+'.json' if EP else os.environ.get('LINES','lines.json')  # LINES=outro.json بيضيف على vo.json الموجود
for L in json.load(open(H+'/'+LN,encoding='utf-8')):
    r,a=wavfile.read(f"{src}/{L['id']}.wav");a=a.astype(float);a/=np.abs(a).max()
    n=int(r*.01);e=np.sqrt(np.convolve(a**2,np.ones(n)/n,'same'));on=np.where(e>.02)[0]
    t0=max(0,on[0]/r-.03);t1=min(len(a)/r,on[-1]/r+.10);out=f"{H}/public/{VD}/{L['id']}.wav"
    subprocess.run([*ff,'-y','-v','error','-ss',f'{t0:.3f}','-t',f'{t1-t0:.3f}','-i',os.path.abspath(f"{src}/{L['id']}.wav"),'-af',f'atempo={speed}','-ar','48000',os.path.abspath(out)],check=True)
    r2,b=wavfile.read(out);b=b.astype(float);loud=np.sqrt(np.mean(b[np.abs(b)>300]**2));b=np.tanh(b/loud*.17*1.15)/1.15
    wavfile.write(out,r2,(b*32767*.98).clip(-32767,32767).astype('int16'));dur=len(b)/r2
    j=f"{src}/{L['id']}.json";W=[(norm(x['word']),(x['start']-t0)/speed,(x['end']-t0)/speed) for x in(json.load(open(j)) if os.path.exists(j) else [])]
    T=L['text'].split();N=[norm(x) for x in T];st=[None]*len(T)
    for i,k,m in difflib.SequenceMatcher(None,N,[w[0] for w in W],autojunk=False).get_matching_blocks():
        for q in range(m):st[i+q]=W[k+q][1]
    hit=sum(x is not None for x in st);pos=np.cumsum([0]+[len(x)+1+(3 if re.search(r'[.؟!،]$',x) else 0) for x in T]);known=[(pos[i],s) for i,s in enumerate(st) if s is not None]
    if not known or known[0][0]>0:known=[(0,.03)]+known
    known.append((pos[-1],dur));s=np.maximum.accumulate(np.interp(pos[:-1],[k[0] for k in known],[k[1] for k in known])).clip(0,dur)
    if EP:
        # Whisper بيبدأ الكلمة من أول السكوت اللي قبلها: قدّمها لآخر السكوت
        h2=int(r2*.01);q=np.array([np.sqrt(np.mean(b[k:k+h2]**2)) for k in range(0,len(b)-h2,h2)])<.012;s=s.copy()
        for k in range(len(s)):
            z=int((s[k+1] if k+1<len(s) else dur)*100)-18;m=int(max(0,s[k]-.05)*100);e=None;run=0
            loud=0
            for g in range(m,min(z,len(q))):
                loud+=not q[g]
                run=run+1 if q[g] else 0
                if run>=12:
                    # الكلمة اتقالت فعلاً قبل السكوت؟ سيبها مكانها
                    if e is None and loud>22:break
                    e=g+1
            if e:s[k]=e/100-.02
    words=[dict(w=w,s=round(float(x),3)) for w,x in zip(T,s)];G=[];cur=[]
    for w in words:
        cur.append(w)
        if re.search(r'[.؟!،]$',w['w']) and len(cur)>1 or len(cur)>=5:G.append(cur);cur=[]
    if cur:
        if len(cur)==1 and G:G[-1]+=cur
        else:G.append(cur)
    if EP:
        # كل جملة لوحدها، ومتقسمة بالتساوي على ٥ كلمات بالكتير
        G,cur=[],[]
        for w in words:
            cur.append(w)
            if re.search(r'[.؟!،:]$',w['w']):G.append(cur);cur=[]
        if cur:G.append(cur)
        M=[]
        for g in G:
            if M and len(M[-1])+len(g)<=5 and not re.search(r'[.؟!]$',M[-1][-1]['w']):M[-1]=M[-1]+g
            elif M and len(M[-1])==1 and len(g)<=4:M[-1]=M[-1]+g
            else:M.append(g)
        G=[]
        for g in M:
            n=-(-len(g)//5);B=[len(g)*k//n for k in range(n+1)]
            for k in range(1,n):
                while g[B[k]-1]['w'] in('أبو','وأبو','أم','وأم','من','في','وين'):B[k]-=1
            G+=[g[B[k]:B[k+1]] for k in range(n)]
    res.append(dict(id=L['id'],dur=round(dur,3),words=words,groups=[dict(s=g[0]['s'],words=g) for g in G]));print(L['id'],round(dur,2),f'{hit}/{len(T)} كلمة متطابقة')
if LN=='outro.json':res=[x for x in json.load(open(SR+'vo.json')) if x['id'] not in {y['id'] for y in res}]+res
json.dump(res,open(SR+'vo.json','w',encoding='utf-8'),ensure_ascii=False);print('المجموع',round(sum(x['dur'] for x in res),1))
