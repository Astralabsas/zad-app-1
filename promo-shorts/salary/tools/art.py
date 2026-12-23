"""قصاصات زادو من بطاقة التصميم، وإطار أبيض وظل لكل عنصر. python tools/art.py"""
from PIL import Image
import numpy as np,glob,os
from scipy import ndimage as nd
D=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','public','')
im=Image.open(D+'sheet.jpg').convert('RGB')
def biggest(m):
    l,n=nd.label(m);return l==(1+int(np.argmax(nd.sum(m,l,range(1,n+1)))))
def out(a,m,name,scale=1,blur=1.):
    al=np.clip(nd.gaussian_filter(m.astype(float),blur)*255,0,255).astype('uint8')
    r=Image.fromarray(np.dstack([a.astype('uint8'),al]),'RGBA').crop(Image.fromarray(al).getbbox())
    r.resize((r.width*scale,r.height*scale),Image.LANCZOS).save(D+f'i/z_{name}.png')
a=np.asarray(im.crop((115,300,935,1112))).astype(float)
fg=(a[...,1]-a[...,0]>22)|(a.max(2)<130)|(a[...,0]-a[...,1]>25)
fg=nd.binary_fill_holes(nd.binary_closing(fg,iterations=4));top=int(len(fg)*.2)
leaf=fg.copy();leaf[top:]=False
m=nd.binary_fill_holes(biggest(nd.binary_closing(nd.binary_opening(fg,iterations=14)|leaf,iterations=5)))
sm=nd.gaussian_filter(m.astype(float),5)>.5;sm[:top]=m[:top];out(a,nd.binary_erosion(sm,iterations=2),'hero',1,1.2)
for n,b in dict(front=(1100,383,1440,756),think=(352,1305,520,1530),idea=(578,1305,792,1530),help=(824,1298,1050,1530),chef=(1135,1285,1342,1530),happy=(95,1305,312,1530)).items():
    a=np.asarray(im.crop(b)).astype(float);fg=(a.max(2)-a.min(2)>38)|(a.max(2)<120)
    fg=biggest(nd.binary_fill_holes(nd.binary_closing(fg,iterations=3)));out(a,nd.binary_erosion(nd.binary_opening(fg,iterations=3)),n,3)
for f in glob.glob(D+'i/*.png'):
    n=os.path.basename(f)
    if n[0].isdigit() or n[:2]=='o_' or n in('paper.png','shadow_dad.png'):continue
    p=Image.open(f).convert('RGBA')
    if p.width<=256:p=p.resize((420,420*p.height//p.width),Image.LANCZOS)
    if n in('malak.png','sara.png','tarek.png','teta.png'):
        q=np.asarray(p).copy();q[int(p.height*.985):]=0;p=Image.fromarray(q);p=p.crop(p.getbbox())
    w=max(7,int(min(p.size)*.016));g=w*4;c=Image.new('RGBA',(p.width+2*g,p.height+2*g));c.paste(p,(g,g))
    k=np.asarray(c)[...,3]>100;o=np.clip(w-nd.distance_transform_edt(~k)+.5,0,1)
    def layer(rgb,al):
        z=np.zeros((*k.shape,4),'uint8');z[...,:3]=rgb;z[...,3]=al;return Image.fromarray(z)
    sh=nd.shift(nd.gaussian_filter((o>0).astype(float),w*.9),(w*1.1,w*.5))*95
    r=Image.alpha_composite(Image.alpha_composite(layer((40,30,15),sh.clip(0,255)),layer((252,249,240),o*255)),c);r.save(D+'i/o_'+n)
    if n=='tarek.png':layer((0,0,0),nd.gaussian_filter(k*255.,5)).save(D+'i/shadow_dad.png')
r=np.random.default_rng(1);G=lambda s:nd.gaussian_filter(r.normal(0,1,(512,512)),s,mode='wrap')
Image.fromarray(np.clip(232+(G(.7)*1.6+G(6)*14+G((.6,9))*3)*9,150,255).astype('uint8')).save(D+'i/paper.png')
