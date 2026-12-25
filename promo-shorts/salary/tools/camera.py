"""كاميرا بعمق حقيقي فوق صورة ثابتة، أو قصّ لقطة أرشيف. بيقرا src/cuts.json ويكتب public/c/<id>.mp4
الاستعمال: camera.py <ffmpeg> [ids...]   (من غير ids: كل اللي ناقص أو اتغيّر)"""
import sys,os,json,math,subprocess,hashlib,multiprocessing as mp
import numpy as np,cv2
cv2.setNumThreads(1)
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..');P=lambda *a:os.path.join(R,'public',*a);FF=sys.argv[1];W,H,FPS=1080,1920,30
E={'out':lambda q:1-(1-q)**2,'lin':lambda q:q,'io':lambda q:q*q*(3-2*q),'punch':lambda q:1-(1-min(1,q*1.0))**6}
yy,xx=np.mgrid[0:H,0:W].astype(np.float32);_v=np.sqrt(((xx/W-.5)/.62)**2+((yy/H-.46)/.62)**2);VIG=1-.5*np.clip((_v-.55)/.75,0,1)**1.5;VIGO=np.dstack([VIG]*3).astype(np.float32);VIG*=1-.72*np.clip((yy/H-.66)/.34,0,1)**1.3;VIG*=np.where(xx%5<1,1.035,1).astype(np.float32);VIG=np.dstack([VIG]*3).astype(np.float32)
_g=np.random.default_rng(5);NOI=[np.dstack([cv2.GaussianBlur(_g.normal(0,1,(H,W)).astype(np.float32),(0,0),.8)*11]*3) for _ in range(5)]
def look(f,c,i):
    if c.get('bw'):
        g=cv2.cvtColor(f,cv2.COLOR_BGR2GRAY).astype(np.float32);g=(g-118)*1.22+118;f=np.dstack([g*1.0,g*.99,g*.96])*c['bw']
    else:f=f.astype(np.float32)*c.get('gain',1)
    f=cv2.add(cv2.multiply(f.astype(np.float32),VIGO if c.get('open') else VIG),NOI[(i//2)%5]);return np.clip(f,0,255).astype(np.uint8).tobytes()
def enc(o):return subprocess.Popen([FF,'-v','error','-y','-f','rawvideo','-pix_fmt','bgr24','-s',f'{W}x{H}','-r',str(FPS),'-i','-','-c:v','libx264','-preset','veryfast','-crf','15','-pix_fmt','yuv420p','-g','15',o],stdin=subprocess.PIPE)
def still(c,o):
    im=cv2.imread(P('ph',c['src']+'.jpg'));dp=cv2.imread(P('ph',c['src']+'_d.jpg'),0).astype(np.float32)/255;h,w=im.shape[:2]
    if w<1300:im=cv2.resize(im,None,fx=1440/w,fy=1440/w,interpolation=cv2.INTER_LANCZOS4);h,w=im.shape[:2]
    g=cv2.GaussianBlur(im,(0,0),1.6);im=cv2.addWeighted(im,1.35,g,-.35,0)
    dp=cv2.resize(dp,(w,h),interpolation=cv2.INTER_LINEAR);n=max(2,round(c['dur']*FPS));f0,f1=c.get('from',[.5,.5,1.05]),c.get('to',[.5,.5,1.18]);pan=c.get('pan',[.02,0]);k=c.get('k',.3);fo=c.get('focus',.5);sh=c.get('shake',1);ez=E[c.get('ease','out')]
    B,A=W/H,w/h;rx,ry=(1,A/B) if A<B else (B/A,1)
    X,Y=np.meshgrid((np.arange(W,dtype=np.float32)+.5)/W-.5,(np.arange(H,dtype=np.float32)+.5)/H-.5);p=enc(o)
    for i in range(n):
        t=i/FPS;q=ez(i/(n-1));z=f0[2]+(f1[2]-f0[2])*q;cx=f0[0]+(f1[0]-f0[0])*q+(math.sin(t*2.3)+math.sin(t*5.1)*.4)*.0011*sh;cy=f0[1]+(f1[1]-f0[1])*q+(math.cos(t*1.9)+math.sin(t*4.3)*.4)*.0011*sh
        ox,oy=pan[0]*(q-.5)*2,pan[1]*(q-.5)*2;m=1/(z*(1-k*q*max(fo,0)));a,b=min(.5,.5*rx*m+abs(ox)*fo),min(.5,.5*ry*m+abs(oy)*fo);cx=min(max(cx,a),1-a);cy=min(max(cy,b),1-b);e=np.full((H//2,W//2),fo,np.float32);x2,y2=X[::2,::2],Y[::2,::2]
        for _ in range(7):
            s=1/(z*(1+k*q*(e-fo)));u=(cx+x2*rx*s-ox*(e-fo))*w;v=(cy+y2*ry*s-oy*(e-fo))*h
            e=e*.4+.6*cv2.remap(dp,u,v,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
        e=cv2.resize(e,(W,H),interpolation=cv2.INTER_LINEAR);s=1/(z*(1+k*q*(e-fo)));u=(cx+X*rx*s-ox*(e-fo))*w-.5;v=(cy+Y*ry*s-oy*(e-fo))*h-.5
        p.stdin.write(look(cv2.remap(im,u,v,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE),c,i))
    p.stdin.close();p.wait()
def clip(c,o):
    """لقطة أرشيف: قصّ طولي متحرك + إزالة خطوط الشريط، بنفس تقطيع ٢٤ صورة"""
    x0,x1=c.get('x',[.5,.5]);z=c.get('zoom',1.0);n=round(c['dur']*FPS)
    cap=subprocess.run([FF,'-v','error','-ss',str(c['at']),'-t',str(c['dur']*c.get('speed',1)+.3),'-i',c['url'],'-vf',f"setpts=PTS/{c.get('speed',1)},fps={FPS},hqdn3d=2:2:4:4,scale=-2:{round(H*z)}:flags=lanczos,unsharp=5:5:.5",'-f','rawvideo','-pix_fmt','bgr24','-an','-'],capture_output=True).stdout
    h=round(H*z);w=2*round(4/3*h/2) if 'w' not in c else c['w'];fr=np.frombuffer(cap,np.uint8);m=len(fr)//(w*h*3);fr=fr[:m*w*h*3].reshape(m,h,w,3);p=enc(o);y=(h-H)//2
    for i in range(n):
        q=i/max(1,n-1);x=int((x0+(x1-x0)*q)*w-W/2);x=max(0,min(w-W,x));p.stdin.write(look(fr[min(i,m-1),y:y+H,x:x+W],c,i))
    p.stdin.close();p.wait()
def tone(fr):
    """الموديل بيغيّر الإضاءة في نص اللقطة: رجّع كل صورة لألوان أول صورة"""
    st=lambda x:(lambda s:(s.reshape(-1,3).mean(0),s.reshape(-1,3).std(0)+1e-3))(x[::12,::12].astype(np.float32));S=[st(x) for x in fr];m0,d0=S[0];out=[]
    for x,(m,d) in zip(fr,S):
        g=np.clip(d0/d,.75,1.33);out.append(np.stack([cv2.LUT(x[...,k],np.clip((np.arange(256)-m[k])*g[k]+m0[k],0,255).astype(np.uint8)) for k in range(3)],-1))
    # رعشة اللون الموضعية: الألوان العريضة (مش التفاصيل) بتتنعّم على الزمن
    lo=np.stack([cv2.GaussianBlur(cv2.resize(x,(45,80),interpolation=cv2.INTER_AREA).astype(np.float32),(0,0),3) for x in out]);w=np.exp(-.5*(np.arange(-24,25)/9.)**2)
    pad=np.pad(lo,((24,24),(0,0),(0,0),(0,0)),'edge');sm=sum(pad[i:i+len(lo)]*w[i] for i in range(49))/w.sum()
    return [np.clip(x+cv2.resize(sm[i]-lo[i],(x.shape[1],x.shape[0])),0,255).astype(np.uint8) for i,x in enumerate(out)]
def live(c,o):
    """لقطة شخصيات بتتحرك (public/mv/<mv>.mp4): بتتمدد على مدة المشهد، ٣٠ صورة في الثانية، مع زووم خفيف"""
    f=P('mv',c['mv']+'.mp4');n=max(2,round(c['dur']*FPS));cap=cv2.VideoCapture(f);L=(cap.get(7)-1)/cap.get(5)-c.get('at',0);sp=min(c.get('speed',1),L/c['dur'])
    raw=subprocess.run([FF,'-v','error','-ss',str(c.get('at',0)),'-i',f,'-vf',f"setpts=PTS/{sp},minterpolate=fps={FPS}:mi_mode=mci:mc_mode=aobmc:me_mode=bidir,scale={W}:{H}:force_original_aspect_ratio=increase:flags=lanczos,crop={W}:{H},unsharp=5:5:.7",'-f','rawvideo','-pix_fmt','bgr24','-'],capture_output=True).stdout
    fr=np.frombuffer(raw,np.uint8);m=len(fr)//(W*H*3);fr=fr[:m*W*H*3].reshape(m,H,W,3);fr=tone(fr);a,b=c.get('from',[.5,.5,1.02]),c.get('to',[.5,.5,1.1]);ez=E[c.get('ease','io')];p=enc(o)
    for i in range(n):
        q=ez(i/(n-1));z=a[2]+(b[2]-a[2])*q;x=(a[0]+(b[0]-a[0])*q)*W;y=(a[1]+(b[1]-a[1])*q)*H;x=min(max(x,W/2/z),W-W/2/z);y=min(max(y,H/2/z),H-H/2/z)
        p.stdin.write(look(cv2.warpAffine(fr[min(i,m-1)],np.float32([[z,0,W/2-x*z],[0,z,H/2-y*z]]),(W,H),flags=cv2.INTER_LINEAR),c,i))
    p.stdin.close();p.wait()
def job(a):
    k,c=a;o=P('c',k+'.mp4');sig=hashlib.md5(('v3'+json.dumps(c,sort_keys=True)+(str(os.path.getmtime(P('ph',c['src']+'.jpg'))) if 'src' in c else str(os.path.getmtime(P('mv',c['mv']+'.mp4'))) if 'mv' in c else '')).encode()).hexdigest();S=o+'.sig'
    if os.path.exists(o) and os.path.exists(S) and open(S).read()==sig:return k,'='
    try:(still if 'src' in c else live if 'mv' in c else clip)(c,o);open(S,'w').write(sig);return k,'ok'
    except Exception as e:return k,'x '+repr(e)[:200]
if __name__=='__main__':
    C=json.load(open(os.path.join(R,'src',os.environ.get('EP',''),'cuts.json')));w=sys.argv[2:];os.makedirs(P('c'),exist_ok=True)
    with mp.get_context('fork').Pool(3) as pool:
        for r in pool.imap_unordered(job,[(k,c) for k,c in C.items() if not w or k in w]):print(*r,flush=True)
