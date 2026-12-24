import React from 'react';
import {AbsoluteFill,Img,staticFile,Easing} from 'remotion';
import {C,useT,lerp,pop,Mark,Rosette,Strip,Stamp,Num,i} from '../kit';
import {Shot,Tag,Src2,Big,Flash,Lines,Proof,Links,txt} from '../film';
import {cuts} from '../episode';
import EDIT from './edit.json';
const {Cuts,cutOf,useIn}=cuts(EDIT),st=(sc,id)=>Math.round(cutOf(sc,id).s*30)/30,RED='#ff4b3e',Black=({children})=><AbsoluteFill style={{background:'#000'}}>{children}</AbsoluteFill>;
// فقاعة كلام: me = على اليمين
const Say=({y,s,text,who,me,size=62,c})=>{const t=useT();if(t<s)return null;return <div style={{position:'absolute',top:y,[me?'right':'left']:95,transform:`scale(${pop(t,s,.3)})`,transformOrigin:me?'100% 100%':'0% 100%',background:c??(me?'#d9f7cf':'#fffdf6'),borderRadius:42,[me?'borderBottomRightRadius':'borderBottomLeftRadius']:8,padding:'12px 40px 24px',boxShadow:'0 16px 30px #0009',...txt(size,800),textAlign:'right',whiteSpace:'nowrap'}}>{who?<div style={{fontSize:36,color:C.em,fontWeight:900}}>{who}</div>:null}{text}</div>};
const Src3=()=><Src2>مشهد تمثيلي</Src2>;

export const Hook=({at})=>{const t=useT(),b=st('hook','b2'),h=st('hook','b3'),q=st('hook','b4'),m=at('مين');
 return <Black><Cuts id="hook"/>
 {t<b?<><Lines y={170} s={at('كيسين')-.05} size={120} lines={[[{t:'كيسين',c:C.red},' رز']]}/><Stamp text="ما انفتحوا!" x={540} y={1240} s={at('ما')} size={84} rot={-5}/></>:null}
 {t>=h&&t<q?<Stamp text="الثالث!" x={540} y={330} s={at('الثالث')} size={150} rot={-7}/>:null}
 {t>=m-.05?<><Big s={m-.05} y={1165} size={120}>مين <span style={{color:RED}}>الغلطان؟</span></Big><Mark k="line" p={[205,1338,575,1328]} s={m+.3} w={13} c={RED}/></>:null}
 {t<q?<Src3/>:null}</Black>};

export const Sting=()=>{const t=useT();return <Black><Shot id="st2"/> <div style={{position:'absolute',left:540-560,top:900-560,opacity:lerp(t,.1,.5,0,1),rotate:`${t*22}deg`}}><Rosette r={560} n={16} c="#cfe8c455" turn={t}/></div>
 <div style={{position:'absolute',left:540,top:900,transform:`translate(-50%,-50%) rotate(-3deg) scale(${lerp(t,.12,.27,2.8,1,Easing.in(Easing.quad))})`,opacity:lerp(t,.12,.2,0,1),background:'#cfe8c4',padding:'26px 74px 58px',border:'9px double #0f5a38',outline:'16px solid #cfe8c4',boxShadow:'0 0 0 24px #0f5a38,0 40px 90px #000c'}}><div style={{fontFamily:'Rakkas',fontSize:230,lineHeight:1.05,color:'#0f5a38',whiteSpace:'nowrap',direction:'rtl'}}>حكاية بيت</div></div>
 <div style={{position:'absolute',top:1195,width:1080,opacity:lerp(t,.6,.8,0,1),...txt(56,700,'#fff'),textShadow:'0 4px 14px #000'}}>الحلقة 2: الكيس الثالث</div></Black>};

