import React from 'react';
import {AbsoluteFill,Img,staticFile,Easing} from 'remotion';
import {useT,lerp,pop,i} from '../kit';
import {txt} from '../film';
// هوية الحلقة ٣: كحلي ليلي ودهبي، خطوط رفيعة، من غير ورق ولا قصاصات
export const K={night:'#070c1c',navy:'#0e1833',gold:'#e9c37c',gold2:'#b98a3c',ivory:'#fbf3e2',red:'#ff5a4a'};
export const GOLD='linear-gradient(178deg,#fff3cf 12%,#ecc77f 46%,#b7852f 82%)';
const W={position:'absolute',left:0,width:1080,direction:'rtl',textAlign:'center',fontFamily:'Alex',lineHeight:1.28};
// سطر دهبي بيطلع من تحت خط
export const Au=({y,s,size=130,w=900,children,out,plain,sh='#000'})=>{const t=useT();if(t<s||(out&&t>=out))return null;const p=lerp(t,s,s+.4,0,1,Easing.out(Easing.cubic));
 return <div style={{...W,top:y,opacity:p,filter:`drop-shadow(0 6px 18px ${sh}) drop-shadow(0 0 3px ${sh}) blur(${(1-p)*10}px)`,transform:`translateY(${(1-p)*46}px) scale(${1+.03*lerp(t,s,s+3,0,1,Easing.linear)})`}}><span style={{fontSize:size,fontWeight:w,whiteSpace:'nowrap',padding:'0 20px 14px',...(plain?{color:plain}:{background:GOLD,WebkitBackgroundClip:'text',color:'transparent'})}}>{children}</span></div>};
export const Rule=({y,s,w=420,c=K.gold})=>{const t=useT(),p=lerp(t,s,s+.5,0,1);return <div style={{position:'absolute',top:y,left:540-w*p/2,width:w*p,height:3,background:`linear-gradient(90deg,#0000,${c},#0000)`}}/>};
// لوحة زجاج داكنة ببرواز دهبي رفيع
export const Plate=({y,s,out,children,w,size=66,c=K.ivory,pad='16px 52px 26px',style})=>{const t=useT();if(t<s||(out&&t>=out))return null;const p=lerp(t,s,s+.32,0,1,Easing.out(Easing.cubic));
 return <div style={{position:'absolute',top:y,left:540,width:w,transform:`translate(-50%,${(1-p)*40}px)`,opacity:p,background:'linear-gradient(#111c3ae8,#070c1cf2)',border:`2px solid ${K.gold}`,borderRadius:20,boxShadow:'0 24px 60px #000a,inset 0 0 0 7px #070c1c,inset 0 0 0 8px #e9c37c55',padding:pad,...txt(size,800,c),whiteSpace:'nowrap',...style}}>{children}</div>};
// اسم المكان الحقيقي
export const Place=({city,spot,s=0,out,real=true})=>{const t=useT();if(t<s||(out&&t>=out))return null;const p=lerp(t,s+.1,s+.5,0,1,Easing.out(Easing.cubic));
 return <div style={{position:'absolute',right:84,top:190,direction:'rtl',textAlign:'right',fontFamily:'Alex',color:'#fff',filter:'drop-shadow(0 3px 10px #000) drop-shadow(0 0 3px #000)'}}><div style={{position:'absolute',right:-18,top:14,width:5,height:(real?176:120)*p,background:K.gold}}/><div style={{fontSize:86,fontWeight:900,lineHeight:1.15,clipPath:`inset(-10px 0 -20px ${(1-p)*100}%)`}}>{city}</div><div style={{fontSize:42,fontWeight:600,color:K.gold,opacity:p,lineHeight:1.4}}>{spot}</div>{real?<div style={{fontSize:28,fontWeight:500,opacity:p*.9}}>تصوير حقيقي</div>:null}</div>};
