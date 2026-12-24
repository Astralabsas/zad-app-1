"""موسيقى ومؤثرات أصلية متولّدة بالكود. python tools/music.py"""
import numpy as np,os
from scipy.io import wavfile
from scipy.signal import butter,lfilter
R=44100;rng=np.random.default_rng(5);O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','public','s','')
def bp(x,lo,hi):
    b,a=butter(2,[lo/(R/2),hi/(R/2)],'band');return lfilter(b,a,x)
def oud(f,d=.9,br=.5):
    N=int(R/f);n=int(d*R);ex=np.zeros(n);ex[:N]=lfilter([1-br],[1,-br],rng.uniform(-1,1,N))
    a=np.zeros(N+2);a[0]=1;a[N]=a[N+1]=-.498
    y=lfilter([1],a,ex);y/=np.abs(y).max()+1e-9
    return y*np.minimum(1,(n-np.arange(n))/(.04*R))
def t(d):return np.arange(int(d*R))/R
def nz(x):return rng.uniform(-1,1,len(x))
def dum():x=t(.4);return np.sin(2*np.pi*(62*x+3.2*(1-np.exp(-28*x))))*np.exp(-9*x)
def tek():x=t(.12);return bp(nz(x),1800,6500)*np.exp(-42*x)*2.2
def clap():x=t(.22);return bp(nz(x),900,3500)*sum(np.where(x>=s,np.exp(-(x-s).clip(0)*60),0) for s in(0,.012,.025))*1.1
def shk():x=t(.05);return bp(nz(x),6000,14000)*np.exp(-60*x)
def bass(f,d):x=t(d);return np.tanh(1.8*np.sin(2*np.pi*f*x)+.4*np.sin(4*np.pi*f*x))*np.exp(-2.6*x)*np.minimum(1,(d-x)/.02)
def add(T,s,at,g):
    i=int(at*R)
    if 0<=i<len(T):s=s[:len(T)-i];T[i:i+len(s)]+=s*g
hz=lambda s:146.83*2**(s/12)
def loop(sec,warm):
    b=60/104;T=np.zeros(int(sec*R));bar=4*b
    case=[[(0,0),(.75,4),(1.5,5),(2,4),(2.5,1),(3,0)],[(0,0),(.5,1),(1,4),(1.75,7),(2.5,5),(3,4),(3.5,1)],[(0,7),(.75,8),(1.5,7),(2,5),(2.5,4),(3,5)],[(0,5),(.5,4),(1,1),(1.5,4),(2,1),(2.5,0)]]
    wrm=[[(0,0),(.5,4),(1,7),(1.5,9),(2,7),(3,4)],[(0,5),(.5,9),(1,12),(1.5,9),(2,7),(3,5)],[(0,9),(.5,7),(1,4),(1.5,7),(2,9),(3,12)],[(0,7),(.5,5),(1,4),(1.5,2),(2,0),(3,7)]]
    P,B=(wrm,[0,5,-3,-5]) if warm else (case,[0,0,5,0])
    for k in range(int(sec/bar)+1):
        o=k*bar
        for at,s in P[k%4]:
            add(T,oud(hz(s)*(2 if warm else 1)),o+at*b,.33)
            if warm:add(T,oud(hz(s),1.2,.7),o+at*b,.16)
        for at in(0,1.5,2.5):add(T,bass(hz(B[k%4])/2,.5),o+at*b,.36)
        for at in(0,1.5,2):add(T,dum(),o+at*b,.55)
        for at in(1,2.75,3,3.5):add(T,tek(),o+at*b,.25)
        for at in(1,3):add(T,clap(),o+at*b,.3)
        for i in range(16):add(T,shk(),o+i*b/4,.12 if i%2 else .2)
    return T
def save(n,x,p=.8):
    d=int(.012*R);w=np.stack([x,np.concatenate([np.zeros(d),x[:-d]])*.35+x*.75],1)
    wavfile.write(O+n+'.wav',R,(w/np.abs(w).max()*p*32767).astype('int16'))
save('m_case',loop(56,0));save('m_warm',loop(40,1))
x=t(1.6);save('boom',np.sin(2*np.pi*(38*x+5*(1-np.exp(-14*x))))*np.exp(-2.6*x)+bp(nz(x),60,500)*np.exp(-7*x)*.8,.95)
x=t(1.8);save('riser',(bp(nz(x),600,5000)*.5+np.sin(2*np.pi*(180*x+190*x**2))*.35)*(x/1.8)**2.4,.7)
x=t(.45);save('stamp',np.sin(2*np.pi*(85*x+2*(1-np.exp(-40*x))))*np.exp(-13*x)+bp(nz(x),700,3500)*np.exp(-55*x)*1.1,.95)
x=t(.32);save('paper',bp(nz(x),1500,9000)*np.sin(np.pi*x/.32)**2*(1+.8*np.sign(np.sin(2*np.pi*31*x+4*np.sin(60*x)))),.6)
x=t(.3);save('bite',sum(np.where(x>=s,bp(nz(x),500,4200)*np.exp(-(x-s).clip(0)*70),0) for s in(0,.05,.09,.16)),.8)
x=t(.9);save('coin',sum(np.sin(2*np.pi*f*x)*np.exp(-d*x) for f,d in((2100,7),(3150,9),(4720,12))),.5)
x=t(.7);save('switch',np.where(x<.02,bp(nz(x),1500,6000),0)*2+np.sin(2*np.pi*100*x)*np.exp(-4*x)*.25,.7)
save('m_warm_l',loop(64,1))
T=np.zeros(int(1.8*R))
for i,s in enumerate((0,4,7,12)):add(T,oud(hz(s)*2,1.4,.3),i*.09,.6)
save('chime',T,.75)
# البصمة الصوتية: ٤ نغمات ثابتة في بداية كل حلقة وظهور زادو والختام («زا-دو... بي-ت»)
T=np.zeros(int(2.4*R))
for a,s,g in((0,7,.6),(.16,12,.7),(.42,9,.55),(.58,16,.8)):
    add(T,oud(hz(s)*2,1.5,.3),a,g);x=t(1.6);f=hz(s)*4;add(T,np.sin(2*np.pi*f*x)*np.exp(-4*x)+.3*np.sin(2*np.pi*f*2.76*x)*np.exp(-9*x),a,g*.35)
add(T,dum(),.58,.7);save('logo',T,.8)