export const Who=({at})=>{const t=useT(),on=useIn('who'),W=[['c2','الأول: عليه عرض!',at('عرض'),'e2_offer'],['c3','«البيت ما يخلى من الرز»',at('البيت'),'e2_gran']],f=at('فاضية');
 return <Black><Cuts id="who"/>
 {on('c1')?<Lines y={1010} s={0} size={90} lines={[['أبو فهد'],['فتح ',{t:'تحقيق',c:C.red}]]}/>:null}
 {W.map(([id,x,w])=>on(id)?<Tag key={id} text={x} y={1240} s={w-.05} size={70}/>:null)}
 {on('c4')?<Tag text="الثالث: أم فهد" y={1240} s={at('أم')-.05} size={72}/>:null}
 {[['e2_offer',at('عرض')],['e2_gran',at('الرز')],['e2_jar',f+.1]].map(([p,s],n)=><Proof key={p} src={p} x={790-n*250} s={s+.15} rot={[-5,4,-3][n]}/>)}
 <Stamp text="فاضية!" x={540} y={1230} s={f} size={110} rot={-6}/></Black>};

export const Twist=({at})=>{const t=useT(),b=st('twist','d2'),z=at('بس');
 return <Black><Cuts id="twist"/>{t<b?<Stamp text="كلهم صح!" x={540} y={1230} s={at('صح')} size={130} rot={-6} c={C.em}/>:<><Say y={210} s={z+.1} who="أبو فهد" text="شريت رز"/><div style={{position:'absolute',top:425,left:110,...txt(44,800,RED),background:'#000a',borderRadius:14,padding:'4px 24px 10px',opacity:lerp(t,z+.55,z+.7,0,1)}}>ما انرسلت!</div><Big s={at('محد')} y={1030} size={145}>محد <span style={{color:RED}}>قال</span></Big></>}</Black>};

export const More=({at})=>{const t=useT(),on=useIn('more'),k=st('more','e3'),v=at('كل');
 return <Black><Cuts id="more"/>
 {on('e2')?<>{t<at('وطحينة')?<Tag text="كاتشب × 3" y={300} s={at('ثلاث')} size={96} rot={-3}/>:<Tag text="طحينة ورا طحينة" y={300} s={at('وطحينة')} size={84} rot={2}/>}</>:null}
 {on('e3')?<><Say y={190} s={v} who="أبو فهد" text="أكيد أم فهد جابته"/><Say y={420} s={v+.45} me who="أم فهد" text="أكيد أبو فهد جابه"/><Say y={650} s={v+.9} who="فهد" text="أكيد أحد جابه"/></>:null}
 <Stamp text="ومحد جابه!" x={540} y={1230} s={at('ومحد')} size={110} rot={-6}/></Black>};

export const Waste=({at})=>{const t=useT(),n=at('خمسمية'),k=at('كل');
 return <Black><Cuts id="waste"/>{t<st('waste','q2')?<Lines y={170} s={0} size={98} lines={[['السالفة ',{t:'أكبر',c:C.red}],['من بيت أبو فهد']]}/>:null}
 {t>=n?<><Num x={540} y={430} size={340} c={C.red} s={n} style={{textShadow:'8px 8px 0 #fff,-8px 8px 0 #fff,8px -8px 0 #fff,-8px -8px 0 #fff,0 20px 50px #000a',direction:'ltr'}}>{Math.round(lerp(t,n,n+.9,90,557))}</Num><Lines y={640} s={at('ألف')} size={104} lines={[['ألف طن رز']]}/><Stamp text="تنهدر كل سنة!" x={540} y={1220} s={k} size={96} rot={-5}/><Src2>المصدر: دراسة المؤسسة العامة للحبوب، 2019</Src2></>:null}</Black>};

export const Father=({at})=>{const z=at('عندنا'),t=useT();return <Black><Cuts id="father"/>{t<st('father','t2')?<Tag text="مو ناقصه رز" y={1240} s={at('ناقصه')} size={84}/>:null}<Big s={z} y={1080} size={185}>«عندنا!»</Big></Black>};
export const Reveal=({at})=>{const z=at('زادو');return <Black><Cuts id="reveal"/><Flash s={z}/><Strip y={230} s={z+.12} size={190} rot={-4} lines={[['زادو']]}/></Black>};

