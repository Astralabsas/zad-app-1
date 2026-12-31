import cv2,numpy as np,os
A=os.path.expanduser('~/claude-work/zado-vs/art/')
k=2688/644
def cut(n,src,box,T,white=0,gate=None):
    im=cv2.imread(A+src).astype(np.float32); x0,y0,x1,y1=box; c=im[y0:y1,x0:x1]
    bg=np.median(np.vstack([im[5:30].reshape(-1,3),im[-30:-5].reshape(-1,3)]),0)
    d=bg-c; a=np.clip(np.max(np.where(d>0,d/bg,-d/(255-bg+1)*.6),2)*1.0,0,1); a=np.clip((a-.035)/.965,0,1)
    col=np.clip((c-(1-a[...,None])*bg)/np.maximum(a[...,None],.02),0,255)
    lum=c.min(2) if gate is None else gate(c)
    openpx=(lum>T).astype(np.uint8); openpx=np.pad(openpx,1,constant_values=1)
    _,lab=cv2.connectedComponents(openpx,connectivity=4); outside=lab==lab[0,0]; outside=outside[1:-1,1:-1]
    solid=(~outside).astype(np.uint8); solid=cv2.morphologyEx(solid,cv2.MORPH_OPEN,np.ones((5,5),np.uint8))
    if white: solid[(np.abs(c-bg).max(2)<14)]=0
    sm=cv2.GaussianBlur(solid.astype(np.float32),(0,0),.8)
    A2=np.maximum(a,sm); col=col*(1-sm[...,None])+c*sm[...,None]
    cv2.imwrite(f'cut/{n}.png',np.dstack([col,A2*255]).clip(0,255).astype(np.uint8))
    chk=np.full_like(c,(60,40,30)); chk=chk*(1-A2[...,None])+col*A2[...,None]
    return chk
B=lambda ox,x0,y0,x1,y1:tuple(int(v) for v in ((x0-ox)*k,(y0-362.5)*k,(x1-ox)*k,(y1-362.5)*k))
o=[]
o.append(cut('zado','10.jpg',B(0,18,398,280,692),205))
o.append(cut('zado_blast','10.jpg',B(0,500,538,593,664),205))
o.append(cut('col_hit','12.jpg',B(1288,1683,570,1800,692),110))
o.append(cut('col','12.jpg',B(1288,1300,398,1566,690),110,white=1))
h=800;o=[cv2.resize(i,(int(i.shape[1]*h/i.shape[0]),h)) for i in o];cv2.imwrite('cutchk.jpg',np.hstack(o))
r=cv2.imread(A+'9.jpg');x=[int((860-847.5)*k)+6,int(12*k)+8,int((1315-847.5)*k)-8,int(256*k)-8];r=r[x[1]:x[3],x[0]:x[2]];print(r.shape);cv2.imwrite('cut/roof.png',r)
m=cv2.imread('cut/zado_blast.png',-1).astype(np.float32);w=m.shape[1];f=np.clip((w-np.arange(w))/85,0,1);f=f*f*(3-2*f);m[...,3]*=f;cv2.imwrite('cut/zado_blast.png',m.astype(np.uint8))
m=cv2.imread('cut/col_hit.png',-1);print([cv2.imread(f'cut/{n}.png',-1).shape for n in('zado','zado_blast','col_hit','col')])
D=os.environ['D']+'/art/'
for n,s in (('zado',1),('zado_blast',2),('col_hit',2),('col',1)):
    m=cv2.imread(f'cut/{n}.png',-1); a=(m[...,3]>40).astype(np.uint8); N,lab,st,_=cv2.connectedComponentsWithStats(a); big=1+np.argmax(st[1:,4]); H,W=a.shape
    for i in range(1,N):
        x,y,w,h,_a=st[i]
        if i!=big and (x<=1 or y<=1 or x+w>=W-1 or y+h>=H-1): m[lab==i]=0
    if n=='col': m[int(H*.86):,int(W*.875):]=0   # the small man that shows its size
    m[...,3]=np.where(m[...,3]<26,0,m[...,3])
    if s>1:
        p=m.astype(np.float32);al=p[...,3:]/255;q=cv2.resize(np.dstack([p[...,:3]*al,p[...,3]]),None,fx=s,fy=s,interpolation=cv2.INTER_CUBIC);q[...,:3]/=np.maximum(q[...,3:]/255,.02);q[...,:3]+=.6*(q[...,:3]-cv2.GaussianBlur(q[...,:3],(0,0),1.6));m=q.clip(0,255).astype(np.uint8)
    cv2.imwrite(D+n+'.png',m)
