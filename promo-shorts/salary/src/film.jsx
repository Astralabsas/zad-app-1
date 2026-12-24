import React from 'react';
import {AbsoluteFill,Img,OffthreadVideo,Sequence,staticFile,interpolate,Easing,useCurrentFrame} from 'remotion';
import {C,cl,useT,lerp,pop,Mark,Rosette,Strip,Stamp,Num,Cut,i} from './kit';
import EDIT from './edit.json';
// اللقطات بتتجهز برّه (tools/camera.py) وهنا بتتعرض بس
export const Shot=({id,s=0,filter,style})=>{const fps=30;return <Sequence from={Math.round(s*fps)} layout="none"><OffthreadVideo muted src={staticFile(`c/${id}.mp4`)} style={{position:'absolute',left:0,top:0,width:1080,height:1920,filter,...style}}/></Sequence>};
// لقطات المشهد من edit.json: كل لقطة في فريماتها بس، ودخلة زووم خفيفة
const F=(s)=>Math.round(s*30);
const Punch=({id})=>{const f=useCurrentFrame();return <OffthreadVideo muted src={staticFile(`c/${id}.mp4`)} style={{position:'absolute',left:0,top:0,width:1080,height:1920,scale:interpolate(f,[0,5],[1.05,1],cl)}}/>};
export const Cuts=({id})=>{const L=EDIT.cuts[id];return L.map((c,n)=>c.id?<Sequence key={c.id} from={F(c.s)} durationInFrames={n<L.length-1?F(L[n+1].s)-F(c.s):Infinity} layout="none"><Punch id={c.id}/></Sequence>:null)};
// صندوق الاقتباس الأخضر ببرواز مزدوج
export const Tag=({text,x=540,y,s=0,size=64,c='#0f5a38',bg='#d5eecb',rot=0})=>{const t=useT();if(t<s)return null;const p=lerp(t,s,s+.2,0,1);return <div style={{position:'absolute',left:x,top:y,transform:`translate(-50%,-50%) rotate(${rot}deg) scale(${lerp(t,s,s+.22,1.25,1)})`,opacity:p,background:bg,color:c,border:`4px solid ${c}`,outline:`5px solid ${bg}`,boxShadow:`0 0 0 9px ${c},0 14px 30px #0008`,fontFamily:'Alex',fontWeight:800,fontSize:size,lineHeight:1.55,padding:'0 34px 6px',whiteSpace:'nowrap',direction:'rtl'}}>{text}</div>};
export const Src2=({children})=><div style={{position:'absolute',right:90,top:1356,direction:'rtl',fontFamily:'Alex',fontWeight:500,fontSize:26,color:'#fff',background:'#0007',padding:'2px 14px 6px',borderRadius:8}}>{children}</div>;
export const Bug=()=><><div style={{position:'absolute',left:74,top:74,fontFamily:'Alex',fontWeight:600,fontSize:32,color:'#fff',textShadow:'0 2px 8px #0009'}}>حكاية بيت</div><div style={{position:'absolute',right:74,top:62,display:'flex',alignItems:'center',gap:12,direction:'rtl'}}><div style={{width:58,height:58,borderRadius:15,background:'#fcf9f0',display:'grid',placeItems:'center'}}><Img src={i('logo').replace('.png','.svg')} style={{width:48}}/></div><div style={{fontFamily:'Alex',fontWeight:900,fontSize:46,color:'#fff',textShadow:'0 2px 8px #0009'}}>زاد</div></div></>;

export const Hook2=({at,d})=>{const t=useT(),a=at('ثمنطعش'),b=at('وقبل')-.06,c=at('خلص')-.04,q=at('طيب')-.05,m=at('مين');
 return <AbsoluteFill style={{background:'#000'}}><Cuts id="hook"/>
  {t<b?<Tag text="18,000 ريال في الشهر" y={1240} s={a} size={72}/>:null}
 {t>=c&&t<q?<Tag text="الرصيد: صفر" y={1240} s={at('الراتب')} size={80} c="#a81712" bg="#ffe3d6"/>:null}
 {t>=m-.05?<div style={{position:'absolute',top:1150,width:1080,textAlign:'center',direction:'rtl',fontFamily:'Alex',fontWeight:900,fontSize:170,color:'#fff',textShadow:'0 10px 40px #000',transform:`scale(${lerp(t,m-.05,m+.1,1.6,1)})`}}>مين <span style={{color:'#ff4b3e'}}>أكله؟</span></div>:null}
 {t>=m+.3?<Mark k="line" p={[215,1372,640,1358]} s={m+.3} w={13} c="#ff4b3e"/>:null}
 {t<b?<Src2>مشهد تمثيلي</Src2>:null}</AbsoluteFill>};
