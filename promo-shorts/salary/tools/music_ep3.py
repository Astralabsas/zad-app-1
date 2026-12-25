"""موسيقى الحلقة ٣: لغز ليلي هادي (بيانو مكتوم، عود، وتريات، دقة ساعة) وبعدين دفا. متولّدة بالكود، أصلية. python tools/music_ep3.py"""
import numpy as np,os
from scipy.io import wavfile
from scipy.signal import butter,lfilter,fftconvolve
R=44100;rng=np.random.default_rng(11);O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','public','s','')
t=lambda d:np.arange(int(d*R))/R
def lp(x,f):b,a=butter(2,f/(R/2));return lfilter(b,a,x)
def bp(x,lo,hi):b,a=butter(2,[lo/(R/2),hi/(R/2)],'band');return lfilter(b,a,x)
hz=lambda s:146.83*2**(s/12)
def piano(f,d=3.2):
    x=t(d);y=sum(np.sin(2*np.pi*f*k*(1+.0004*k*k)**.5*x+rng.uniform(0,6))*np.exp(-(1.1+.55*k)*x)/k**1.5 for k in range(1,8))
    return lp(y*np.minimum(1,x/.006),2600)*np.minimum(1,(d-x)/.2)
def oud(f,d=1.6,br=.45):
    N=int(R/f);n=int(d*R);ex=np.zeros(n);ex[:N]=lfilter([1-br],[1,-br],rng.uniform(-1,1,N));a=np.zeros(N+2);a[0]=1;a[N]=a[N+1]=-.4985
    y=lfilter([1],a,ex);return y/(np.abs(y).max()+1e-9)*np.minimum(1,(n-np.arange(n))/(.08*R))
def strings(f,d):
    x=t(d);y=0
    for c in(-7,-3,2,6):
        ph=2*np.pi*f*2**(c/1200)*x+.12*np.sin(2*np.pi*(4.6+c*.05)*x+c);y=y+sum(np.sin(k*ph)/k for k in range(1,9))
    e=np.minimum(1,x/1.4)*np.minimum(1,(d-x)/1.6);return lp(y,1100)*e/6
def add(T,s,at,g,pan=0):
    i=int(at*R)
    if i<len(T):s=s[:len(T)-i];T[i:i+len(s),0]+=s*g*(1-pan)**.5;T[i:i+len(s),1]+=s*g*(1+pan)**.5
def room(T,sec,wet):
    x=t(sec);out=T.copy()
    for c in(0,1):
        ir=lp(rng.normal(0,1,len(x)),4200)*np.exp(-5.2*x/sec);ir/=np.sqrt((ir**2).sum());out[:,c]+=fftconvolve(T[:,c],ir)[:len(T)]*wet
    return out
def tick():x=t(.05);return bp(rng.normal(0,1,len(x)),2500,7000)*np.exp(-120*x)
def heart():x=t(.5);return np.sin(2*np.pi*(48*x+1.6*(1-np.exp(-30*x))))*np.exp(-9*x)
def save(n,T,p=.8):T=T/np.abs(T).max()*p;wavfile.write(O+n+'.wav',R,(T*32767).astype('int16'))
def case(sec):
    b=60/72;bar=4*b;T=np.zeros((int(sec*R),2));ch=[[-12,3,7],[-12,1,8],[-14,2,5],[-17,1,5]]
    ml=[[(0,12),(1.5,15),(2.5,14)],[(0,13),(2,12),(3,8)],[(0,10),(1.5,14),(3,17)],[(0,13),(1,12),(2.5,7)]]
    for k in range(int(sec/bar)+1):
        o=k*bar
        for n,s in enumerate(ch[k%4]):add(T,strings(hz(s),bar+1.5),o,.16,(n-1)*.5)
        for at,s in ml[k%4]:add(T,piano(hz(s)),o+at*b,.42,.2);add(T,piano(hz(s-12)),o+at*b,.12,-.2)
        if k%2:add(T,oud(hz(ml[k%4][0][1]-12)),o+3.5*b,.2,-.5)
        for i in range(8):add(T,tick(),o+i*b/2,.07 if i%2 else .13,.45 if i%2 else -.45)
        add(T,heart(),o,.75);add(T,heart(),o+.33*b,.45);add(T,heart(),o+2*b,.55)
    return room(T,2.6,.5)
def warm(sec):
    b=60/80;bar=4*b;T=np.zeros((int(sec*R),2));ch=[[-12,0,4,7],[-8,-1,4,7],[-7,0,5,9],[-5,2,7,11]]
    ml=[[(0,12),(1,16),(2,19),(3.5,16)],[(0,14),(1.5,11),(3,16)],[(0,17),(1,21),(2,19),(3,17)],[(0,14),(1.5,19),(3,14)]]
    for k in range(int(sec/bar)+1):
        o=k*bar
        for n,s in enumerate(ch[k%4]):add(T,strings(hz(s),bar+1.5),o,.17,(n-1.5)*.4)
        for at,s in ml[k%4]:add(T,oud(hz(s)),o+at*b,.36,-.25);add(T,piano(hz(s)),o+at*b,.26,.25)
        for i in range(8):add(T,piano(hz(ch[k%4][1+i%3]),1.2),o+i*b/2,.1,.4)
        for at in(0,2.5):add(T,heart(),o+at*b,.6)
        for at in(1,3):add(T,tick(),o+at*b,.2)
    return room(T,2.2,.4)
save('m3_case',case(68));save('m3_warm',warm(62))
# نقرة عملة بتختفي، وضربة عميقة بصدى
x=t(2.6);save('deep',room(np.stack([np.sin(2*np.pi*(34*x+7*(1-np.exp(-11*x))))*np.exp(-2.1*x)]*2,1),2,.5),.95)
x=t(2.2);save('vanish',room(np.stack([sum(np.sin(2*np.pi*f*(x-.12*x*x))*np.exp(-d*x) for f,d in((1900,3),(2850,4.5),(4300,7)))]*2,1),2.4,.9),.5)