r=cv2.imread('cut/roof.png');H,W=r.shape[:2]
# floor: the painted tarp and the loose papers would smear on a flat floor, so mirror clean floor over them
f=r.astype(np.float32);g=f.copy();g[:,:540]=f[:,540:1080][:,::-1];w=np.clip((560-np.arange(W))/60,0,1)[None,:,None]*np.clip((np.arange(H)-790)/40,0,1)[:,None,None];f=f*(1-w)+g*w
cv2.imwrite(D+'floor.png',f.astype(np.uint8))
# cards
def poly(name,pts):
    m=np.zeros((H,W),np.uint8)
    for p in pts: cv2.fillPoly(m,[np.array(p)],255,cv2.LINE_AA)
    cv2.imwrite(D+name+'.png',np.dstack([r*(cv2.dilate(m,np.ones((5,5)))>0)[...,None],cv2.GaussianBlur(m,(0,0),.8)]));return m
hut=poly('hut',[[(932,672),(940,600),(998,545),(1050,538),(1245,545),(1250,592),(1275,590),(1272,470),(1300,435),(1365,432),(1378,443),(1395,335),(1360,322),(1362,268),(1412,243),(1412,150),(1400,205),(1398,155),(1460,128),(1518,132),(1520,105),(1562,115),(1575,150),(1575,238),(1626,250),(1628,300),(1590,325),(1614,447),(1640,450),(1632,412),(1682,412),(1686,452),(1730,455),(1722,600),(1722,700),(1480,705),(1200,702),(970,705)]])
rail=poly('rail',[[(430,565),(1000,565),(1000,675),(430,675)]])
fence=poly('fence',[[(0,360),(195,408),(320,445),(450,478),(432,672),(330,740),(190,812),(0,866)]])
front=poly('front',[[(1484,600),(1885,596),(1885,960),(1484,796)]])
m=np.maximum(hut,cv2.dilate(rail,np.ones((9,9))));m[655:]=0
s=r[:660].astype(np.float32).copy();s[:,1000:1885]=r[:660,115:1000][:,::-1]
hh=cv2.GaussianBlur(cv2.dilate(hut,np.ones((13,13)))[:660].astype(np.float32),(0,0),6)[...,None]/255;c=r[:660]*(1-hh)+s*hh
cv2.imwrite(D+'city.png',c.astype(np.uint8))
t=lambda p:cv2.resize(p,(900,480));L=[]
for n in('floor','hut','fence','front','city','zado','zado_blast','col_hit','col'):
    m=cv2.imread(D+n+'.png',-1);m=m if m.shape[2]==4 else np.dstack([m,np.full(m.shape[:2],255,np.uint8)]);q=(m[...,:3]*(m[...,3:]/255.)+np.array((160,60,160))*(1-m[...,3:]/255.)).astype(np.uint8);k=min(900/q.shape[1],480/q.shape[0]);q=cv2.resize(q,None,fx=k,fy=k);z=np.zeros((480,900,3),np.uint8);z[:q.shape[0],:q.shape[1]]=q;L.append(z)
cv2.imwrite('cards.jpg',np.vstack([np.hstack(L[i:i+3]) for i in(0,3,6)]))
