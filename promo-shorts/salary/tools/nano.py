"""صور المالك (Nano Banana) ← مقاس الفيديو. nano.py <مجلد 1..6.jpg> <مجلد الخروج>
أم فهد بتاخد ألوان طرحة وفستان صورة العيلة، وموبايل زادو بياخد شاشة التطبيق."""
import sys,os,cv2,numpy as np
A,O=sys.argv[1]+'/',sys.argv[2]+'/';I=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','public','i','')
def shift(b,m,lab):
    # متوسط لون المنطقة ← اللون المطلوب، والقماش بتفاصيله
    L=cv2.cvtColor(b.astype(np.float32)/255,cv2.COLOR_BGR2LAB);k=m>.6;c=np.median(L[k],0);N=L.copy();N[...,0]*=1+(lab[0]/c[0]-1)*.75;N[...,1:]=L[...,1:]-c[1:]+np.array(lab[1:])
    n=np.clip(cv2.cvtColor(N,cv2.COLOR_LAB2BGR),0,1)*255;return b*(1-m[...,None])+n*m[...,None]
def cut(b,fg,box,bad=()):
    s=.5;q=cv2.resize(b.astype(np.uint8),None,fx=s,fy=s);g=np.full(q.shape[:2],cv2.GC_BGD,np.uint8);x0,y0,x1,y1=[int(v*s) for v in box];g[y0:y1,x0:x1]=cv2.GC_PR_BGD
    for p in fg:cv2.fillPoly(g,[(np.array(p)*s).astype(int)],cv2.GC_FGD)
    for p in bad:cv2.fillPoly(g,[(np.array(p)*s).astype(int)],cv2.GC_BGD)
    cv2.grabCut(q,g,None,np.zeros((1,65)),np.zeros((1,65)),6,cv2.GC_INIT_WITH_MASK);return cv2.GaussianBlur(cv2.resize(((g==1)|(g==3)).astype(np.float32),b.shape[1::-1]),(0,0),1.8)
def mom():
    f=cv2.cvtColor(cv2.imread(sys.argv[3]).astype(np.float32)/255,cv2.COLOR_BGR2LAB);hij=np.median(f[455:500,440:480].reshape(-1,3),0);t=f[300:760,370:560].reshape(-1,3);dre=np.median(t[(t[:,2]>20)&(t[:,0]>28)&(t[:,0]<60)],0);print('لون المرجع',hij,dre)
    b=cv2.imread(A+'2.jpg').astype(np.float32);h=cv2.cvtColor(b.astype(np.uint8),cv2.COLOR_BGR2HSV);H,S=h[...,0],h[...,1]
    a=((H>128)&(H<176)&(S>45)).astype(np.uint8);a[:, 740:]=0;a[:580]=0;a[1900:]=0;a=cv2.morphologyEx(a,cv2.MORPH_OPEN,np.ones((5,5)));a=cv2.morphologyEx(a,cv2.MORPH_CLOSE,np.ones((25,25)));c,_=cv2.findContours(a,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE);a=cv2.drawContours(a*0,[max(c,key=cv2.contourArea)],-1,1,-1);a[(S>50)&(H<22)&(h[...,2]>95)]=0;a=cv2.GaussianBlur(a.astype(np.float32),(0,0),2)
    d=cut(b,[[(120,1180),(420,1330),(460,1700),(130,1640)],[(60,1350),(100,1350),(100,2600),(60,2600)],[(130,2100),(240,2100),(240,2600),(130,2600)],[(560,1180),(620,1200),(620,1420),(590,1420)],[(650,1610),(690,1640),(710,1700),(670,1720)]],(0,1000,760,2688),[[(215,1890),(510,2000),(500,2040),(330,2050),(200,1960)],[(730,1770),(900,1800),(900,1850),(730,1850)]])*(1-a)
    b=shift(b,a,hij*[1.12,1,1]);b=shift(b,d,dre*[.84,.82,.70])
    # خطوط جنب العين بس
    w=np.zeros(b.shape[:2],np.float32);cv2.ellipse(w,(545,905),(50,42),0,0,360,1,-1);cv2.ellipse(w,(520,985),(45,40),0,0,360,.7,-1);w=cv2.GaussianBlur(w,(0,0),14)[...,None]*.7*(1-a[...,None]);u=b.astype(np.uint8);b=b*(1-w)+cv2.bilateralFilter(cv2.bilateralFilter(u,13,38,9),13,38,9).astype(np.float32)*w
    return b
