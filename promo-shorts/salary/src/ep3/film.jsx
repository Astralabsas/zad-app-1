import React from 'react';
import {AbsoluteFill,Img,staticFile,Easing} from 'remotion';
import {useT,lerp,pop} from '../kit';
import {Shot,Flash,txt} from '../film';
import {cuts} from '../episode';
import {K,GOLD,Au,Rule,Plate,Place,Note,Act,Clear,Notif,Logo,Night,Dust} from './kit3';
import EDIT from './edit.json';
const {Cuts,cutOf,useIn}=cuts(EDIT),st=(sc,id)=>Math.round(cutOf(sc,id).s*30)/30,gap=(sc)=>{const c=EDIT.cuts[sc].find(x=>!x.id);return [Math.round(c.s*30)/30,Math.round((c.s+c.d)*30)/30]};
const Black=({children})=><AbsoluteFill style={{background:'#000'}}>{children}</AbsoluteFill>,Dim=({o=.5})=><AbsoluteFill style={{background:`linear-gradient(#070c1c${Math.round(o*255).toString(16).padStart(2,'0')},#070c1c55 60%,#070c1cee)`}}/>;

export const Hook=({at})=>{const t=useT(),on=useIn('hook'),m=at('مين');
 return <Black><Cuts id="hook"/>
 {on('3a1')?<><Notif y={250} s={.35} app="البنك" title="خصم 29 ريال" body="نفس الليلة، كل شهر"/><Act/></>:null}
 {on('3a2')?<><Au y={230} s={at('تسعة')} size={300}><bdi dir="ltr">−29</bdi></Au><Au y={590} s={at('ريال')} size={92} plain="#fff">ريال... تختفي</Au></>:null}
 {on('3a3')?<><Place city="الرياض" spot="حي كافد" s={st('hook','3a3')}/></>:null}
 {on('3a4')?<><Au y={1130} s={m-.04} size={122}>مين الحرامي؟</Au><Rule y={1345} s={m+.4} w={640}/></>:null}</Black>};

export const Sting=()=>{const t=useT(),p=lerp(t,.1,.7,0,1);
 return <Black><Shot id="3st"/><Dim o={.6}/><Dust seed={2}/>
 <Rule y={745} s={.1} w={780}/><Rule y={1105} s={.1} w={780}/>
 <div style={{position:'absolute',top:760,width:1080,textAlign:'center',direction:'rtl',fontFamily:'Rakkas',fontSize:270,lineHeight:1.2,letterSpacing:0,background:GOLD,WebkitBackgroundClip:'text',color:'transparent',filter:`drop-shadow(0 10px 30px #000) blur(${(1-p)*14}px)`,opacity:p,transform:`scale(${1.12-.12*p})`}}>حكاية بيت</div>
 <Au y={1130} s={.7} size={66} w={700} plain="#fff">الحلقة 3: الاشتراك الشبح</Au></Black>};

const Suspect=({n,text,s,out})=><Plate y={1130} s={s} out={out} size={64}><span style={{color:K.gold,fontSize:40,fontWeight:700,marginLeft:22}}>المشتبه {n}</span>{text}</Plate>;
export const Who=({at})=>{const t=useT(),on=useIn('who'),y1=at('يمكن'),n1=at('لا'),y2=at('يمكن',1),n2=at('برضو'),f=at('وفهد'),mo=at('مو');
 return <Black><Cuts id="who"/>
 {on('3b1')?<><Au y={1090} s={at('فتح')} size={150}>فتح الملف</Au><Rule y={1300} s={at('الملف')} w={560}/></>:null}
 {on('3b2')?<><Place city="الرياض" spot="محطة مترو كافد" s={y1}/><Suspect n={1} text="مواقف المترو" s={at('مواقف')}/><Clear s={n1} y={800}/></>:null}
 {on('3b4')?<><Place city="جدة" spot="نافورة الملك فهد من بعيد" s={y2}/><Suspect n={2} text="قهوة الكورنيش" s={at('قهوة')}/></>:null}
 {on('3b5')?<><Place city="جدة" spot="ليل المدينة" s={at('يوم')}/><Suspect n={2} text="قهوة الكورنيش" s={at('يوم')-.4}/><Clear s={n2} y={800}/></>:null}
 {on('3b6')?<><Suspect n={3} text="لعبة فهد" s={f}/><Clear s={mo} y={330} text="مو أنا!"/></>:null}
 {on('3b4')?<Note>Khalid Youssef A · CC BY 3.0</Note>:on('3b3')||on('3b6')||on('3b1')?<Act/>:null}</Black>};