// شاشة قايمة المشتريات الحقيقية، والكاميرا بتقرب على سطر الرز. BOX: مكان السطر في الصورة 1080×2400
import APP from './app.json';
const Screen=({app,s,z,z2})=>{const t=useT(),A=APP[app],M=A.mark,[x0,y0,x1,y1]=A.row,p=lerp(t,s,z,0,1,Easing.bezier(.5,0,.15,1)),k=.62+(A.k-.62)*p,fx=540+(A.fx-540)*p,cy=1200+((y0+y1)/2-1200)*p,X=540-fx*k,Y=(700+60*p)-cy*k,on=([a,b])=>[X+a*k,Y+b*k],[a,b]=on([(M[0]+M[2])/2,(M[1]+M[3])/2]);
 return <AbsoluteFill style={{background:'radial-gradient(circle at 50% 38%,#1d7a50,#071c15 75%)'}}><div style={{position:'absolute',left:540-620,top:760-620,rotate:`${t*8}deg`}}><Rosette r={620} n={14} c="#dbe78b30" turn={t*.5}/></div>
  <div style={{position:'absolute',left:X-16,top:Y-16,width:1080*k+32,height:2400*k+32,background:'#101513',borderRadius:104*k+16,boxShadow:'0 40px 90px #000b'}}/><Img src={staticFile(`app/${A.img}.png`)} style={{position:'absolute',left:X,top:Y,width:1080*k,height:2400*k,borderRadius:104*k}}/>
  <Mark p={[a,b,(M[2]-M[0])*k+90,(M[3]-M[1])*k+34]} s={z2} w={11}/><AbsoluteFill style={{background:'linear-gradient(#0009,#0000 9%,#0000 64%,#071c15e6 76%,#071c15 100%)'}}/></AbsoluteFill>};
export const Features=({at})=>{const t=useT(),on=useIn('features'),n=EDIT.cuts.features.find(c=>!c.id),a=Math.round(n.s*30)/30,e=Math.round((n.s+n.d)*30)/30,k=Math.round((at('شطب')-.05)*30)/30;
 return <Black><Cuts id="features"/>
 {on('v1')?<Lines y={190} s={at('وحدة')-.1} size={104} lines={[['قايمة ',{t:'وحدة',c:C.red}],['للبيت كله']]}/>:null}
 {on('v2')?<Say y={260} s={at('رز')-.05} me who="فهد كتب" text="رز" size={110}/>:null}
 {t>=a&&t<e?<><Screen app="list" s={a+.1} z={at('في')} z2={at('اثنين')}/><Stamp text="مو ناقص!" x={540} y={1250} s={at('مو')} size={104} rot={-5} c={C.em}/></>:null}
 {on('v3')?<Tag text="أبو فهد من السوق" y={1240} s={at('وأبو')} size={70}/>:null}
 {t>=k&&t<st('features','v5')?<><Screen app="bought" s={k-.35} z={k+.35} z2={at('الخبز')-.25}/><Tag text="شطب الخبز" y={1250} s={k+.05} size={80}/></>:null}
 {on('v5')?<Tag text="ودخل المخزن لحاله" y={1240} s={at('المخزن')-.1} size={70}/>:null}
 {t>=st('features','v6')?<><Say y={180} s={at('عندنا')-.05} me text="عندنا حليب؟" size={84}/><Say y={375} s={at('ويرد')} who="زادو" text="إيه، في البيت 4" size={70}/></>:null}{(t>=a&&t<e||t>=st('features','v6'))?<Src2>أرقام للتوضيح</Src2>:null}</Black>};