export const Sting2=()=>{const t=useT();return <AbsoluteFill style={{background:'#000'}}><Shot id="h5"/> <div style={{position:'absolute',left:540-560,top:900-560,opacity:lerp(t,.1,.5,0,1),rotate:`${t*22}deg`}}><Rosette r={560} n={16} c="#cfe8c455" turn={t}/></div>
 <div style={{position:'absolute',left:540,top:900,transform:`translate(-50%,-50%) rotate(-3deg) scale(${lerp(t,.12,.27,2.8,1,Easing.in(Easing.quad))})`,opacity:lerp(t,.12,.2,0,1),background:'#cfe8c4',padding:'26px 74px 58px',border:'9px double #0f5a38',outline:'16px solid #cfe8c4',boxShadow:'0 0 0 24px #0f5a38,0 40px 90px #000c',textAlign:'center'}}><div style={{fontFamily:'Rakkas',fontSize:230,lineHeight:1.05,color:'#0f5a38',whiteSpace:'nowrap',direction:'rtl'}}>حكاية بيت</div></div>
 <div style={{position:'absolute',top:1200,width:1080,textAlign:'center',direction:'rtl',fontFamily:'Alex',fontWeight:700,fontSize:50,color:'#fff',opacity:lerp(t,.6,.8,0,1),textShadow:'0 4px 14px #000'}}>مين ياكل الراتب؟</div></AbsoluteFill>};

const txt=(size,w=800,c=C.ink)=>({fontFamily:'Alex',fontWeight:w,fontSize:size,color:c,direction:'rtl',textAlign:'center',lineHeight:1.25});
// عنوان أبيض كبير زي «مين أكله؟»
const Big=({s,y,size=170,children})=>{const t=useT();if(t<s)return null;return <div style={{position:'absolute',top:y,width:1080,...txt(size,900,'#fff'),textShadow:'0 10px 40px #000,0 0 30px #000a',transform:`scale(${lerp(t,s,s+.15,1.6,1)})`}}>{children}</div>};
const Flash=({s,d=.35})=>{const t=useT();return t<s||t>s+d?null:<AbsoluteFill style={{background:'#fff',opacity:lerp(t,s,s+d,1,0)}}/>};
const cutOf=(sc,id)=>EDIT.cuts[sc].find(c=>c.id===id);
// الوقت جوه لقطة معينة
const useIn=(sc)=>{const t=useT();return (id)=>{const c=cutOf(sc,id);return t>=F(c.s)/30&&t<F(c.s+c.d)/30}};

// Strip بتلزّق السطور فوق بعض وبتغطّي النقط اللي تحت، فكل سطر هنا لوحده
const Lines=({lines,y,s,size})=>lines.map((l,n)=><Strip key={n} y={y+n*(size*1.38+8)} s={s+n*.16} size={size} lines={[l]}/>);