def end():
    b=cv2.imread(A+'1.jpg').astype(np.float32);k=1512/1449;q=np.float32([[181,1262],[386,1249],[430,1669],[222,1691]])*k;a=cv2.imread(I+'11_money.png');a=cv2.resize(a,None,fx=2,fy=2,interpolation=cv2.INTER_CUBIC);h,w=a.shape[:2];M=cv2.getPerspectiveTransform(np.float32([[0,-30],[w,-30],[w,h],[0,h]]),q)
    # القناع بزوايا مدوّرة، وبيغطّي الشاشة كلها
    m=np.zeros((h+30,w),np.uint8);e,u=8,95;cv2.rectangle(m,(u-e,0),(w-u+e,h+30),255,-1);cv2.rectangle(m,(0,u),(w,h+30-u),255,-1)
    for x,y in((u,u),(w-u,u),(u,h+30-u),(w-u,h+30-u)):cv2.circle(m,(x,y),u,255,-1)
    K=cv2.getPerspectiveTransform(np.float32([[0,0],[w,0],[w,h+30],[0,h+30]]),q)
    a=cv2.warpPerspective(a,M,b.shape[1::-1],flags=cv2.INTER_AREA,borderMode=cv2.BORDER_REPLICATE).astype(np.float32);m=cv2.GaussianBlur(cv2.warpPerspective(m,K,b.shape[1::-1]),(0,0),1.2).astype(np.float32)[...,None]/255
    return b*(1-m)+(a*.86+b*.12)*m
def zado():
    # زادو لوحده من صورة ٦ عشان يتركّب في مشهد العيلة بنفس خامته
    k=1.0435;b=cv2.imread(A+'6.jpg');q=cv2.resize(b,None,fx=.5,fy=.5);g=np.full(q.shape[:2],cv2.GC_BGD,np.uint8);S=lambda *v:tuple(int(x*k/2) for x in v)
    cv2.rectangle(g,S(165,810),S(1285,1830),cv2.GC_PR_BGD,-1);cv2.ellipse(g,S(724,1385),S(330,365),0,0,360,cv2.GC_FGD,-1)
    for a,c,w in(((400,1370),(285,1310),70),((285,1310),(230,1270),60),((1050,1370),(1165,1310),70),((1165,1310),(1215,1270),60),((570,1680),(570,1780),90),((880,1680),(880,1780),90),((724,990),(724,930),24),((610,885),(690,920),28),((750,900),(840,850),28)):cv2.line(g,S(*a),S(*c),cv2.GC_FGD,max(1,int(w*k/2)))
    cv2.grabCut(q,g,None,np.zeros((1,65)),np.zeros((1,65)),4,cv2.GC_INIT_WITH_MASK);m=((g==1)|(g==3)).astype(np.uint8);m=cv2.morphologyEx(cv2.morphologyEx(m,cv2.MORPH_OPEN,np.ones((7,7))),cv2.MORPH_CLOSE,np.ones((9,9)))
    c,_=cv2.findContours(m,0,1);m=cv2.drawContours(m*0,[max(c,key=cv2.contourArea)],-1,1,-1);a=cv2.resize(cv2.GaussianBlur(cv2.erode(m,np.ones((3,3))).astype(np.float32),(0,0),1.3),b.shape[1::-1]);a=np.clip((a-.25)/.6,0,1)*255;return np.dstack([b,a.astype(np.uint8)])
R={'n_open':lambda:cv2.imread(A+'6.jpg'),'n_happy':lambda:cv2.imread(A+'5.jpg'),'n_shadow':lambda:cv2.imread(A+'4.jpg'),'n_pantry':lambda:cv2.imread(A+'3.jpg'),'n_mom':mom,'n_end':end,'z_nano':zado}
for k,f in R.items():cv2.imwrite(O+k+'.png',np.clip(f(),0,255).astype(np.uint8));print(k)
