import React,{useLayoutEffect,useRef,useState} from 'react';
import {AbsoluteFill,Img,staticFile,interpolate,Easing,delayRender,continueRender,useCurrentFrame} from 'remotion';
import {C,cl,useT,lerp,pop,Mark,Rosette,i} from './kit';
const VS='attribute vec2 p;varying vec2 v;void main(){v=p*.5+.5;gl_Position=vec4(p,0.,1.);}';
// كاميرا بعمق حقيقي: كل نقطة بتتحرك على قد قربها من العدسة
const FS=`precision highp float;varying vec2 v;uniform sampler2D m,d;uniform vec2 o,c,r;uniform float z,k,f;
vec2 at(float e){float s=z*(1.+k*(e-f));return c+(v-.5)*r/s-o*(e-f);}
void main(){float e=f;for(int n=0;n<14;n++){vec2 u=at(e);e=mix(e,texture2D(d,vec2(u.x,1.-u.y)).r,.55);}vec2 u=at(e);gl_FragColor=texture2D(m,vec2(u.x,1.-u.y));}`;
const load=(s)=>new Promise((ok,no)=>{const x=new Image();x.onload=()=>ok(x);x.onerror=no;x.src=s});
export const Shot=({src,from=[.5,.5,1.05],to=[.5,.5,1.18],dur=2,s=0,pan=[.02,0],k=.35,focus=.5,shake=1,filter,w=1080,h=1920,ease=Easing.out(Easing.quad)})=>{
 const cv=useRef(),st=useRef(),[ok,set]=useState(0),[hd]=useState(()=>delayRender('shot '+src)),t=useT();
 useLayoutEffect(()=>{let on=true;Promise.all([load(staticFile(`ph/${src}.jpg`)),load(staticFile(`ph/${src}_d.jpg`))]).then(([a,b])=>{if(!on)return;
  const g=cv.current.getContext('webgl',{preserveDrawingBuffer:true,antialias:false}),P=g.createProgram();for(const [y,q] of [[g.VERTEX_SHADER,VS],[g.FRAGMENT_SHADER,FS]]){const S=g.createShader(y);g.shaderSource(S,q);g.compileShader(S);g.attachShader(P,S)}g.linkProgram(P);g.useProgram(P);
  g.bindBuffer(g.ARRAY_BUFFER,g.createBuffer());g.bufferData(g.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),g.STATIC_DRAW);const L=g.getAttribLocation(P,'p');g.enableVertexAttribArray(L);g.vertexAttribPointer(L,2,g.FLOAT,false,0,0);
  [[a,'m'],[b,'d']].forEach(([im,n],j)=>{g.activeTexture(g.TEXTURE0+j);g.bindTexture(g.TEXTURE_2D,g.createTexture());g.texImage2D(g.TEXTURE_2D,0,g.RGB,g.RGB,g.UNSIGNED_BYTE,im);for(const [e,x] of [[g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE],[g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE],[g.TEXTURE_MIN_FILTER,g.LINEAR],[g.TEXTURE_MAG_FILTER,g.LINEAR]])g.texParameteri(g.TEXTURE_2D,e,x);g.uniform1i(g.getUniformLocation(P,n),j)});
  st.current={g,P,A:a.width/a.height};set(1)});return()=>{on=false}},[src]);
 useLayoutEffect(()=>{if(!ok)return;const {g,P,A}=st.current,u=(n)=>g.getUniformLocation(P,n),q=ease(Math.min(1,Math.max(0,(t-s)/dur))),v=(n)=>from[n]+(to[n]-from[n])*q,B=w/h,r=A>B?[B/A,1]:[1,A/B];
  const sx=(Math.sin(t*2.3)+Math.sin(t*5.1)*.4)*.0011*shake,sy=(Math.cos(t*1.9)+Math.sin(t*4.3)*.4)*.0011*shake;
  g.viewport(0,0,w,h);g.uniform2f(u('o'),pan[0]*(q-.5)*2,pan[1]*(q-.5)*2);g.uniform2f(u('c'),v(0)+sx,1-v(1)+sy);g.uniform2f(u('r'),r[0],r[1]);g.uniform1f(u('z'),v(2));g.uniform1f(u('k'),k*(q));g.uniform1f(u('f'),focus);g.drawArrays(g.TRIANGLES,0,3);continueRender(hd)});
 return <canvas ref={cv} width={w} height={h} style={{position:'absolute',left:0,top:0,width:w,height:h,filter}}/>};
// طبقة الفيلم فوق أي لقطة: خطوط رأسية رفيعة، حبيبات، تعتيم الأطراف
export const Film=({v=1})=>{const k=Math.floor(useCurrentFrame()/2);return <><AbsoluteFill style={{background:'radial-gradient(ellipse 75% 70% at 50% 46%,transparent 55%,#04120d99 100%)',opacity:v}}/><AbsoluteFill style={{background:'linear-gradient(transparent 66%,#04120dcc 100%)'}}/>
 <AbsoluteFill style={{backgroundImage:'repeating-linear-gradient(90deg,#fff1 0 1px,transparent 1px 5px)',mixBlendMode:'overlay'}}/><AbsoluteFill style={{backgroundImage:`url(${i('paper')})`,backgroundPosition:`${(k*173)%512}px ${(k*97)%512}px`,mixBlendMode:'overlay',opacity:.22}}/></>};