// ملف الإحصاء: ورقة بتطلع من فولدر أخضر
const Census=({at,s})=>{const t=useT(),v=at('وتصرف'),a=at('متوسط')+.3;
 const up=lerp(t,s,s+.35,900,0),sh=lerp(t,s+.1,s+.55,880,0);
 const row=(y,from,label,val,col)=>{const w=700*val/18056;return <div style={{opacity:t<from?0:1}}><div style={{position:'absolute',right:50,top:y,...txt(52,700)}}>{label}</div><div style={{position:'absolute',right:50,top:y+76,height:140,width:lerp(t,from,from+.7,0,w),background:col,overflow:'hidden',display:'flex',alignItems:'center',justifyContent:'center'}}><span style={{...txt(92,900,'#fff'),direction:'ltr',whiteSpace:'nowrap'}}>{Math.round(lerp(t,from,from+.8,0,val)).toLocaleString('en')}</span></div></div>};
 return <AbsoluteFill style={{background:'#d4c5a0'}}><AbsoluteFill style={{backgroundImage:`url(${i('paper')})`,mixBlendMode:'multiply',opacity:.45}}/>
  <div style={{position:'absolute',left:90,top:930,width:900,height:1100,background:'#0b4a30',borderRadius:30,translate:`0 ${up}px`}}/>
  <div style={{position:'absolute',left:140,top:210,width:800,height:1100,background:'#fbf5e3',boxShadow:'0 14px 34px #0005',translate:`0 ${sh}px`}}>
   <div style={{position:'absolute',top:36,width:'100%',...txt(58,900)}}>متوسط الأسرة السعودية<br/>في الشهر</div>
   {row(220,a,'الدخل',18056,C.em)}{row(480,v,'المصروف',16028,C.red)}
   <div style={{position:'absolute',top:780,width:'100%',...txt(30,600,'#3d3a2c')}}>المصدر: الهيئة العامة للإحصاء، مسح 2023</div></div>
  <div style={{position:'absolute',inset:0,translate:`0 ${up}px`}}><div style={{position:'absolute',right:130,top:1070,width:260,height:110,background:'#12633f',borderRadius:'26px 26px 0 0',...txt(58,900,'#fbf5e3'),lineHeight:'86px'}}>2023</div>
   <div style={{position:'absolute',left:70,top:1150,width:940,height:900,background:'#12633f',borderRadius:30,boxShadow:'0 -10px 24px #0004'}}/></div>
  <Mark p={[890-700*16028/18056/2,836,400,200]} s={v+.75} w={11}/></AbsoluteFill>};

export const Income2=({at,d})=>{const t=useT(),m=at('مو'),ins=EDIT.cuts.income.find(c=>!c.id),a=F(ins.s)/30,c=F(ins.s+ins.d)/30,k=at('حدعش');
 return <AbsoluteFill style={{background:'#000'}}><Cuts id="income"/>
 {t<a?<Tag text="أبو فهد مو لحاله" y={1240} s={m} size={72}/>:null}
 {t>=a&&t<c?<Census at={at} s={a}/>:null}
 {t>=c?<><Strip y={150} s={c} size={92} lines={[['من كل ',{t:'100',c:C.em},' ريال']]}/>
  <Num x={760} y={520} size={380} c={C.red} s={k} style={{textShadow:'8px 8px 0 #fff,-8px 8px 0 #fff,8px -8px 0 #fff,-8px -8px 0 #fff,0 20px 50px #000a',direction:'ltr'}}>11</Num>
  <Tag text="ريال بس" y={1240} s={k} size={90} c="#a81712" bg="#ffe3d6"/></>:null}</AbsoluteFill>};

// صور الأدلة اللي بتتجمع فوق، من اليمين للشمال
const Proof=({src,x,s,rot})=>{const t=useT();if(t<s)return null;const p=lerp(t,s,s+.3,0,1);
 return <div style={{position:'absolute',left:lerp(t,s,s+.3,540,x),top:lerp(t,s,s+.3,800,250),width:196,height:232,background:'#fffdf6',boxShadow:'0 14px 24px #0008',transform:`translate(-50%,-50%) rotate(${rot}deg) scale(${2.4-1.66*p})`}}>
  <Img src={staticFile(`ph/${src}.jpg`)} style={{position:'absolute',left:12,top:12,width:172,height:172,objectFit:'cover'}}/>
  <div style={{position:'absolute',left:81,top:-14,width:34,height:34,borderRadius:99,background:`radial-gradient(circle at 35% 30%,#ff8a80,${C.red} 60%)`,boxShadow:'0 8px 7px #0006'}}/></div>};
export const Case2=({at,d})=>{const t=useT(),on=useIn('where'),q=[at('قهوة'),at('وتوصيل'),at('واشتراك'),at('وكيس')],z=at('اثنين'),s=(id)=>cutOf('where',id).s;
 const W=[['w3','قهوة كل يوم',q[0],'coffee'],['w4','توصيل',q[1],'delivery'],['w5','اشتراك منسي من رمضان',q[2],'tv_sub'],['w6','كيس رز',q[3],'rice_home']];
 return <AbsoluteFill style={{background:'#000'}}><Cuts id="where"/>
 {t<s('w3')?<>{t<at('ما')?<Lines y={1000} s={0} size={90} lines={[['أبو فهد'],['فتح ',{t:'تحقيق',c:C.red}]]}/>:<Stamp text="مصروف كبير؟ ما لقى" x={540} y={1220} s={at('ما')} size={76} rot={-5}/>}</>:null}
 {W.map(([id,text,w,src],n)=>on(id)?<Tag key={id} text={text} y={1240} s={w-.05} size={68}/>:null)}
 {W.map(([id,text,w,src],n)=><Proof key={src} src={src} x={840-n*200} s={w+.45} rot={[-5,4,-3,5][n]}/>)}
 {t>=z?<Stamp text="وعنده منه اثنين!" x={540} y={1240} s={z} size={84} rot={-6}/>:null}</AbsoluteFill>};