export const Twist=({at})=><Black><Cuts id="twist"/><Au y={960} s={at('ارجعوا')} size={120} plain="#fff">ارجعوا</Au><Au y={1110} s={at('لأول')} size={165}>لأول مرة</Au><Act/></Black>;

// رجوع في الزمن: الشهور بتلف لورا
const MON=['ديسمبر','نوفمبر','أكتوبر','سبتمبر','أغسطس','يوليو','يونيو','مايو','أبريل','مارس','فبراير','يناير'];
const Rewind=({a,b})=>{const t=useT(),n=lerp(t,a,b,0,24,Easing.bezier(.5,0,.35,1)),k=Math.min(24,Math.floor(n)),f=n-k;
 return <><div style={{position:'absolute',left:540-330,top:560,width:660,height:560,background:'linear-gradient(#111c3aee,#070c1cf5)',border:`2px solid ${K.gold}`,borderRadius:30,boxShadow:'0 40px 90px #000c',overflow:'hidden'}}><div style={{height:96,background:GOLD,...txt(58,900,'#1a1305'),lineHeight:'88px'}}>{2026-Math.floor(k/12)}</div>
  <div style={{transform:`translateY(${f*90}px)`,opacity:1-f*.8,filter:`blur(${k<24?f*7:0}px)`}}><div style={{...txt(150,900,'#fff'),marginTop:46}}>{MON[k%12]}</div><div style={txt(56,700,K.gold)}><bdi dir="ltr">−29</bdi> ريال</div></div></div>
  <div style={{position:'absolute',top:1150,width:1080,...txt(66,800,'#fff'),textShadow:'0 4px 16px #000'}}>{k<=2?['هذا الشهر','قبل شهر','قبل شهرين'][k]:k<=10?`قبل ${k} شهور`:`قبل ${k} شهر`}</div></>};
const Trial=({at})=>{const t=useT(),s=at('جرّب'),m=at('مجانًا'),c=t>=m+.35?lerp(t,m+.35,m+.55,0,1):0,z=lerp(t,s+.6,m+.5,1,1.16,Easing.inOut(Easing.quad)),press=t>m&&t<m+.16?.95:1;
 return <Night><Dust seed={3}/><div style={{position:'absolute',inset:0,transform:`scale(${z})`,transformOrigin:'540px 1000px'}}>
  <div style={{position:'absolute',left:130,top:430,width:820,background:'#f7f4ee',borderRadius:54,boxShadow:'0 50px 120px #000c',padding:'60px 50px 54px',direction:'rtl',textAlign:'center'}}>
   <svg width="190" height="190" viewBox="0 0 24 24" style={{display:'block',margin:'0 auto'}}><circle cx="12" cy="12" r="11.2" fill="#0e1833"/><path d="M9.4 7.4v9.2l7.4-4.6z" fill="#e9c37c"/></svg>
   <div style={{...txt(82,900,'#12182b'),marginTop:20}}>شاهد المباراة الآن</div>
   <div style={{margin:'44px auto 0',background:GOLD,borderRadius:36,padding:'20px 0 34px',...txt(74,900,'#1a1305'),transform:`scale(${press})`,boxShadow:'0 14px 30px #b7852f66'}}>جرّب 7 أيام مجانًا</div>
   <div style={{...txt(30,600,'#8a8576'),marginTop:26,position:'relative'}}>بعدها 29 ريال كل شهر، والتجديد تلقائي</div></div>
  {t>=m?<div style={{position:'absolute',left:540-130*lerp(t,m,m+.4,.2,1.5),top:985-130*lerp(t,m,m+.4,.2,1.5),width:260*lerp(t,m,m+.4,.2,1.5),height:260*lerp(t,m,m+.4,.2,1.5),borderRadius:999,border:'8px solid #fff',opacity:lerp(t,m,m+.45,.9,0)}}/>:null}
  {c?<div style={{position:'absolute',left:200,top:1098,width:680*c,height:7,background:K.red,borderRadius:9}}/>:null}</div>
  <Note>شاشة للتوضيح</Note></Night>};