export const Family=({at})=>{const t=useT(),g=at('الجدة'),fl=g+.15,p=t<fl?0:lerp(t,fl,fl+.2,0,1),L=(x,y)=>x+(y-x)*p,m=cutOf('family','m21').d+.07;
 return <AbsoluteFill style={{background:'#d4c5a0'}}><div style={{position:'absolute',left:L(0,100),top:L(0,230),width:L(1080,880),height:L(1920,1290),background:'#fffdf6',boxShadow:p?'0 26px 44px #0006':'none',rotate:`${3*p}deg`}}>
  <div style={{position:'absolute',left:L(0,30),top:L(0,30),width:L(1080,820),height:L(1920,1080),overflow:'hidden'}}><div style={{position:'absolute',left:0,top:0,width:1080,height:1920,transformOrigin:'0 0',transform:`translate(0px,${L(0,-250)}px) scale(${L(1,820/1080)})`}}>{p>0?<Img src={staticFile('ph/family_z.jpg')} style={{width:1080,height:1920}}/>:<Cuts id="family"/>}</div></div>
  {p>0?<div style={{position:'absolute',bottom:40,width:'100%',opacity:p,whiteSpace:'nowrap',...txt(74,900)}}>قايمة وحدة للبيت كله</div>:null}</div>
  {t<st('family','m22')?<Links s={at('البيت')} a={[at('الأب'),at('والأم'),at('والعيال')]} m1={m}/>:null}<Flash s={fl} d={.25}/></AbsoluteFill>};

export const Cta=({at})=>{const t=useT(),e=st('cta','z23'),z=at('زاد'),h=at('حمله'),q=at('واكتب');
 return <AbsoluteFill style={{background:C.em}}><Cuts id="cta"/>{t<e?<>{t<st('cta','z22')?<Tag text="والثلاث أكياس؟" y={1240} s={0} size={80}/>:<Stamp text="كبسة للحارة كلها!" x={540} y={1240} s={at('للحارة')} size={88} rot={-5} c={C.em}/>}</>:<>
  <div style={{position:'absolute',left:540-520,top:330-520,rotate:`${t*10}deg`}}><Rosette r={520} n={14} c="#dbe78b38" turn={t*.5}/></div>
  <div style={{position:'absolute',left:540,top:270,transform:`translate(-50%,-50%) scale(${pop(t,e)})`,display:'flex',alignItems:'center',gap:22,direction:'rtl'}}><div style={{width:210,height:210,borderRadius:54,background:'#fcf9f0',display:'grid',placeItems:'center'}}><Img src={i('logo').replace('.png','.svg')} style={{width:184}}/></div><div style={txt(230,900,'#fcf9f0')}>زاد</div></div>
  {t<h?<div style={{position:'absolute',top:450,width:1080,opacity:lerp(t,z+.3,z+.65,0,1),...txt(62,700,C.lime)}}>تدبير ذكي لبيت هادئ</div>:null}
  {t>=h&&t<q?<Strip y={470} s={h} size={80} lines={[['حمّله من Google Play']]}/>:null}
  <Lines y={440} s={q} size={78} lines={[['كم ',{t:'كيس رز',c:C.red},' في بيتكم؟'],['اكتبوها في التعليقات']]}/></>}</AbsoluteFill>};

export const Outro=({at})=>{const t=useT(),e=st('outro','n21'),w=st('outro','n22');
 return <Black><Cuts id="outro"/>{t<e?<><Big s={at('بيت')} y={300} size={150}>بيت واحد</Big><div style={{position:'absolute',top:510,width:1080}}><Strip y={0} s={at('على')} size={92} lines={[['على نفس الصفحة']]}/></div></>:<><Strip y={170} s={at('والحلقة')} size={84} lines={[['الحلقة الجاية']]}/>{t<w?<Tag text="29 ريال... كل شهر" y={1240} s={at('تسعة')} size={80}/>:<Stamp text="وين تروح؟" x={540} y={1240} s={at('وين')} size={120} rot={-6}/>}</>}</Black>};
