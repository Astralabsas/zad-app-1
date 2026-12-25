import React from 'react';
import {AbsoluteFill,Img,Sequence,Html5Audio as Audio,staticFile,useCurrentFrame,interpolate} from 'remotion';
import {cl,useT} from './kit';
import * as S from './scenes';
import {Bug,Punch} from './film';
// هيكل أي حلقة: الصوت بيحدد الوقت، وكل مشهد بياخد at('كلمة'). الحلقة ١ في index.jsx وفضلت زي ما هي
const FPS=30,F=(s)=>Math.round(s*FPS),norm=(w)=>w.replace(/[^\u0621-\u064A]/g,'');
export const cuts=(EDIT)=>{const cutOf=(sc,id)=>EDIT.cuts[sc].find(c=>c.id===id);return {cutOf,
 Cuts:({id})=>{const L=EDIT.cuts[id];return L.map((c,n)=>c.id?<Sequence key={c.id} from={F(c.s)} durationInFrames={n<L.length-1?F(L[n+1].s)-F(c.s):Infinity} layout="none"><Punch id={c.id}/></Sequence>:null)},
 useIn:(sc)=>{const t=useT();return (id)=>{const c=cutOf(sc,id);return t>=F(c.s)/30&&t<F(c.s+c.d)/30}}}};
export const episode=({VO,EDIT,scenes,Sting,sting=1.9,SFX,TEARS,voice,turn,noBug,capTop,capHide,music=['m_case','m_warm_l',.2],Frame,TopBug=Bug,capOn='#fff',capOff='#ffffffb5',overlay=null,Trans})=>{
 const {gap,tail}=EDIT;let c=0;const TL=[];
 for(const l of VO){const d=l.dur+(tail[l.id]??gap);TL.push({...l,from:c,d,at:(w,n=0)=>{const h=l.words.filter(x=>norm(x.w)===norm(w));if(!h[n])throw Error(`${l.id}: مفيش «${w}» رقم ${n}`);return h[n].s}});c+=d;if(l.id==='hook'){TL.push({id:'sting',from:c,d:sting});c+=sting}}
 const TOTAL=F(c),by=Object.fromEntries(TL.map(x=>[x.id,x])),abs=(id,w,n)=>by[id].from+(typeof w==='number'?w:by[id].at(w,n)),r0=abs(...turn);
 const Captions=()=>{const t=useCurrentFrame()/FPS;for(const l of TL){if(!l.words||t<l.from||t>=l.from+l.d)continue;const u=t-l.from,g=l.groups.findIndex((x,n)=>u<(l.groups[n+1]?.s??1e9));if(g<0||u<l.groups[g].s-.05||capHide(l,u))return null;const G=l.groups[g];
  return <div style={{position:'absolute',left:140,right:140,top:capTop(l,u)?165:1440,textAlign:'center',direction:'rtl',fontFamily:'Alex',fontWeight:800,fontSize:58,lineHeight:1.3,textShadow:'0 3px 5px #000,0 0 10px #000c,0 0 24px #000b'}}><span>{G.words.map((w,n)=><span key={n} style={{color:u>=w.s-.03?capOn:capOff}}>{w.w+(n<G.words.length-1?' ':'')}</span>)}</span></div>}return null};
 const duck=(b)=>(f)=>{const t=f/FPS;return TL.some(l=>l.words&&t>=l.from&&t<l.from+l.dur)?b:b*1.9};
 const bugs=[[0,by.sting.from],[by.sting.from+sting,noBug(by)[0]],[noBug(by)[1],c]];
 const Video=()=><AbsoluteFill style={{background:'#071c15'}}><style>{`@font-face{font-family:Alex;src:url(${staticFile('f/alex.ttf')});font-weight:100 900}@font-face{font-family:Rakkas;src:url(${staticFile('f/rakkas.ttf')})}`}</style>
  {TL.map(l=>{const X=l.id==='sting'?Sting:scenes[l.id],a=F(l.from),z=F(l.from+l.d);return <Sequence key={l.id} name={l.id} from={a} durationInFrames={z-a}><X at={l.at} d={l.d}/>{l.words?<Audio src={staticFile(`${voice}/${l.id}.wav`)}/>:null}</Sequence>})}
  {TEARS.map(([id,col])=>Trans?<Sequence key={id} name={'trans '+id} from={F(by[id].from)-7} durationInFrames={15}><Trans/><Audio src={staticFile('s/whoosh.wav')} volume={.28}/></Sequence>:<Sequence key={id} name={'tear '+id} from={F(by[id].from)-6} durationInFrames={12}><S.Tear c={col}/><Audio src={staticFile('s/paper.wav')} volume={.5}/></Sequence>)}
  {bugs.map(([a,b])=><Sequence key={a} from={F(a)} durationInFrames={F(b)-F(a)}><TopBug/></Sequence>)}{overlay}{Frame?<Frame/>:<Img src={staticFile('i/border.png')} style={{position:'absolute'}}/>}<Captions/>
  <Sequence durationInFrames={F(by.father.from)}><Audio src={staticFile(`s/${music[0]}.wav`)} volume={duck(music[2])}/></Sequence>
  <Sequence from={F(r0-1.8)} durationInFrames={F(1.8)}><Audio src={staticFile('s/riser.wav')} volume={.45}/></Sequence>
  <Sequence from={F(r0)}><Audio src={staticFile(`s/${music[1]}.wav`)} volume={(f)=>duck(music[2])(f+F(r0))*interpolate(f,[TOTAL-F(r0)-20,TOTAL-F(r0)],[1,0],cl)}/></Sequence>
  {SFX.map(([n,id,w,k,v,o=0],j)=><Sequence key={j} name={n} from={F(abs(id,w,k)+o)}><Audio src={staticFile(`s/${n}.wav`)} volume={v*.75}/></Sequence>)}
 </AbsoluteFill>;
 return {Video,TOTAL,TL}};
