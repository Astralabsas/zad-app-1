"""تنضيف صور الحلقة ٣: عملة من غير نقوش غريبة، محفور عليها 29. fix_ep3.py <فولدر الصور الأصلية>"""
import sys,cv2,numpy as np,os
from PIL import Image,ImageDraw,ImageFont
d=sys.argv[1];Q=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','public')
o=cv2.imread(d+'/e3_coin.png');i=o.astype(np.float32);h,w=i.shape[:2]
C=(365,727);rx,ry=(138,141);y,x=np.mgrid[0:h,0:w].astype(np.float32);u,v=(x-C[0])/rx,(y-C[1])/ry;r=np.sqrt(u*u+v*v)
g=np.random.default_rng(3)
# معدن مصقول: إضاءة من فوق على اليمين زي الدخان، مع خدوش دايرية خفيفة
L=128+44*(u*.45-v*.75)+16*np.cos(np.arctan2(v,u)*4+.8)*np.clip(r,0,1)
ring=cv2.GaussianBlur(g.normal(0,1,(1,400)).astype(np.float32),(0,0),1.2)[0];L+=ring[np.clip(r*300,0,399).astype(int)]*4+cv2.GaussianBlur(g.normal(0,1,(h,w)).astype(np.float32),(0,0),.9)*5
def mask(txt,size,dy):
    S=4;m=Image.new('L',(w*S,h*S));f=ImageFont.truetype(Q+'/f/alex.ttf',size*S)
    try:f.set_variation_by_axes([900])
    except Exception:pass
    ImageDraw.Draw(m).text((C[0]*S,(C[1]+dy)*S),txt,255,f,anchor='mm');return np.asarray(m.resize((w,h),1),np.float32)/255
H=mask('29',150,0);H=np.maximum(H,((r>.86)&(r<.885)).astype(np.float32));H=cv2.GaussianBlur(H,(0,0),1.3)
gx,gy=cv2.Sobel(H,5,1,0,ksize=3),cv2.Sobel(H,5,0,1,ksize=3);L+=(gx*-.5+gy*.85)*46+H*16
P=np.dstack([L*.82,L*.93,L*1.0])*.9;a=cv2.GaussianBlur(np.clip((1-r)/.03,0,1),(0,0),1.5)[...,None]
out=(i*(1-a)+P*a).clip(0,255).astype(np.uint8);cv2.imwrite(sys.argv[2]+'/e3_coin.png',out)
