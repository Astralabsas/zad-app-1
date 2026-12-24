"""تنضيف صور الحلقة ٢: ٣ علب كاتشب بدل ٧، كيسين رز ورا فهد بدل ٤، صباع البرطمان، رقعة عباية الجدة. fix_ep2.py <مجلد الصور> <مجلد الناتج>"""
import sys,os,cv2,numpy as np
A,B=sys.argv[1:3];os.makedirs(B,exist_ok=True);R=np.random.default_rng(3);K=1.0336
def grain(f):return f+cv2.GaussianBlur(R.normal(0,5,f.shape[:2]).astype(np.float32),(0,0),.8)[...,None]
def mix(im,f,m):m=m[...,None];return (im*(1-m)+f*m).clip(0,255).astype(np.uint8)
def soft(m,s):return cv2.GaussianBlur(m.astype(np.float32),(0,0),s)
# ٣ علب
im=cv2.imread(A+'/e2_cupboard.png');H,W=im.shape[:2];P=lambda pts:np.int32([[x*K/2+40,y*K/2+120] for x,y in pts])
c=np.zeros((H,W),np.uint8);[cv2.fillPoly(c,[P([(a,180),(b,180),(b,216),(a,216)])],255) for a,b in((572,668),(716,812),(858,952),(994,1088))]
keep=np.zeros((H,W),np.uint8)
for a in([118,196,198,206,222,228,226,84,86,94,112,118],[268,348,349,362,380,386,380,232,236,244,264,268],[425,507,508,520,536,542,540,386,388,396,420,425]):
    cv2.fillPoly(keep,[P(list(zip(a,[192,192,308,345,400,470,622,622,470,400,345,308])))],1)
