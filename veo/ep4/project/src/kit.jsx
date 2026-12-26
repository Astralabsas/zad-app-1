import React from 'react';
import {AbsoluteFill,Img,staticFile,useCurrentFrame,useVideoConfig,interpolate,Easing} from 'remotion';
import rough from 'roughjs/bundled/rough.esm.js';
export const C={ink:'#0c3b2a',em:'#12633f',lime:'#dbe78b',cream:'#f4ecd6',sand:'#dcc9a3',red:'#c9241f',mint:'#7ae3b6',night:'#071c15'};
export const i=(n)=>staticFile('i/'+n+'.png');
export const cl={extrapolateLeft:'clamp',extrapolateRight:'clamp'};
export const useT=()=>useCurrentFrame()/useVideoConfig().fps;
export const lerp=(t,a,b,x,y,e=Easing.bezier(.3,0,.2,1))=>interpolate(t,[a,b],[x,y],{...cl,easing:e});
export const pop=(t,s,d=.38)=>t<s?0:interpolate(t,[s,s+d],[0,1],{...cl,easing:Easing.out(Easing.back(1.9))});
// حركة قصاصات: ٨ صور في الثانية
export const wob=(t,seed=0,a=1.1)=>Math.sin(Math.floor(t*8)*2.4+seed*1.7)*a;
export const Paper=({color=C.sand,grid,children})=><AbsoluteFill style={{background:color}}>
  {grid?<AbsoluteFill style={{backgroundImage:'linear-gradient(#0c3b2a1c 2px,transparent 2px),linear-gradient(90deg,#0c3b2a1c 2px,transparent 2px)',backgroundSize:'90px 90px'}}/>:null}{children}</AbsoluteFill>;
export const Grain=()=>{const k=Math.floor(useT()*8);return <AbsoluteFill style={{backgroundImage:`url(${i('paper')})`,backgroundPosition:`${(k*173)%512}px ${(k*97)%512}px`,mixBlendMode:'multiply',opacity:.75}}/>};
const wave=(n,len)=>{let d='';for(let x=0;x<=len;x+=6)d+=(x?'L':'M')+x+' '+(20+Math.sin(x/14+n*1.05)*15*Math.cos(x/42+n*1.5)).toFixed(1);return d};
const Edge=({len,c})=><svg width={len} height={40} style={{background:'#a3cfb1',display:'block'}}>{[0,1,2,3,4,5].map(n=><path key={n} d={wave(n,len)} fill="none" stroke={c} strokeWidth={1.7}/>)}<path d={`M0 2H${len}M0 38H${len}`} stroke={c} strokeWidth={3}/></svg>;
export const Border=React.memo(({c=C.em})=><AbsoluteFill><div style={{position:'absolute',top:0,left:0}}><Edge len={1080} c={c}/></div><div style={{position:'absolute',bottom:0,left:0}}><Edge len={1080} c={c}/></div>
 {[40,1080].map(x=><div key={x} style={{position:'absolute',left:x,top:0,transformOrigin:'0 0',transform:'rotate(90deg)'}}><Edge len={1920} c={c}/></div>)}</AbsoluteFill>);
export const Rosette=({r=300,n=14,c=C.lime,w=2,turn=0,k=9})=><svg width={r*2} height={r*2} viewBox={`${-r} ${-r} ${2*r} ${2*r}`} style={{overflow:'visible'}}>{Array.from({length:n},(_,j)=>{let d='';for(let a=0;a<=360;a+=2){const q=a*Math.PI/180,R=r*(.72+.24*Math.sin(k*q+j*.45+turn));d+=(a?'L':'M')+(Math.cos(q)*R).toFixed(1)+' '+(Math.sin(q)*R).toFixed(1)}return <path key={j} d={d+'Z'} fill="none" stroke={c} strokeWidth={w} opacity={.75}/>})}</svg>;
export const Cut=({src,x,y,w,s=0,rot=0,from='pop',seed=0,flip,still,style,raw})=>{const t=useT(),p=pop(t,s);if(t<s)return null;
 const dx=from==='left'?(1-p)*-900:from==='right'?(1-p)*900:0,dy=from==='up'?(1-p)*900:from==='down'?(1-p)*-900:0,k=from==='pop'?p:1;
 return <Img src={i((raw?'':'o_')+src)} style={{position:'absolute',left:x,top:y,width:w,transform:`translate(-50%,-50%) translate(${dx}px,${dy}px) rotate(${rot+(still?0:wob(t,seed))}deg) scale(${k*(flip?-1:1)},${k})`,...style}}/>};
