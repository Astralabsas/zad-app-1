import React from 'react';
import {AbsoluteFill,Img,OffthreadVideo,Sequence,staticFile,interpolate,Easing,useCurrentFrame} from 'remotion';
import {C,cl,useT,lerp,pop,Mark,Rosette,i} from './kit';
// اللقطات بتتجهز برّه (tools/camera.py) وهنا بتتعرض بس
export const Shot=({id,s=0,filter,style})=>{const fps=30;return <Sequence from={Math.round(s*fps)} layout="none"><OffthreadVideo muted src={staticFile(`c/${id}.mp4`)} style={{position:'absolute',left:0,top:0,width:1080,height:1920,filter,...style}}/></Sequence>};
// صندوق الاقتباس الأخضر ببرواز مزدوج
export const Tag=({text,x=540,y,s=0,size=64,c='#0f5a38',bg='#d5eecb',rot=0})=>{const t=useT();if(t<s)return null;const p=lerp(t,s,s+.2,0,1);return <div style={{position:'absolute',left:x,top:y,transform:`translate(-50%,-50%) rotate(${rot}deg) scale(${lerp(t,s,s+.22,1.25,1)})`,opacity:p,background:bg,color:c,border:`4px solid ${c}`,outline:`5px solid ${bg}`,boxShadow:`0 0 0 9px ${c},0 14px 30px #0008`,fontFamily:'Alex',fontWeight:800,fontSize:size,padding:'6px 34px 12px',whiteSpace:'nowrap',direction:'rtl'}}>{text}</div>};
export const Src2=({children})=><div style={{position:'absolute',right:76,top:1356,direction:'rtl',fontFamily:'Alex',fontWeight:500,fontSize:26,color:'#fffd',textShadow:'0 2px 6px #000a'}}>{children}</div>;
export const Bug=()=><><div style={{position:'absolute',left:74,top:74,fontFamily:'Alex',fontWeight:600,fontSize:32,color:'#fff',textShadow:'0 2px 8px #0009'}}>حكاية بيت</div><div style={{position:'absolute',right:74,top:62,display:'flex',alignItems:'center',gap:12,direction:'rtl'}}><div style={{width:58,height:58,borderRadius:15,background:'#fcf9f0',display:'grid',placeItems:'center'}}><Img src={i('logo').replace('.png','.svg')} style={{width:48}}/></div><div style={{fontFamily:'Alex',fontWeight:900,fontSize:46,color:'#fff',textShadow:'0 2px 8px #0009'}}>زاد</div></div></>;

export const Hook2=({at,d})=>{const t=useT(),a=at('ثمنطعش'),b=at('وقبل')-.06,c=at('خلص')-.04,q=at('طيب')-.05,m=at('مين');
 return <AbsoluteFill style={{background:'#000'}}>
 {t<b?<Shot id="h1"/>
 :t<c?<Shot id="h2" s={b}/>
 :t<q?<Shot id="h3" s={c}/>
 :<Shot id="h4" s={q}/>}
  {t<b?<Tag text="18,000 ريال في الشهر" y={1240} s={a} size={72}/>:null}
 {t>=c&&t<q?<Tag text="الرصيد: صفر" y={1240} s={at('الراتب')} size={80} c="#a81712" bg="#ffe3d6"/>:null}
 {t>=m-.05?<div style={{position:'absolute',top:1150,width:1080,textAlign:'center',direction:'rtl',fontFamily:'Alex',fontWeight:900,fontSize:170,color:'#fff',textShadow:'0 10px 40px #000',transform:`scale(${lerp(t,m-.05,m+.1,1.6,1)})`}}>مين <span style={{color:'#ff4b3e'}}>أكله؟</span></div>:null}
 {t>=m+.3?<Mark k="line" p={[215,1372,640,1358]} s={m+.3} w={13} c="#ff4b3e"/>:null}
 {t<b?<Src2>مشهد تمثيلي</Src2>:null}</AbsoluteFill>};
export const Sting2=()=>{const t=useT();return <AbsoluteFill style={{background:'#000'}}><Shot id="h5"/> <div style={{position:'absolute',left:540-560,top:900-560,opacity:lerp(t,.1,.5,0,1),rotate:`${t*22}deg`}}><Rosette r={560} n={16} c="#cfe8c455" turn={t}/></div>
 <div style={{position:'absolute',left:540,top:900,transform:`translate(-50%,-50%) rotate(-3deg) scale(${lerp(t,.12,.27,2.8,1,Easing.in(Easing.quad))})`,opacity:lerp(t,.12,.2,0,1),background:'#cfe8c4',padding:'26px 74px 58px',border:'9px double #0f5a38',outline:'16px solid #cfe8c4',boxShadow:'0 0 0 24px #0f5a38,0 40px 90px #000c',textAlign:'center'}}><div style={{fontFamily:'Rakkas',fontSize:230,lineHeight:1.05,color:'#0f5a38',whiteSpace:'nowrap',direction:'rtl'}}>حكاية بيت</div></div>
 <div style={{position:'absolute',top:1200,width:1080,textAlign:'center',direction:'rtl',fontFamily:'Alex',fontWeight:700,fontSize:50,color:'#fff',opacity:lerp(t,.6,.8,0,1),textShadow:'0 4px 14px #000'}}>مين ياكل الراتب؟</div></AbsoluteFill>};