// صندوق الاقتباس الأخضر ببرواز مزدوج
export const Tag=({text,x=540,y,s=0,size=64,c='#0f5a38',bg='#d5eecb',rot=0})=>{const t=useT();if(t<s)return null;const p=lerp(t,s,s+.2,0,1);return <div style={{position:'absolute',left:x,top:y,transform:`translate(-50%,-50%) rotate(${rot}deg) scale(${lerp(t,s,s+.22,1.25,1)})`,opacity:p,background:bg,color:c,border:`4px solid ${c}`,outline:`5px solid ${bg}`,boxShadow:`0 0 0 9px ${c},0 14px 30px #0008`,fontFamily:'Alex',fontWeight:800,fontSize:size,padding:'6px 34px 12px',whiteSpace:'nowrap',direction:'rtl'}}>{text}</div>};
export const Src2=({children})=><div style={{position:'absolute',right:76,top:1356,direction:'rtl',fontFamily:'Alex',fontWeight:500,fontSize:26,color:'#fffd',textShadow:'0 2px 6px #000a'}}>{children}</div>;
export const Bug=()=><><div style={{position:'absolute',left:74,top:74,fontFamily:'Alex',fontWeight:600,fontSize:32,color:'#fff',textShadow:'0 2px 8px #0009'}}>حكاية بيت</div><div style={{position:'absolute',right:74,top:62,display:'flex',alignItems:'center',gap:12,direction:'rtl'}}><div style={{width:58,height:58,borderRadius:15,background:'#fcf9f0',display:'grid',placeItems:'center'}}><Img src={i('logo').replace('.png','.svg')} style={{width:48}}/></div><div style={{fontFamily:'Alex',fontWeight:900,fontSize:46,color:'#fff',textShadow:'0 2px 8px #0009'}}>زاد</div></div></>;

export const Hook2=({at,d})=>{const t=useT(),a=at('ثمنطعش'),b=at('وقبل')-.06,c=at('خلص')-.04,q=at('طيب')-.05,m=at('مين');
 return <AbsoluteFill style={{background:'#000'}}>
 {t<b?<Shot src="dad_salary" from={[.52,.40,1.25]} to={[.55,.36,1.5]} dur={b} pan={[.03,.01]}/>
 :t<c?<Shot src="t_dad" s={b} from={[.55,.44,1.5]} to={[.6,.52,1.75]} dur={c-b} pan={[-.03,0]}/>
 :t<q?<Shot src="dad_wallet" s={c} from={[.5,.40,1.02]} to={[.5,.27,1.55]} dur={q-c+.2} pan={[.02,-.01]} ease={Easing.bezier(.1,.9,.2,1)}/>
 :<Shot src="dad_wallet" s={q} from={[.5,.175,2.5]} to={[.5,.17,3.0]} dur={d-q} pan={[.015,0]} filter="grayscale(1) contrast(1.25) brightness(.82)"/>}
 <Film/>
 {t<b?<Tag text="18,000 ريال في الشهر" y={1240} s={a} size={72}/>:null}
 {t>=c&&t<q?<Tag text="الرصيد: صفر" y={1240} s={at('الراتب')} size={80} c="#a81712" bg="#ffe3d6"/>:null}
 {t>=m-.05?<div style={{position:'absolute',top:1150,width:1080,textAlign:'center',direction:'rtl',fontFamily:'Alex',fontWeight:900,fontSize:170,color:'#fff',textShadow:'0 10px 40px #000',transform:`scale(${lerp(t,m-.05,m+.1,1.6,1)})`}}>مين <span style={{color:'#ff4b3e'}}>أكله؟</span></div>:null}
 {t>=m+.3?<Mark k="line" p={[215,1372,640,1358]} s={m+.3} w={13} c="#ff4b3e"/>:null}
 {t<b?<Src2>مشهد تمثيلي</Src2>:null}</AbsoluteFill>};
export const Sting2=()=>{const t=useT();return <AbsoluteFill style={{background:'#000'}}><Shot src="dad_wallet" from={[.5,.17,3.0]} to={[.5,.17,3.35]} dur={1.9} pan={[.01,0]} filter="grayscale(1) contrast(1.2) brightness(.62)"/><Film/>
 <div style={{position:'absolute',left:540-560,top:900-560,opacity:lerp(t,.1,.5,0,1),rotate:`${t*22}deg`}}><Rosette r={560} n={16} c="#cfe8c455" turn={t}/></div>
 <div style={{position:'absolute',left:540,top:900,transform:`translate(-50%,-50%) rotate(-3deg) scale(${lerp(t,.12,.27,2.8,1,Easing.in(Easing.quad))})`,opacity:lerp(t,.12,.2,0,1),background:'#cfe8c4',padding:'26px 74px 58px',border:'9px double #0f5a38',outline:'16px solid #cfe8c4',boxShadow:'0 0 0 24px #0f5a38,0 40px 90px #000c',textAlign:'center'}}><div style={{fontFamily:'Rakkas',fontSize:230,lineHeight:1.05,color:'#0f5a38',whiteSpace:'nowrap',direction:'rtl'}}>حكاية بيت</div></div>
 <div style={{position:'absolute',top:1200,width:1080,textAlign:'center',direction:'rtl',fontFamily:'Alex',fontWeight:700,fontSize:50,color:'#fff',opacity:lerp(t,.6,.8,0,1),textShadow:'0 4px 14px #000'}}>مين ياكل الراتب؟</div></AbsoluteFill>};
