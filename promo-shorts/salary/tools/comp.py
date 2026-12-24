"""زادو جوه الصورة: ظل ملامسة + إضاءة المكان، قبل خريطة العمق. comp.py <مجلد الصور> [أسماء]"""
import sys,os
import numpy as np
from PIL import Image,ImageFilter,ImageDraw,ImageChops
D=sys.argv[1]+'/';I=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','public','i','')
# الصورة: (الأصل، زادو، مركز س، القدم ص، العرض، لون الإضاءة، ناحية النور)
P={'pantry_z':('pantry','z_help',.5,.705,.40,(1.0,.93,.82),1),'room_z':('room','z_front',.5,.70,.46,(1.0,.90,.74),-1),'mom_z':('mom_phone','z_chef',.74,.74,.36,(1.0,.95,.86),-1),'family_z':('family','z_nano',.66,.93,.50,(1.14,1.10,1.05),1)}
def comp(k):
    src,z,cx,fy,w,tint,side=P[k];b=Image.open(D+src+'.png').convert('RGB');b=b.resize((1440,round(1440*b.height/b.width)),3);W,H=b.size
    c=Image.open((D if z=='z_nano' else I)+z+'.png').convert('RGBA');c=c.crop(c.getbbox());n=round(W*w);c=c.resize((n,round(n*c.height/c.width)),3)
    a=np.asarray(c).astype(np.float32);x=np.linspace(-1,1,a.shape[1])[None,:,None]*side;y=np.linspace(0,1,a.shape[0])[:,None,None]
    a[...,:3]=np.clip(a[...,:3]*np.array(tint)*(.90+.14*x)*(1.05-.22*y),0,255);c=Image.fromarray(a.astype('uint8')).filter(ImageFilter.GaussianBlur(.7))
    X=round(W*cx-n/2);Y=round(H*fy-c.height);m=Image.new('L',(W,H),0);d=ImageDraw.Draw(m);f=H*fy
    d.ellipse([X+n*.12,f-n*.055,X+n*.88,f+n*.055],fill=150);m=m.filter(ImageFilter.GaussianBlur(n*.045));e=Image.new('L',(W,H),0);ImageDraw.Draw(e).ellipse([X+n*.2,f-n*.03,X+n*.8,f+n*.02],fill=190);m=ImageChops.lighter(m,e.filter(ImageFilter.GaussianBlur(n*.014)))
    b.paste((14,8,4),(0,0),m);b.paste(c,(X,Y),c);b.save(D+k+'.png');print(k)
def phone():
    # شاشة التطبيق الحقيقية مكان الأخضر، بنفس ميل الموبايل
    import cv2
    b=cv2.imread(D+'phone.png');b=cv2.resize(b,None,fx=3,fy=3,interpolation=cv2.INTER_CUBIC);f=b.astype(np.float32);g=f[...,1]-np.maximum(f[...,0],f[...,2]);m=np.clip((g-25)/60,0,1)
    r=cv2.boxPoints(cv2.minAreaRect(cv2.findNonZero((m>.5).astype(np.uint8))));o=r.sum(1);e=r[:,0]-r[:,1];q=np.float32([r[o.argmin()],r[e.argmax()],r[o.argmax()],r[e.argmin()]])
    a=cv2.imread(I+'11_money.png');a=cv2.resize(a,None,fx=4,fy=4,interpolation=cv2.INTER_LANCZOS4);h,w=a.shape[:2];n=int(h*.035);a=cv2.copyMakeBorder(a,n,0,0,0,cv2.BORDER_REPLICATE);h+=n
    a=cv2.warpPerspective(a,cv2.getPerspectiveTransform(np.float32([[0,0],[w,0],[w,h],[0,h]]),q),(b.shape[1],b.shape[0]),flags=cv2.INTER_AREA,borderMode=cv2.BORDER_REPLICATE).astype(np.float32)*.95
    f[...,1]=np.minimum(f[...,1],np.maximum(f[...,0],f[...,2])+6);cv2.imwrite(D+'phone_z.png',(f*(1-m[...,None])+a*m[...,None]).astype(np.uint8));print('phone_z')
def shade():
    # ظل الأب واقف في نفس غرفة زادو
    b=Image.open(D+'room.png').convert('RGB');b=b.resize((1440,round(1440*b.height/b.width)),3);W,H=b.size;c=Image.open(I+'shadow_dad.png').convert('RGBA');c=c.crop(c.getbbox());h=round(H*.60);c=c.resize((round(h*c.width/c.height),h),3)
    m=Image.new('L',(W,H),0);m.paste(c.split()[3],(round(W*.47-c.width/2),round(H*.10)));x=np.asarray(m).astype(np.float32);y=np.arange(H)[:,None]/H;x*=np.clip((.655-y)/.03,0,1)
    m=Image.fromarray(x.astype('uint8')).filter(ImageFilter.GaussianBlur(9)).point(lambda v:int(v*.93));b=Image.fromarray((np.asarray(b)*np.array([.72,.66,.60])).astype('uint8'));b.paste((10,7,5),(0,0),m);b.save(D+'room_s.png');print('room_s')
def cup():
    # الكتابة الملخبطة على الفنجان
    import cv2
    b=cv2.imread(D+'dad_happy.png');x0,x1,y0,y1=208,302,612,690;r=b[y0:y1,x0:x1];g=cv2.cvtColor(r,cv2.COLOR_BGR2GRAY);k=np.zeros(b.shape[:2],np.uint8);k[y0:y1,x0:x1]=cv2.dilate((g<cv2.GaussianBlur(g,(0,0),14)-6).astype(np.uint8)*255,np.ones((5,5)));cv2.imwrite(D+'cup_mask.png',k);cv2.imwrite(D+'dad_happy2.png',cv2.inpaint(b,k,5,cv2.INPAINT_TELEA));print('dad_happy2')
for n,q in (('phone_z',phone),('room_s',shade),('dad_happy2',cup)):
    if n in sys.argv[2:]:q()
for k in P:
    if (len(sys.argv)<3 or k in sys.argv[2:]) and os.path.exists(D+P[k][0]+'.png'):comp(k)