export const Waste2=({at,d})=>{const t=useT(),on=useIn('waste'),n4=at('أربعين'),day=at('كل');
 return <AbsoluteFill style={{background:'#000'}}><Cuts id="waste"/>
 {on('earthout')?<Lines y={170} s={0} size={98} lines={[['السالفة ',{t:'أكبر',c:C.red}],['من بيت أبو فهد']]}/>:null}
 {on('x2')?<Tag text="هدر الغذاء" y={1240} s={at('هدر')} size={80}/>:null}
 {on('x3')&&t>=n4?<><Num x={540} y={420} size={300} c={C.red} s={n4} style={{textShadow:'0 10px 0 #fff,0 0 40px #000a',direction:'ltr'}}>40</Num><Mark p={[540,422,560,350]} s={n4+.1} w={13} seed={9}/><Lines y={1030} s={n4+.18} size={96} lines={[['مليار ريال'],['هدر كل سنة']]}/><Src2>المصدر: وزارة البيئة والمياه والزراعة، 2021</Src2></>:null}
 {on('x4')?<><Tag text="القاهرة" y={1240} s={-1}/><Src2>تصوير: Francisco Anzola، CC BY 2.0</Src2></>:null}
 {on('x5')?<Src2>مشهد تمثيلي</Src2>:null}
 {on('x6')?<><Tag text="ألمانيا 1958" y={1240} s={-1}/><Src2>أرشيف بريلنجر</Src2></>:null}
 {on('x7')?<><Tag text="أمريكا 1950" y={1240} s={-1}/><Src2>أرشيف بريلنجر</Src2></>:null}
 {on('earthspin')?<><Strip y={170} s={cutOf('waste','earthspin').s} size={108} lines={[['+',{t:'مليار',c:C.red},' وجبة']]}/><Stamp text="كل يوم!" x={540} y={1240} s={day} size={110} rot={-6}/><Src2>المصدر: برنامج الأمم المتحدة للبيئة 2024</Src2></>:null}</AbsoluteFill>};

export const Home2=({at,d})=>{const on=useIn('home'),j=at('وكل');
 return <AbsoluteFill style={{background:'#000'}}><Cuts id="home"/>
 {on('y2')?<Tag text="يحسب لحاله" y={1240} s={at('يحسب')} size={72}/>:null}
 {on('y3')?<Tag text="شايلة البيت في راسها" y={1240} s={at('شايلة')} size={68}/>:null}
 {on('y4')?<Tag text="ما يدرون عن شي" y={1240} s={at('ما')} size={72}/>:null}
 <Big s={j} y={990} size={160}>كل واحد<br/>في {<span style={{color:'#ff4b3e'}}>جزيرة</span>}</Big></AbsoluteFill>};

export const Father2=({at,d})=>{const t=useT(),f2=cutOf('father','f2').s,a=at('الأب'),q=[at('ما'),at('وما'),at('وما',1)],W=['ما ينام','ما يصارخ','ما ينسى شي'];
 return <AbsoluteFill style={{background:'#000'}}><Cuts id="father"/>
 {t<f2?<Tag text="مين يشوف الصورة كاملة؟" y={1240} s={.3}/>:null}
 {t<q[0]?<Big s={a} y={1110}>زي الأب</Big>:null}
 {W.map((w,n)=>t>=q[n]&&t<(q[n+1]??99)?<Tag key={w} text={w} y={1240} s={q[n]} size={110} rot={[-3,2,-2][n]}/>:null)}</AbsoluteFill>};

export const Reveal2=({at,d})=>{const z=at('زادو');
 return <AbsoluteFill style={{background:'#000'}}><Cuts id="reveal"/><Flash s={z}/><Strip y={230} s={z+.12} size={190} rot={-4} lines={[['زادو']]}/></AbsoluteFill>};