export const More=({at})=>{const t=useT(),on=useIn('more'),[a,b]=gap('more'),l=st('more','3d3');
 return <Black><Cuts id="more"/>
 {t<l?<><Dim o={.35}/><Rewind a={at('شهر')-.15} b={at('ورا',1)+.1}/>{on('3d1')?<Note>طريق الملك فهد، الرياض · Francisco Anzola · CC BY 2.0</Note>:<Note>كافد، الرياض · تصوير حقيقي</Note>}</>:null}
 {on('3d3')?<><Au y={1120} s={at('ليلة')} size={140}>ليلة مباراة</Au><Act/></>:null}
 {on('3d4')?<><Place city="جدة" spot="قبل سنتين" s={at('في')}/><Note>Khalid Youssef A · CC BY 3.0</Note></>:null}
 {on('3d5')?<Act/>:null}
 {t>=a&&t<b?<Trial at={at}/>:null}
 {on('3d7')?<><Au y={250} s={at('ونسى')} size={150}>ونسى يلغي!</Au><Act/></>:null}</Black>};

export const Father=({at})=><Black><Cuts id="father"/><Au y={930} s={at('أبو')} size={140} plain="#fff">أبو فهد...</Au><Au y={1080} s={at('نفسه')} size={200}>نفسه!</Au><Act/></Black>;

const Dots=({at})=>{const t=useT(),s=at('في'),g=at('اثنين');return <Night><Dust seed={4}/>
 <Au y={205} s={s+.1} size={64} w={700} plain="#fff">من كل 100 شخص في الدراسة</Au>
 <svg width="1080" height="1920" style={{position:'absolute'}}>{Array.from({length:100},(_,n)=>{const c=9-n%10,r=Math.floor(n/10),x=540+(c-4.5)*84,y=620+r*66-0,o=lerp(t,s+.1+n*.007,s+.35+n*.007,0,1),h=n<42?lerp(t,g+n*.028,g+.16+n*.028,0,1):0;return <g key={n} transform={`translate(${x} ${y}) scale(${o*(1+.28*Math.sin(Math.PI*h))})`} fill={h>.5?K.gold:'#5a6a96'} style={{filter:h>.5?'drop-shadow(0 0 9px #e9a940)':'none'}}><circle cy="-13" r="10.5"/><path d="M-17 20a17 19 0 0 1 34 0z"/></g>})}</svg>
 <div style={{position:'absolute',top:300,width:1080,textAlign:'center',fontFamily:'Alex',fontWeight:900,fontSize:250,lineHeight:1.05,background:GOLD,WebkitBackgroundClip:'text',color:'transparent',opacity:t<g?0:1}}>{Math.round(lerp(t,g,g+1.3,0,42))}</div>
 {t>=at('نسوا')?<Plate y={1246} s={at('نسوا')} size={46} pad="4px 36px 12px">نسوا اشتراك... ولسه يدفعونه</Plate>:null}<Note>المصدر: C+R Research، ألف مستهلك في أمريكا، 2022</Note></Night>};
