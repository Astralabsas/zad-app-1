"""زادو جوه الصورة: ظل ملامسة + إضاءة المكان، قبل خريطة العمق. comp.py <مجلد الصور> [أسماء]"""
import sys,os
import numpy as np
from PIL import Image,ImageFilter,ImageDraw,ImageChops
D=sys.argv[1]+'/';I=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','public','i','')
# الصورة: (الأصل، زادو، مركز س، القدم ص، العرض، لون الإضاءة، ناحية النور)
P={'pantry_z':('pantry','z_help',.5,.705,.40,(1.0,.93,.82),1),'room_z':('room','z_front',.5,.70,.46,(1.0,.90,.74),-1),'mom_z':('mom_phone','z_chef',.74,.74,.36,(1.0,.95,.86),-1),'family_z':('family','z_front',.5,.86,.34,(1.0,.90,.76),1)}
def comp(k):
    src,z,cx,fy,w,tint,side=P[k];b=Image.open(D+src+'.png').convert('RGB');b=b.resize((1440,round(1440*b.height/b.width)),3);W,H=b.size
    c=Image.open(I+z+'.png').convert('RGBA');c=c.crop(c.getbbox());n=round(W*w);c=c.resize((n,round(n*c.height/c.width)),3)
    a=np.asarray(c).astype(np.float32);x=np.linspace(-1,1,a.shape[1])[None,:,None]*side;y=np.linspace(0,1,a.shape[0])[:,None,None]
    a[...,:3]=np.clip(a[...,:3]*np.array(tint)*(.90+.14*x)*(1.05-.22*y),0,255);c=Image.fromarray(a.astype('uint8')).filter(ImageFilter.GaussianBlur(.7))
    X=round(W*cx-n/2);Y=round(H*fy-c.height);m=Image.new('L',(W,H),0);d=ImageDraw.Draw(m);f=H*fy
    d.ellipse([X+n*.12,f-n*.055,X+n*.88,f+n*.055],fill=150);m=m.filter(ImageFilter.GaussianBlur(n*.045));e=Image.new('L',(W,H),0);ImageDraw.Draw(e).ellipse([X+n*.2,f-n*.03,X+n*.8,f+n*.02],fill=190);m=ImageChops.lighter(m,e.filter(ImageFilter.GaussianBlur(n*.014)))
    b.paste((14,8,4),(0,0),m);b.paste(c,(X,Y),c);b.save(D+k+'.png');print(k)
for k in P:
    if (len(sys.argv)<3 or k in sys.argv[2:]) and os.path.exists(D+P[k][0]+'.png'):comp(k)