const Pantry=({s})=>{const t=useT(),L=['رز','بيض','طماطم','خبز'];
 return <><div style={{position:'absolute',left:560,top:230,width:400,height:520,background:'#fffdf6',boxShadow:'0 18px 30px #0008',rotate:'2deg',scale:pop(t,s)}}>{L.map((x,n)=><div key={x} style={{position:'absolute',right:40,top:36+n*116,...txt(68,800)}}>{x}</div>)}</div>
  {L.map((x,n)=>{const X=605,y=316+n*116;return <Mark key={x} k="linearPath" p={[[[X-26,y],[X-6,y+22],[X+34,y-34]]]} s={s+.3+n*.2} c={C.em} w={12} d={.16} seed={n+1} o={{roughness:1}}/>})}</>};
export const Features2=({at,d})=>{const t=useT(),on=useIn('features'),f=at('الفاتورة'),q=at('وش'),k=at('باقي'),g2=cutOf('features','g2').s;
 return <AbsoluteFill style={{background:'#000'}}><Cuts id="features"/>
 {on('g1')?<svg width="1080" height="1920" style={{position:'absolute',scale:lerp(t,f-.3,f+.1,1.2,1)}}>{[[150,380,1,1],[930,380,-1,1],[150,1300,1,-1],[930,1300,-1,-1]].map(([x,y,a,b],n)=><path key={n} d={`M${x} ${y+b*110}V${y}H${x+a*110}`} fill="none" stroke={C.red} strokeWidth="14"/>)}</svg>:null}
 {on('g2')?<><Pantry s={g2+.15}/><Tag text="المخزن مترتّب" y={850} s={at('رتب')} size={72}/></>:null}
 {on('g3')&&t>=q?<div style={{position:'absolute',left:540,top:330,transform:`translate(-50%,-50%) scale(${pop(t,q)})`}}><div style={{position:'relative',background:'#fffdf6',borderRadius:70,padding:'14px 70px 30px',boxShadow:'0 20px 36px #0008',whiteSpace:'nowrap',...txt(100,900)}}>وش نطبخ؟<div style={{position:'absolute',left:110,bottom:-46,width:0,height:0,borderTop:'52px solid #fffdf6',borderRight:'60px solid transparent'}}/></div></div>:null}
 {on('g4')?<Tag text="شكشوكة... من اللي عندهم" y={1240} s={cutOf('features','g4').s+.1}/>:null}
 {on('g5')?<><Tag text="باقي لكم اليوم: 200 ريال" y={1240} s={k} size={60}/><Src2>أرقام للتوضيح</Src2></>:null}
 <Flash s={f+.25} d={.2}/></AbsoluteFill>};

export const Family2=({at,d})=>{const t=useT(),a=[at('الأب'),at('والأم'),at('والعيال')],g=at('الجدة'),fl=g+.15,p=t<fl?0:lerp(t,fl,fl+.2,0,1),L=(x,y)=>x+(y-x)*p;
 return <AbsoluteFill style={{background:'#d4c5a0'}}>
  <div style={{position:'absolute',left:L(0,100),top:L(0,230),width:L(1080,880),height:L(1920,1290),background:'#fffdf6',boxShadow:p?'0 26px 44px #0006':'none',rotate:`${-3*p}deg`}}>
   <div style={{position:'absolute',left:L(0,30),top:L(0,30),width:L(1080,820),height:L(1920,1080),overflow:'hidden'}}><div style={{position:'absolute',left:0,top:0,width:1080,height:1920,transformOrigin:'0 0',transform:`translate(0px,${L(0,-250)}px) scale(${L(1,820/1080)})`}}>{p>0?<Img src={staticFile('ph/family_z.jpg')} style={{width:1080,height:1920}}/>:<Cuts id="family"/>}</div></div>
   {p>0?<div style={{position:'absolute',bottom:40,width:'100%',opacity:p,...txt(80,900)}}>على نفس الصفحة</div>:null}</div>
  {t<cutOf('family','m2').s?<Links s={at('البيت')} a={a}/>:null}
  <Flash s={fl} d={.25}/></AbsoluteFill>};
