"""المونتاج: كل لقطة وبتبدأ مع أنهي كلمة. بيقرا src/vo.json ويكتب src/cuts.json (للكاميرا) وsrc/edit.json (للفيلم)."""
import json,os,re
EP=os.environ.get('EP','')
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','src',EP);V={l['id']:l for l in json.load(open(R+'/vo.json'))}
TAIL={'cta':.25,'outro':1.0,'father':.15,'family':1.15};GAP=.14
n_=lambda w:re.sub('[^\u0621-\u064A]','',w)
def T(sc,a):
    if isinstance(a,(int,float)):return a
    w,n,o=(a+(0,0))[:3] if len(a)<3 else a
    h=[x['s'] for x in V[sc]['words'] if n_(x['w'])==n_(w)];return max(0,h[n]+o)
S=lambda src,a,b,**k:dict(src=src,**{'from':list(a),'to':list(b)},**k)
IA='https://archive.org/download/'
A=lambda f,at,**k:dict(url=IA+f,at=at,**k)
E={
'hook':[(0,'h1',S('dad_salary',(.52,.40,1.25),(.55,.36,1.5),pan=[.03,.01])),(('وقبل',0,-.06),'h2',S('t_dad',(.55,.44,1.5),(.6,.52,1.75),pan=[-.03,0])),(('خلص',0,-.04),'h3',S('dad_wallet',(.5,.42,1.02),(.5,.3,1.62),pan=[.02,-.01],ease='punch')),(('طيب',0,-.05),'h4',S('dad_wallet',(.5,.175,2.45),(.5,.172,2.9),pan=[.015,0],ease='lin',bw=.8))],
'income':[(0,'i1',S('street',(.5,.6,1.05),(.55,.42,1.35),pan=[.02,.02])),(('أبو',0,-.05),'i2',S('crowd',(.5,.52,1.35),(.5,.48,1.08),pan=[.03,0])),(('متوسط',0,-.06),None,None),(('يعني',0,0),'coins',None)],
'where':[(0,'w1',S('dad_detective',(.5,.5,1.05),(.5,.42,1.3))),(('دوّر',0,-.05),'w2',S('dad_detective',(.42,.6,1.7),(.56,.36,1.95),pan=[.04,0],ease='io')),(('لقى',1,-.05),'w3',S('coffee',(.5,.52,1.1),(.5,.48,1.35),ease='punch')),(('وتوصيل',0,-.05),'w4',S('delivery',(.5,.5,1.1),(.5,.44,1.35),pan=[.03,0])),(('واشتراك',0,-.05),'w5',S('tv_sub',(.5,.52,1.35),(.5,.48,1.08),pan=[-.03,0])),(('وكيس',0,-.05),'w6',S('rice_home',(.5,.34,1.5),(.5,.36,1.62),ease='lin')),(('وعنده',0,-.05),'w7',S('rice_home',(.5,.36,1.62),(.5,.72,1.5),ease='io'))],
'waste':[(0,'earthout',None),(('هدر',0,-.05),'x2',S('kabsa',(.5,.45,1.08),(.5,.55,1.4),pan=[.03,.01])),(('أربعين',0,-.05),'x3',S('fridge',(.5,.5,1.05),(.5,.5,1.25),gain=.42)),(('وبيوت',0,-.05),'x4',S('cairo',(.42,.45,1.1),(.46,.36,1.3))),(('وبيوت',0,.24),'x5',S('eg_family',(.5,.5,1.1),(.5,.46,1.25))),(('وبيوت',0,.58),'x6',A('GermanyA1958/GermanyA1958.mp4',650.5,x=[.42,.5])),(('وبيوت',0,.88),'x7',A('DateWith1950/DateWith1950.mp4',340,x=[.45,.55])),(('مليار',1,-.05),'earthspin',None)],
'home':[(0,'y1',S('dad_home',(.5,.45,1.05),(.5,.38,1.35))),(('هو',0,-.05),'y2',S('dad_calc',(.55,.40,1.5),(.56,.38,1.7),pan=[.02,0])),(('وأم',0,-.05),'y3',S('mom_load',(.6,.5,1.3),(.6,.4,1.6),pan=[-.02,0])),(('والعيال',0,-.05),'y4',S('kids',(.42,.5,1.15),(.56,.48,1.3),pan=[.04,0],ease='io')),(('بيت',0,-.05),'y5',S('apart',(.5,.5,1.45),(.5,.5,1.02),pan=[.02,0],ease='io'))],
'father':[(0,'f1',S('room',(.5,.5,1.05),(.5,.45,1.2),gain=.3)),(('أحد',1,-.1),'f2',S('n_shadow',(.5,.34,1.95),(.5,.5,1.03),ease='io',pan=[.02,0],k=.15,open=1))],
'reveal':[(0,'r0',S('n_shadow',(.5,.55,1.2),(.5,.68,2.3),open=1)),(('زادو',0,0),'r1',S('n_open',(.5,.5,1.75),(.5,.5,1.12),ease='punch',open=1,k=.03))],
'features':[(0,'g1',S('receipt',(.5,.5,1.1),(.5,.48,1.3))),(('وزادو',0,-.05),'g2',S('n_pantry',(.5,.5,1.25),(.5,.5,1.03),pan=[.03,0],open=1)),(('أم',0,-.05),'g3',S('n_mom',(.55,.47,1.14),(.5,.5,1.01),pan=[.01,0],open=1,k=.08)),(('نطبخ',0,.42),'g4',S('shakshuka',(.5,.5,1.4),(.5,.5,1.1))),(('وقبل',0,-.05),'g5',S('phone_z',(.46,.46,1.2),(.46,.36,1.9),k=.12,shake=.4))],
'family':[(0,'m1',S('family_z',(.5,.56,1.2),(.5,.5,1.02),ease='io',k=.06,open=1)),(('وحتى',0,-.05),'m2',S('gran_phone',(.5,.45,1.05),(.5,.4,1.3)))],
'cta':[(0,'z1',S('dad_happy2',(.5,.45,1.05),(.5,.4,1.25))),(('زاد',0,-.08),'z2',S('n_end',(.5,.5,1.0),(.5,.5,1.05),ease='lin',k=.1,open=1))],
'outro':[(0,'o1',S('n_happy',(.5,.55,1.3),(.5,.5,1.05),ease='out',open=1,k=.03)),(('والحلقة',0,-.05),'n1',S('rice_home',(.5,.7,1.7),(.5,.62,1.35),ease='io')),(('وأم',0,-.05),'n2',S('mom_load',(.6,.45,1.25),(.6,.38,1.7),pan=[.02,0]))]}
if EP:E,TAIL,X=__import__('edit_'+EP).table(S,A)
C,D={},{}
for sc,L in E.items():
    end=V[sc]['dur']+TAIL.get(sc,GAP);t=[T(sc,a) for a,_,_ in L]+[end];assert t==sorted(t),(sc,t)
    D[sc]=[dict(id=k,s=round(t[n],3),d=round(t[n+1]-t[n],3)) for n,(_,k,_) in enumerate(L)]
    for n,(_,k,sp) in enumerate(L):
        if sp:C[k]=dict(sp,dur=round(t[n+1]-t[n]+.07,3))
if EP:C.update(X)
else:C['h5']=S('dad_wallet',(.5,.17,3.0),(.5,.17,3.35),pan=[.01,0],ease='lin',bw=.55,dur=2.0)
json.dump(C,open(R+'/cuts.json','w'),indent=1);json.dump(dict(gap=GAP,tail=TAIL,cuts=D),open(R+'/edit.json','w'),indent=1)
for k,v in D.items():print(k,' '.join(f"{x['id'] or '—'}:{x['d']}" for x in v))
