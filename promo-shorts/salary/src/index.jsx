import React from 'react';
import {registerRoot,Composition,AbsoluteFill,Sequence,Html5Audio as Audio,staticFile,useCurrentFrame,useVideoConfig,interpolate} from 'remotion';
import {Grain,Border,cl} from './kit';
import * as S from './scenes';
import VO from './vo.json';
const FPS=30,GAP=.14,STING=1.9,TAIL={cta:1.3,father:.15,family:.55};
const K={hook:S.Hook,income:S.Income,where:S.Case,waste:S.Waste,home:S.Home,father:S.Father,reveal:S.Reveal,features:S.Features,family:S.Family,cta:S.Cta};
const norm=(w)=>w.replace(/[^\u0621-\u064A]/g,'');
let c=0;export const TL=[];
for(const l of VO){const d=l.dur+(TAIL[l.id]??GAP);TL.push({...l,from:c,d,at:(w,n=0)=>{const h=l.words.filter(x=>norm(x.w)===norm(w));if(!h[n])throw Error(`${l.id}: مفيش «${w}» رقم ${n}`);return h[n].s}});c+=d;if(l.id==='hook'){TL.push({id:'sting',from:c,d:STING});c+=STING}}
const F=(s)=>Math.round(s*FPS),TOTAL=F(c),by=Object.fromEntries(TL.map(x=>[x.id,x]));
const abs=(id,w,n)=>by[id].from+(typeof w==='number'?w:by[id].at(w,n));
const SFX=[['bite','hook','الشهر',0,.8],['bite','hook','الشهر',0,.8,.4],['bite','hook','خلص',0,.8],['bite','hook','خلص',0,.8,.45],['stamp','hook','مين',0,.7],
 ['paper','sting',0,0,.7],['paper','sting',.2,0,.6],['stamp','sting',.62,0,1],['chime','sting',.65,0,.55],
 ['pop','income',.25,0,.4],['whoosh','income','متوسط',0,.5],['coin','income','يعني',0,.35],['coin','income','حدعش',0,.6],['boom','income','حدعش',0,.5],
 ['paper','where','لقى',1,.6],['pop','where','قهوة',0,.6],['whoosh','where','وتوصيل',0,.6],['pop','where','واشتراك',0,.6],['pop','where','وكيس',0,.6],['stamp','where','ما',0,.6],['stamp','where','قهوة',0,.4,.6],['stamp','where','وتوصيل',0,.4,.6],['stamp','where','واشتراك',0,.4,.6],['stamp','where','اثنين',0,.8,.45],
 ['boom','waste','أربعين',0,.7],['whoosh','waste','وبيوت',0,.7],['stamp','waste','كل',0,.9],
 ['whoosh','home','وأم',0,.4],['whoosh','home','والعيال',0,.4],['whoosh','home','وكل',0,.8],['switch','father',0,0,.8],['boom','father','ما',0,.6],['boom','father','وما',0,.6],['boom','father','وما',1,.7],
 ['switch','reveal',0,0,.7],['chime','reveal','زادو',0,.9],['boom','reveal','زادو',0,.5],['shutter','features','الفاتورة',0,1,.2],['pop','features','وزادو',0,.6],['pop','features','وش',0,.6],['paper','features','واقترح',0,.6],['whoosh','features','وقبل',0,.6],['coin','features','كم',0,.5],
 ['pop','family','الأب',0,.5],['pop','family','والأم',0,.5],['pop','family','والعيال',0,.5],['pop','family','الجدة',0,.6],['shutter','family','الجدة',0,1,.55],['chime','cta','زاد',0,.8],['pop','cta','حمله',0,.5],['stamp','cta','مين',0,.6]];
const CUTS=[['sting','#dbe78b'],['income','#12633f'],['where','#f4ecd6'],['waste','#17543a'],['home','#0f3f4d'],['features','#7ae3b6'],['family','#a9d9c2'],['cta','#dcc9a3']];
const Captions=()=>{const t=useCurrentFrame()/FPS;for(const l of TL){if(!l.words||t<l.from||t>=l.from+l.d)continue;const u=t-l.from,g=l.groups.findIndex((x,n)=>u<(l.groups[n+1]?.s??1e9));if(g<0||u<l.groups[g].s-.05)return null;const G=l.groups[g];
 return <div style={{position:'absolute',left:140,right:140,top:1440,textAlign:'center',direction:'rtl',fontFamily:'Alex',fontWeight:700,fontSize:50,lineHeight:1.3}}><span style={{background:'#071c15e8',padding:'10px 26px',boxDecorationBreak:'clone',WebkitBoxDecorationBreak:'clone',color:'#fff'}}>{G.words.map((w,n)=><span key={n} style={{color:u>=w.s-.03?'#fff':'#ffffff80'}}>{w.w+(n<G.words.length-1?' ':'')}</span>)}</span></div>}return null};
const Video=()=>{const f0=by.father.from,r0=abs('reveal','زادو'),duck=(b)=>(f)=>{const t=f/FPS;const talk=TL.some(l=>l.words&&t>=l.from&&t<l.from+l.dur);return talk?b:b*1.9};
 return <AbsoluteFill style={{background:'#071c15'}}><style>{`@font-face{font-family:Alex;src:url(${staticFile('f/alex.ttf')});font-weight:100 900}@font-face{font-family:Rakkas;src:url(${staticFile('f/rakkas.ttf')})}`}</style>
 {TL.map(l=>{const X=l.id==='sting'?S.Sting:K[l.id],a=F(l.from),z=F(l.from+l.d);return <Sequence key={l.id} name={l.id} from={a} durationInFrames={z-a}><X at={l.at} d={l.d}/>{l.words?<Audio src={staticFile(`v/${l.id}.wav`)}/>:null}</Sequence>})}
 {CUTS.map(([id,col])=><Sequence key={id} name={'tear '+id} from={F(by[id].from)-6} durationInFrames={12}><S.Tear c={col}/><Audio src={staticFile('s/paper.wav')} volume={.5}/></Sequence>)}
 <Grain/><Border/><Captions/>
 <Sequence durationInFrames={F(f0)}><Audio src={staticFile('s/m_case.wav')} volume={duck(.2)}/></Sequence>
 <Sequence from={F(r0-1.8)} durationInFrames={F(1.8)}><Audio src={staticFile('s/riser.wav')} volume={.45}/></Sequence>
 <Sequence from={F(r0)}><Audio src={staticFile('s/m_warm.wav')} volume={(f)=>duck(.2)(f+F(r0))*interpolate(f,[TOTAL-F(r0)-20,TOTAL-F(r0)],[1,0],cl)}/></Sequence>
 {SFX.map(([n,id,w,k,v,o=0],j)=><Sequence key={j} name={n} from={F(abs(id,w,k)+o)}><Audio src={staticFile(`s/${n}.wav`)} volume={v*.75}/></Sequence>)}
 </AbsoluteFill>};
registerRoot(()=><Composition id="salary" component={Video} width={1080} height={1920} fps={FPS} durationInFrames={TOTAL}/>);