export const Note=({children,y=1362})=><div style={{position:'absolute',right:84,top:y,direction:'rtl',fontFamily:'Alex',fontWeight:500,fontSize:27,color:'#fffd',textShadow:'0 1px 6px #000,0 0 3px #000'}}>{children}</div>;
export const Act=()=><Note>مشهد تمثيلي</Note>;
// علامة الشطب على المشتبه
export const Clear=({s,y,text='بريء'})=>{const t=useT();if(t<s)return null;const k=lerp(t,s,s+.14,2.2,1,Easing.in(Easing.quad));return <div style={{position:'absolute',left:540,top:y,transform:`translate(-50%,-50%) rotate(-7deg) scale(${k})`,opacity:lerp(t,s,s+.08,0,1),...txt(104,900,K.gold),border:`7px solid ${K.gold}`,outline:`2px solid ${K.gold}`,outlineOffset:8,borderRadius:14,padding:'0 46px 14px',background:'#070c1ccc'}}>{text}</div>};
// إشعار الموبايل
export const Notif=({y,s,out,icon,app,title,body,when='الآن',size=1})=>{const t=useT();if(t<s||(out&&t>=out))return null;const p=lerp(t,s,s+.38,0,1,Easing.out(Easing.back(1.4)));
 return <div style={{position:'absolute',left:90,top:y,width:900,transform:`translateY(${(1-p)*-160}px) scale(${size})`,opacity:Math.min(1,p*1.6),background:'#f7f4eef2',borderRadius:46,boxShadow:'0 30px 70px #000b',padding:'30px 36px 36px',direction:'rtl',display:'flex',gap:28,alignItems:'center',fontFamily:'Alex',color:'#141414'}}><div style={{width:116,height:116,borderRadius:28,flex:'none',background:icon?'#fcf9f0':'linear-gradient(#27406f,#14213f)',boxShadow:'0 0 0 1px #0002',display:'grid',placeItems:'center'}}>{icon??<svg width="66" height="66" viewBox="0 0 24 24" fill="none" stroke="#e9c37c" strokeWidth="1.8" strokeLinejoin="round"><path d="M3 9.5 12 4l9 5.5zM5 10v8M9.7 10v8M14.3 10v8M19 10v8M3 20h18"/></svg>}</div>
  <div style={{flex:1}}><div style={{display:'flex',justifyContent:'space-between',fontSize:32,fontWeight:600,color:'#666'}}><span>{app}</span><span>{when}</span></div><div style={{fontSize:52,fontWeight:900,lineHeight:1.35}}>{title}</div>{body?<div style={{fontSize:38,fontWeight:600,lineHeight:1.4}}>{body}</div>:null}</div></div>};
export const Logo=({w=84})=><Img src={i('logo').replace('.png','.svg')} style={{width:w}}/>;
// برواز رفيع بزوايا، بدل البرواز المزخرف القديم
export const Frame3=()=><svg width="1080" height="1920" style={{position:'absolute'}}><rect x="26" y="26" width="1028" height="1868" fill="none" stroke={K.gold} strokeOpacity=".55" strokeWidth="2"/>{[[26,26,1,1],[1054,26,-1,1],[26,1894,1,-1],[1054,1894,-1,-1]].map(([x,y,a,b],n)=><g key={n} transform={`translate(${x} ${y}) scale(${a} ${b})`} fill="none" stroke={K.gold}><path d="M0 96V0H96" strokeWidth="6"/><path d="M14 66V14H66" strokeWidth="2"/></g>)}</svg>;
export const Bug3=()=><><div style={{position:'absolute',left:74,top:70,direction:'rtl',fontFamily:'Alex',fontWeight:700,fontSize:32,color:K.gold,textShadow:'0 2px 8px #000'}}>حكاية بيت · 3</div><div style={{position:'absolute',right:74,top:60,display:'flex',alignItems:'center',gap:12,direction:'rtl'}}><div style={{width:58,height:58,borderRadius:15,background:'#fcf9f0',display:'grid',placeItems:'center'}}><Logo w={48}/></div><div style={{fontFamily:'Alex',fontWeight:900,fontSize:46,color:'#fff',textShadow:'0 2px 8px #000'}}>زاد</div></div></>;
// لمعة دهبية بتعدي بين المشاهد
export const Sweep=({d=.42})=>{const t=useT(),x=lerp(t,0,d,-900,1300,Easing.inOut(Easing.quad));return <AbsoluteFill style={{overflow:'hidden',mixBlendMode:'screen'}}><div style={{position:'absolute',left:x,top:-300,width:620,height:2600,transform:'rotate(14deg)',background:'linear-gradient(90deg,#0000,#e9a94055 30%,#fff1c8d0 50%,#e9a94055 70%,#0000)',filter:'blur(26px)'}}/></AbsoluteFill>};
export const Night=({children})=><AbsoluteFill style={{background:`radial-gradient(circle at 50% 36%,#1c2f60,${K.night} 72%)`}}>{children}</AbsoluteFill>;
// غبار دهبي هادي
export const Dust=({n=46,seed=1})=>{const t=useT();return <svg width="1080" height="1920" style={{position:'absolute',mixBlendMode:'screen'}}>{Array.from({length:n},(_,k)=>{const r=(a)=>{const v=Math.sin((k+1)*a*seed)*43758.5;return v-Math.floor(v)},x=r(12.9)*1080+Math.sin(t*.6+k)*22,y=(r(78.2)*1920-t*(14+r(3.1)*34)+1920*4)%1920;return <circle key={k} cx={x} cy={y} r={1.2+r(5.7)*3} fill="#ffdc94" opacity={.18+.5*Math.abs(Math.sin(t*1.1+k*1.7))}/>})}</svg>};