export const Strip=({lines,y,s=0,size=92,bg=C.lime,x=540,rot=-1.5,step=.16})=>{const t=useT();if(t<s)return null;
 return <div style={{position:'absolute',left:x,top:y,transform:`translate(-50%,0) rotate(${rot}deg)`,display:'flex',flexDirection:'column',alignItems:'center'}}>{lines.map((l,n)=>{const p=lerp(t,s+n*step,s+n*step+.22,0,1);
 return <div key={n} style={{direction:'rtl',whiteSpace:'nowrap',background:bg,color:C.ink,fontFamily:'Alex',fontWeight:800,fontSize:size,lineHeight:1.38,padding:'0 34px',marginTop:n?-10:0,clipPath:`inset(-10px -10px -10px ${(1-p)*105}%)`}}>{l.map((g,m)=><span key={m} style={{color:g.c}}>{g.t??g}</span>)}</div>})}</div>};
export const Stamp=({text,x,y,s,size=64,c=C.red,rot=-12})=>{const t=useT();if(t<s)return null;const k=lerp(t,s,s+.13,2.4,1,Easing.in(Easing.quad));
 return <div style={{position:'absolute',left:x,top:y,transform:`translate(-50%,-50%) rotate(${rot}deg) scale(${k})`,opacity:lerp(t,s,s+.1,0,.93),border:`7px double ${c}`,outline:`4px solid ${c}`,outlineOffset:5,color:c,fontFamily:'Alex',fontWeight:900,fontSize:size,padding:'2px 26px',whiteSpace:'nowrap',direction:'rtl',background:'#fffe'}}>{text}</div>};
export const Src=({children,dark})=><div style={{position:'absolute',top:62,right:70,direction:'rtl',fontFamily:'Alex',fontWeight:500,fontSize:28,color:dark?'#fffc':'#0c3b2acc'}}>{children}</div>;
export const Card=({x,y,w,h,rot=0,s=0,children,bg='#fffdf6',pin,seed=0,style})=>{const t=useT();if(t<s)return null;
 return <div style={{position:'absolute',left:x,top:y,width:w,height:h,background:bg,boxShadow:'0 16px 26px #0004',transform:`translate(-50%,-50%) rotate(${rot+wob(t,seed,.5)}deg) scale(${pop(t,s)})`,...style}}>{children}{pin?<div style={{position:'absolute',left:'50%',top:-16,width:40,height:40,marginLeft:-20,borderRadius:99,background:`radial-gradient(circle at 35% 30%,#ff8a80,${C.red} 60%)`,boxShadow:'0 9px 8px #0005'}}/>:null}</div>};
export const Num=({x,y,size,c=C.ink,children,s=0,style})=>{const t=useT();if(t<s)return null;return <div style={{position:'absolute',left:x,top:y,transform:`translate(-50%,-50%) scale(${pop(t,s)})`,fontFamily:'Alex',fontWeight:900,fontSize:size,color:c,whiteSpace:'nowrap',direction:'rtl',lineHeight:1.1,...style}}>{children}</div>};
// كاميرا: [وقت، مركز س، مركز ص، زووم]
export const Cam=({k,children})=>{const t=useT();const v=(n)=>k.length>1?interpolate(t,k.map(a=>a[0]),k.map(a=>a[n]),{...cl,easing:Easing.bezier(.6,0,.15,1)}):k[0][n];
 return <AbsoluteFill style={{transformOrigin:'0 0',transform:`translate(540px,900px) scale(${v(3)}) translate(${-v(1)}px,${-v(2)}px)`}}>{children}</AbsoluteFill>};
// خط بالإيد (Rough.js): بيترسم مع الكلمة وبيتهز زي القلم. k: نوع الشكل، p: قياساته
const RG=rough.generator();
export const Mark=({k='ellipse',p,s=0,d=.38,c=C.red,w=10,seed=3,o})=>{const t=useT();if(t<s)return null;
 const S=RG.toPaths(RG[k](...p,{seed:seed+Math.floor((t-s)*6)%3,stroke:c,strokeWidth:w,roughness:2.4,bowing:1.6,...o})),q=lerp(t,s,s+d,0,1,Easing.out(Easing.quad));
 return <svg width="1080" height="1920" style={{position:'absolute',left:0,top:0,overflow:'visible'}}>{S.map((a,n)=><path key={n} d={a.d} fill="none" stroke={c} strokeWidth={w} strokeLinecap="round" pathLength="1" strokeDasharray="1 1" strokeDashoffset={1-q}/>)}</svg>};
export const Arrow=({p,s=0,c=C.red,w=10,h=46,seed=5})=>{const [a,b]=p.slice(-2),g=Math.atan2(b[1]-a[1],b[0]-a[0]),H=[2.55,-2.55].map(e=>[b[0]+Math.cos(g+e)*h,b[1]+Math.sin(g+e)*h]);
 return <><Mark k="curve" p={[p]} s={s} c={c} w={w} seed={seed} d={.3} o={{roughness:1.4}}/>{H.map((e,n)=><Mark key={n} k="line" p={[b[0],b[1],e[0],e[1]]} s={s+.24} c={c} w={w} seed={seed+n} d={.14} o={{roughness:1.2}}/>)}</>};