export const Waste=({at})=>{const t=useT(),[a]=gap('waste'),n=at('ستمية'),m=st('waste','3f2'),f=at('أربعة');
 return <Black><Cuts id="waste"/>
 {t<m?<><Dim o={.3}/><Dust/>{t<n?<><Au y={420} s={at('تسعة')} size={190}>29 ريال</Au><Au y={680} s={f} size={120} plain="#fff">× 24 شهر</Au></>:<><Au y={400} s={n} size={400}>{Math.round(lerp(t,n,n+1.3,29,696))}</Au><Au y={860} s={at('ريال',1)} size={110} plain="#fff">ريال</Au><Plate y={1150} s={at('على')} size={74}>على مباراة وحدة!</Plate></>}</>:null}
 {t>=m&&t<a?<><Au y={1130} s={at('ومو')} size={150}>ومو لحاله</Au><Note>مترو كافد، الرياض · تصوير حقيقي</Note></>:null}
 {t>=a?<Dots at={at}/>:null}</Black>};

export const Reveal=({at})=>{const z=at('زادو');return <Black><Cuts id="reveal"/><Flash s={z} d={.3}/><Au y={215} s={z+.1} size={270} sh="#3a2408">زادو</Au></Black>};

// موبايل بشاشة حقيقية من التطبيق، طاير بميل ثلاثي الأبعاد. الخانات بإحداثيات الصورة 1080×2400
const PW=640,PK=PW/1080,PH=2400*PK;
const Phone=({img,img2,x2=99,s=0,ry=[-16,8],rx=6,k=[1,1],fy=[0,0],a=0,b=1,children,top=250})=>{const t=useT(),p=lerp(t,s,s+.7,0,1,Easing.out(Easing.cubic)),q=lerp(t,a,b,0,1,Easing.bezier(.5,0,.15,1)),z=k[0]+(k[1]-k[0])*q,Y=fy[0]+(fy[1]-fy[0])*q;
 return <AbsoluteFill style={{perspective:2200}}><div style={{position:'absolute',left:540-PW/2,top:top+(1-p)*500,width:PW,height:PH,opacity:p,transformStyle:'preserve-3d',transform:`translateY(${Y}px) scale(${z}) rotateY(${ry[0]+(ry[1]-ry[0])*lerp(t,s,s+7,0,1,Easing.out(Easing.quad))}deg) rotateX(${rx}deg)`}}>
  <div style={{position:'absolute',inset:-15,borderRadius:84,background:'linear-gradient(120deg,#f3d79b,#8a6426 30%,#f0cf8b 55%,#6f4f1c)',boxShadow:'0 70px 140px #000d,0 0 90px #e9a94033'}}/><div style={{position:'absolute',inset:-7,borderRadius:77,background:'#0b0d14'}}/>
  <div style={{position:'absolute',inset:0,borderRadius:70,overflow:'hidden'}}><Img src={staticFile(`app/${img}.png`)} style={{width:PW,height:PH}}/>{img2?<Img src={staticFile(`app/${img2}.png`)} style={{position:'absolute',left:0,top:0,width:PW,height:PH,opacity:lerp(t,x2,x2+.3,0,1)}}/>:null}{children}</div></div></AbsoluteFill>};