// نقطة في الصورة ← مكانها على الشاشة مع حركة كاميرا m1
const M1=cutOf('family','m1').d+.07,onM1=(t,x,y)=>{const q0=Math.min(1,Math.max(0,t/M1)),q=q0*q0*(3-2*q0),z=1.2-.18*q,b=.5/z,cy=Math.min(.56-.06*q,1-b);return [(x-.5)*z*1080+540,((y-cy)*z+.5)*1920]};
const Links=({s,a})=>{const t=useT(),[zx,zy]=onM1(t,.64,.72),N=[[.39,.42,a[0]],[.60,.44,a[1]],[.27,.30,a[1]+.2],[.23,.66,a[1]+.3],[.85,.44,a[1]+.4]],H=[[.07,.93],[.07,.20],[.5,.075],[.93,.20],[.93,.93]].map(([x,y])=>onM1(t,x,y).join(' ')).join('L'),g={fill:'none',strokeLinecap:'round',strokeLinejoin:'round'},q=lerp(t,s,s+.9,0,1);
 return <svg width="1080" height="1920" style={{position:'absolute'}}>{[[26,'#7ae3b633'],[12,'#7ae3b688'],[4,'#eafff5']].map(([w,c])=><g key={w} stroke={c} strokeWidth={w} {...g}>{t>=s?<path d={'M'+H} pathLength="1" strokeDasharray="1 1" strokeDashoffset={1-q}/>:null}
  {N.map(([x,y,b],n)=>{if(t<b)return null;const [px,py]=onM1(t,x,y),p=lerp(t,b,b+.3,0,1);return <g key={n}><path d={`M${zx} ${zy}Q${(zx+px)/2+(n%2?40:-40)} ${Math.min(zy,py)+Math.abs(zy-py)*.35} ${px} ${py}`} pathLength="1" strokeDasharray="1 1" strokeDashoffset={1-p}/>{p>=1?<circle cx={px} cy={py} r={20+4*Math.sin(t*9+n)}/>:null}</g>})}</g>)}</svg>};

export const Cta2=({at,d})=>{const t=useT(),e=F(EDIT.cuts.cta.find(c=>!c.id).s)/30,z=at('زاد'),h=at('حمله'),q=at('مين');
 if(t<e)return <AbsoluteFill style={{background:'#000'}}><Cuts id="cta"/><Tag text="عرفوا وين يروح" y={1240} s={at('عرفوا')} size={72}/></AbsoluteFill>;
 return <AbsoluteFill style={{background:C.em,overflow:'hidden'}}><div style={{position:'absolute',left:-80,top:140,rotate:`${t*10}deg`}}><Rosette r={620} n={16} c="#dbe78b44" turn={t*.5}/></div>
  <div style={{position:'absolute',left:540,top:400,transform:`translate(-50%,-50%) scale(${pop(t,e)})`,display:'flex',alignItems:'center',gap:24,direction:'rtl'}}><div style={{width:240,height:240,borderRadius:60,background:'#fcf9f0',display:'grid',placeItems:'center'}}><Img src={i('logo').replace('.png','.svg')} style={{width:210}}/></div><div style={txt(260,900,'#fcf9f0')}>زاد</div></div>
  <div style={{position:'absolute',top:580,width:1080,opacity:lerp(t,z+.3,z+.65,0,1),...txt(58,700,C.lime)}}>تدبير ذكي لبيت هادئ</div>
  <Cut raw src="z_hero" x={540} y={945} w={520} s={z+.2} seed={2}/>{t<q?<Strip y={1250} s={h} size={74} lines={[['حمّله من Google Play']]}/>:null}
  <Lines y={1180} s={q} size={78} lines={[['مين ياكل ',{t:'راتبكم؟',c:C.red}],['اكتبوها في التعليقات']]}/></AbsoluteFill>};

// ختام ثابت في كل حلقة: السلوجن وبعده تشويقة الجاية
export const Outro2=({at,d})=>{const t=useT(),e=F(cutOf('outro','n1').s)/30,b=at('بيت'),q=at('على'),n=at('والحلقة'),k=at('كيسين'),r=at('بالثالث');
 return <AbsoluteFill style={{background:'#000'}}><Cuts id="outro"/>
 {t<e?<><Big s={b} y={300} size={150}>بيت واحد</Big><div style={{position:'absolute',top:510,width:1080}}><Strip y={0} s={q} size={92} lines={[['على نفس الصفحة']]}/></div></>:null}
 {t>=e?<><Strip y={170} s={n} size={84} lines={[['الحلقة الجاية']]}/>{t<r?<Tag text="كيسين رز في البيت" y={1240} s={k} size={72}/>:<Stamp text="وراجعة بالثالث!" x={540} y={1240} s={r} size={92} rot={-6}/>}</>:null}</AbsoluteFill>};