x0,x1,y0,y1=int(78*K/2+40),int(1091*K/2+40),int(212*K/2+120),int(625*K/2+120)
reg=np.zeros((H,W),np.uint8);reg[y0:y1,x0:x1]=1
wall=im[y0+1:y0+6,int(810*K/2+40):int(860*K/2+40)].reshape(-1,3).mean(0)
f=np.zeros((H,W,3),np.float32);v=np.clip((np.arange(H)-y0)/(y1-y0),0,1);h=np.clip((np.arange(W)-x0)/(x1-x0),0,1)
f[:]=wall;f*=(1.0-.18*v-.35*np.clip((v-.86)/.14,0,1)**2)[:,None,None];f*=(.72+.33*np.clip(h/.55,0,1)-.12*np.clip((h-.85)/.15,0,1))[None,:,None]
sh=soft(np.roll(keep,(4,16),(0,1)),12);f*=1-.4*sh[...,None]
m=reg*(1-soft(keep,.9));m[:y0]=0
r=soft(reg,.8)*(1-soft(keep,.9));cv2.imwrite(B+'/e2_cupboard.png',cv2.inpaint(mix(im,grain(f),r),c,4,cv2.INPAINT_TELEA))
# كيسين ورا فهد
im=cv2.imread(A+'/e2_fahd.png');H,W=im.shape[:2];gx=lambda x:int((x*K-1300)/2);gy=lambda y:int(y*K/2+300)
g=np.full((H,W),cv2.GC_PR_BGD,np.uint8);g[:,:gx(1780)]=cv2.GC_BGD;g[:gy(20)]=cv2.GC_BGD
cv2.fillPoly(g,[np.int32([[gx(x),gy(y)] for x,y in[(1900,170),(2050,70),(2260,60),(2260,1000),(2150,740),(2060,680),(1990,620),(1985,560),(1925,460),(1860,360),(1860,300)]])],cv2.GC_FGD)
cv2.fillPoly(g,[np.int32([[gx(x),gy(y)] for x,y in[(1330,110),(1780,130),(1790,440),(1890,480),(1935,560),(1950,690),(1330,700)]])],cv2.GC_BGD)
cv2.grabCut(im,g,None,np.zeros((1,65)),np.zeros((1,65)),6,cv2.GC_INIT_WITH_MASK)
boy=((g==1)|(g==3)).astype(np.uint8);n,l,s,_=cv2.connectedComponentsWithStats(boy);boy=(l==1+s[1:,4].argmax()).astype(np.uint8)
hair=(im.max(2)<72)&(np.arange(W)[None]>gx(1795))&(np.arange(H)[:,None]<gy(430))&(np.arange(H)[:,None]>gy(20));boy|=hair.astype(np.uint8)
reg=np.zeros((H,W),np.uint8);cv2.fillPoly(reg,[np.int32([[gx(x),gy(y)] for x,y in[(1314,96),(2262,96),(2262,742),(2080,738),(1900,728),(1700,722),(1500,724),(1420,735),(1345,775),(1314,790)]])],1)
top=im[gy(60):gy(92)].astype(np.float32).mean(0);t=cv2.GaussianBlur(top[None],(5,1),0)[0];q=gx(1870);t[q:]=t[q-12:q].mean(0)
v=np.clip((np.arange(H)-gy(96))/(gy(740)-gy(96)),0,1);f=t[None]*(1-.12*v-.38*np.clip((v-.8)/.2,0,1)**2)[:,None,None]
cv2.imwrite(B+'/e2_fahd.png',mix(im,grain(f.astype(np.float32)),soft(reg,.9)*(1-soft(boy,.8))))
# صباع البرطمان: وصل أفقي بين حافتين نضاف
im=cv2.imread(A+'/e2_jar.png');q=im.astype(np.float32);jx=lambda x:int((x*K-730)/2.044+40);jy=lambda y:int((y*K-700)/2.044+340)
a,b,c,d=jx(905),jx(1075),jy(955),jy(1322);f=q.copy();L=cv2.GaussianBlur(q[:,a-5:a].mean(1,keepdims=True),(1,31),0).reshape(-1,1,3);Z=cv2.GaussianBlur(q[:,b:b+5].mean(1,keepdims=True),(1,31),0).reshape(-1,1,3)
w=np.linspace(0,1,b-a)[None,:,None];w=w*w*(3-2*w);f[:,a:b]=L*(1-w)+Z*w;reg=np.zeros(im.shape[:2],np.uint8);reg[c:d,a:b]=1
im=mix(im,grain(f),soft(reg,3))
# الراوي بيقول «فاضية»: شيل الرز وكمّل زجاج البرطمان لحد القاعدة
q=im.astype(np.float32);reg=np.zeros(im.shape[:2],np.uint8);cv2.fillPoly(reg,[np.int32([[80,672],[95,656],[150,650],[235,652],[270,660],[276,676],[273,700],[262,717],[235,725],[160,729],[110,724],[90,712]])],1)
pr=cv2.GaussianBlur(q[628:646].mean(0)[None],(7,1),0)[0];v=np.clip((np.arange(im.shape[0])-655)/72,0,1);f=pr[None]*(1-.30*v**2)[:,None,None]
yy,xx=np.mgrid[:im.shape[0],:im.shape[1]];e=((xx-176)/88)**2+((yy-706)/17)**2;f*=(1-.10*np.exp(-((e-1)/.22)**2)-.07*(e<1))[...,None];f+=(16*np.exp(-((e-.72)/.10)**2)*(yy>706))[...,None]
cv2.imwrite(B+'/e2_jar.png',mix(im,grain(f.astype(np.float32)),soft(reg,1.6)))
# رقعة العباية
im=cv2.imread(A+'/e2_three.png');m=np.zeros(im.shape[:2],np.uint8);cv2.fillPoly(m,[np.int32([[(x*K)/2.25+400,(y*K-700)/2.25+500] for x,y in[(378,1165),(432,1160),(456,1190),(452,1290),(438,1322),(420,1290)]])],255)
cv2.imwrite(B+'/e2_three.png',cv2.inpaint(im,m,5,cv2.INPAINT_TELEA))