const Base=()=><AbsoluteFill style={{background:'linear-gradient(#0000 60%,#070c1ce0 70%,#070c1c 76%)'}}/>;
const Ring=({box,s,out=99,c='#e0861a'})=>{const t=useT();if(t<s||t>=out)return null;const [a,b,d,e]=box.map(v=>v*PK),p=lerp(t,s,s+.3,0,1);return <div style={{position:'absolute',left:a-10,top:b-8,width:d-a+20,height:e-b+16,borderRadius:18,border:`5px solid ${c}`,opacity:p,transform:`scale(${1.35-.35*p})`,boxShadow:`0 0 0 5px ${c}33,0 0 34px ${c}88`}}/>};
export const Features=({at})=>{const t=useT(),[a,b]=gap('features'),c=at('كم'),w=at('ومين'),q=at('وقبل'),z=at('زادو');
 return <Black>{t<b?<Night><Dust seed={5}/><Phone img="subs_list" s={0} top={330} a={c-.1} b={c+.7} k={[.86,1.3]} fy={[-110,200]}><Ring box={[588,392,1000,566]} s={at('الشهر')} out={w}/><Ring box={[575,856,1000,994]} s={at('أول')} out={q}/></Phone><Base/>
  {t<c-.05?<Plate y={1205} s={at('في')} size={70}>في صفحة وحدة</Plate>:null}
  {t>=c&&t<w-.05?<Plate y={1205} s={at('قدامك')} size={74}>211 ريال في الشهر</Plate>:null}
  {t>=w&&t<q-.05?<Plate y={1205} s={at('وباقي')} size={74}>باقي يومين</Plate>:null}
  {t>=q?<AbsoluteFill style={{background:'#070c1c99',opacity:lerp(t,q,q+.3,0,1)}}/>:null}
  <Notif y={620} s={q+.12} icon={<Logo/>} app="زاد" title="تجديد بث المباريات قريب!" body="بمبلغ 29 ر.س خلال يومين."/>
  <Note>شاشة حقيقية من التطبيق، والأرقام للتوضيح</Note></Night>:null}
 <Cuts id="features"/>{t>=b?<Au y={215} s={z} size={128} sh="#3a2408">يذكّرك قبلها</Au>:null}</Black>};

export const Family=({at})=><Black><Cuts id="family"/><Dim o={.25}/><Au y={960} s={at('الريال')} size={96} plain="#fff">اللي ما تشوفه</Au><Au y={1110} s={at('ما',1)} size={130}>ما تقدر توقفه</Au><Note>برج المملكة، الرياض · Sammy Six · CC BY 2.0</Note></Black>;

export const Cta=({at})=>{const t=useT(),[,b]=gap('cta'),e=st('cta','3j2'),z=at('زاد'),h=at('حمّله'),q=at('واكتب'),g=at('لغى');
 return <Black>{t<b?<Night><Dust seed={6}/><Phone img="subs_list" img2="subs_after" x2={g+.1} s={-.6} top={330} k={[1.2,1.26]} fy={[170,195]} ry={[8,-6]}><Ring box={[588,392,1000,566]} s={g+.35} c="#12633f"/></Phone><Base/><Plate y={1205} s={g+.2} size={70}>وفّر 29 ريال كل شهر</Plate></Night>:null}
 <Cuts id="cta"/>
 {t>=b&&t<e?<><Plate y={1190} s={at('صارت')} size={76}>صارت قهوة الجدة</Plate><Act/></>:null}
 {t>=e?<><Dust seed={7}/><div style={{position:'absolute',left:540,top:290,transform:`translate(-50%,-50%) scale(${pop(t,e)})`,display:'flex',alignItems:'center',gap:24,direction:'rtl'}}><div style={{width:200,height:200,borderRadius:52,background:'#fcf9f0',display:'grid',placeItems:'center',boxShadow:`0 0 0 4px ${K.gold}`}}><Logo w={174}/></div><div style={txt(220,900,'#fcf9f0')}>زاد</div></div>
  <Au y={460} s={z+.4} out={h} size={70} w={700}>تدبير ذكي لبيت هادئ</Au>
  <Plate y={450} s={h} out={q} size={72}>حمّله من Google Play</Plate>
  <Au y={430} s={q} size={118}>كم شبح لقيت؟</Au><Au y={590} s={at('لنا')} size={56} w={700} plain="#fff">اكتبوها في التعليقات</Au></>:null}</Black>};

export const Outro=({at})=>{const t=useT(),e=st('outro','3k2');
 return <Black><Cuts id="outro"/>{t<e?<><Au y={200} s={at('بيت')} size={170}>بيت واحد</Au><Au y={420} s={at('على')} size={84} plain="#fff">على نفس الصفحة</Au><Act/></>:<><Plate y={200} s={at('والحلقة')} size={64} c={K.gold}>الحلقة الجاية</Plate><Au y={1010} s={at('قسطين')} size={150}>قسطين</Au><Au y={1200} s={at('وراتب')} size={100} plain="#fff">وراتب واحد!</Au><Act/></>}</Black>};
