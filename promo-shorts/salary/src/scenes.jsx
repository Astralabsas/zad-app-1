import React from 'react';
import {AbsoluteFill,Img,interpolate,Easing} from 'remotion';
import LAND from './land.json';
import {C,i,cl,useT,lerp,pop,wob,Paper,Rosette,Cut,Strip,Stamp,Src,Card,Num,Cam,Mark,Arrow} from './kit';
const R=(t)=>({t,c:C.red});
const txt=(size,w=800,c=C.ink)=>({fontFamily:'Alex',fontWeight:w,fontSize:size,color:c,direction:'rtl',textAlign:'center',lineHeight:1.25});
const ease=Easing.inOut(Easing.cubic);

// ورقة «الراتب» اللي بتتاكل
const Note=({bites})=><svg width="760" height="380" viewBox="0 0 760 380" style={{overflow:'visible'}}>
  <defs><mask id="bite"><rect width="760" height="380" fill="#fff"/>{bites.map(([x,y,r],n)=><g key={n} fill="#000">{[0,1,2,3,4].map(a=><circle key={a} cx={x+Math.cos(a*1.26)*r*.45} cy={y+Math.sin(a*1.26)*r*.45} r={r*.62}/>)}</g>)}</mask></defs>
  <g mask="url(#bite)"><rect width="760" height="380" rx="10" fill="#e9f3cf"/><rect x="18" y="18" width="724" height="344" fill="none" stroke={C.em} strokeWidth="5"/><rect x="30" y="30" width="700" height="320" fill="none" stroke={C.em} strokeWidth="2"/>
  <g transform="translate(150,190)">{[0,1,2,3,4,5,6,7].map(j=><ellipse key={j} rx="104" ry="42" fill="none" stroke={C.em} strokeWidth="2" transform={`rotate(${j*22.5})`}/>)}</g>
  <text x="480" y="165" textAnchor="middle" fontFamily="Alex" fontWeight="900" fontSize="120" fill={C.em}>18,000</text><text x="480" y="255" textAnchor="middle" fontFamily="Alex" fontWeight="700" fontSize="56" fill={C.ink}>راتب أبو فهد</text><text x="480" y="315" textAnchor="middle" fontFamily="Alex" fontWeight="500" fontSize="34" fill={C.em}>ريال، كل شهر</text></g></svg>;

export const Hook=({at,d})=>{const t=useT(),e=at('الشهر'),q=at('مين');
 const B=[[720,40,120],[640,340,130],[690,190,150],[520,60,130],[480,330,140],[380,190,160],[230,60,130],[190,320,140],[60,190,170]],n=Math.floor(interpolate(t,[e,q-.15],[0,B.length],cl));
 const money=Math.round(18000*(1-n/B.length)/100)*100;
 return <Paper color="#c9d98a" grid><AbsoluteFill style={{left:140,top:240}}><Rosette r={400} c="#0c3b2a33" turn={t*.4}/></AbsoluteFill>
 <Cam k={[[0,540,960,1.08],[e,540,900,1],[q,540,900,1],[d,540,860,1.08]]}>
  <Cut src="tarek" x={540} y={890} w={860} s={-1} seed={1}/>
  {n<B.length?<div style={{position:'absolute',left:160,top:960+(n&&t<q?wob(t*3,2,7):0),rotate:`${-4+wob(t,3,.8)}deg`,filter:'drop-shadow(0 14px 12px #0005)'}}><Note bites={B.slice(0,n)}/></div>:null}
  {t>=e&&t<q+.2?[0,1,2,3,4,5,6,7].map(j=><div key={j} style={{position:'absolute',left:300+j*62,top:1250+((t*620+j*137)%300),width:24,height:17,background:'#e9f3cf',border:`3px solid ${C.em}`,rotate:`${j*47+t*300}deg`}}/>):null}
 </Cam>
 {t<q?<><Strip y={120} size={98} s={-1} lines={[['راتب ',{t:money.toLocaleString('en'),c:n?C.red:C.ink},' ريال']]}/><Mark p={[548,190,390,150]} s={at('ثمنطعش')} seed={2}/></>:<><Strip y={120} size={112} s={q} lines={[['مين ',R('أكل'),' الراتب؟']]}/><Mark k="line" p={[190,296,890,282]} s={q+.3} w={12}/></>}
 </Paper>};

export const Sting=()=>{const t=useT();return <Paper color={C.em}>
  <div style={{position:'absolute',left:540-620,top:900-620,rotate:`${t*24}deg`,scale:lerp(t,0,.7,.2,1)}}><Rosette r={620} n={18} c="#dbe78b88" turn={t}/></div>
  <div style={{position:'absolute',left:540-380,top:900-380,rotate:`${-t*36}deg`}}><Rosette r={380} n={12} k={7} c="#7ae3b6aa" turn={-t}/></div>
  <Cut src="sara" x={170} y={1500} w={560} s={.12} from="left" rot={7}/><Cut src="teta" x={930} y={1500} w={560} s={.22} from="right" rot={-7}/>
  <Cut src="receipt" x={210} y={330} w={300} s={.3} from="left" rot={-14}/><Cut src="cooked_rice" x={880} y={330} w={300} s={.38} from="right" rot={12}/>
  <div style={{position:'absolute',left:540,top:890,transform:`translate(-50%,-50%) rotate(-3deg) scale(${lerp(t,.5,.64,2.6,1,Easing.in(Easing.quad))})`,opacity:lerp(t,.5,.55,0,1),background:C.lime,padding:'20px 70px 44px',border:`10px double ${C.ink}`,outline:`14px solid ${C.lime}`,textAlign:'center'}}>
   <div style={{fontFamily:'Rakkas',fontSize:220,lineHeight:1.05,color:C.ink,whiteSpace:'nowrap',direction:'rtl'}}>حكاية بيت</div><div style={{...txt(46,700,C.red),marginTop:16}}>من زاد: مين ياكل الراتب؟</div></div><div style={{position:'absolute',top:1130,width:1080,opacity:lerp(t,.85,1.05,0,1),...txt(44,600,'#fcf9f0')}}>قصة تمثيلية، بأرقام حقيقية</div></Paper>};

export const Income=({at,d})=>{const t=useT(),a=at('متوسط'),b=at('وتصرف'),c=at('يعني'),k=at('حدعش');
 const row=(y,s,label,val,w,col)=>t<s?null:<div style={{position:'absolute',right:90,top:y}}><div style={{...txt(50,700),textAlign:'right'}}>{label}</div><div style={{height:170,width:lerp(t,s,s+.7,0,w),background:col,marginTop:10,overflow:'hidden',boxShadow:'0 12px 0 #0002',marginRight:0,display:'flex',alignItems:'center',justifyContent:'center'}}><span style={{...txt(98,900,'#fff'),direction:'ltr',whiteSpace:'nowrap'}}>{Math.round(lerp(t,s,s+.8,0,val)).toLocaleString('en')}</span></div></div>;
 return <Paper color={C.cream} grid>
 {t<a?<Cam k={[[0,540,900,1],[a,540,900,1.12]]}>{[[200,560],[880,560],[540,760],[200,1060],[880,1060]].map(([x,y],n)=><Cut key={n} src="tarek" x={x} y={y} w={430} s={n===2?0:.25+n*.09} seed={n} style={{filter:n===2?'none':'grayscale(1) sepia(.35)'}}/>)}<Strip y={1190} s={.25} size={96} lines={[['أبو فهد ',R('مو لحاله')]]}/><Mark p={[540,700,470,560]} s={.05} w={12} seed={8}/></Cam>:null}
 {t>=a&&t<c?<><Src>المصدر: الهيئة العامة للإحصاء، مسح 2023</Src><Strip y={150} s={a} size={70} lines={[['متوسط الأسرة السعودية'],['في الشهر']]}/>{row(520,a+.3,'الدخل',18056,900,C.em)}{row(860,b,'المصروف',16028,799,C.red)}<Arrow p={[[250,790],[170,850],[178,960]]} s={b+.15}/><Cut src="money_with_wings" x={250} y={1260} w={360} s={b+.3} from="right" rot={-8}/></>:null}
 {t>=c?<><Src>المصدر: الهيئة العامة للإحصاء، مسح 2023</Src><Strip y={130} s={c} size={92} lines={[['من كل ',{t:'100',c:C.em},' ريال']]}/>
  {Array.from({length:100},(_,n)=>{const x=162+(n%10)*84,y=400+Math.floor(n/10)*84,keep=n>=89,f=k-.75+(n*37%89)/89*.75,g=t-f,q=pop(t,c+.05+n*.004,.25);if(!keep&&g>1.1)return null;
   return <Img key={n} src={i('coin')} style={{position:'absolute',left:x-40,top:y-40+(keep||g<0?0:g*g*2600-g*300),width:80,scale:q*(keep&&t>k?1+.12*Math.abs(Math.sin((t-k)*6+n)):1),rotate:`${keep||g<0?0:g*400}deg`}}/>})}
  <Num x={540} y={680} size={400} c={C.red} s={k} style={{textShadow:`0 0 0 #fff,8px 8px 0 #fff,-8px 8px 0 #fff,8px -8px 0 #fff,-8px -8px 0 #fff`}}>11</Num><Strip y={910} s={k+.12} size={90} lines={[['ريال ',R('بس')]]}/><Mark p={[540,690,640,470]} s={k+.1} w={14} seed={4}/></>:null}</Paper>};

const Sack=({x,y,s,rot})=>{const t=useT(),p=pop(t,s);return t<s?null:<svg width="230" height="290" viewBox="0 0 230 290" style={{position:'absolute',left:x-115,top:y-145,rotate:`${rot+wob(t,x)}deg`,scale:p,filter:'drop-shadow(0 10px 8px #0005)'}}><path d="M30 40Q115 12 200 40Q226 160 206 268Q115 292 24 268Q4 160 30 40Z" fill="#f7efd9" stroke="#fff" strokeWidth="10"/><path d="M42 48Q115 26 188 48L182 78Q115 60 48 78Z" fill={C.red}/><path d="M22 215Q115 238 208 215L204 246Q115 268 26 246Z" fill={C.em}/><text x="115" y="170" textAnchor="middle" fontFamily="Rakkas" fontSize="96" fill={C.ink}>رز</text></svg>};
export const Case=({at,d})=>{const t=useT(),o=at('مصروف')-.2,l=at('لقى',1),q=[at('قهوة'),at('وتوصيل'),at('واشتراك'),at('وكيس')],z=at('اثنين');
 const P=[[290,470],[790,520],[290,1060],[790,1110]];
 const lab=['قهوة كل يوم','توصيل','اشتراك منسي','كيس رز'];
 return <Paper color="#17543a"><AbsoluteFill style={{backgroundImage:'radial-gradient(#ffffff14 2px,transparent 3px)',backgroundSize:'26px 26px'}}/>
 {t<l?<><Cut src="tarek" x={540} y={1010} w={800} s={-1} seed={2}/><div style={{position:'absolute',inset:0,translate:`${Math.sin(t*1.9)*250}px ${Math.cos(t*1.5)*110}px`}}><Cut src="magnifying_glass_tilted_right" x={560} y={820} w={520} s={0}/></div>
   <Strip y={140} s={0} size={110} lines={[['أبو فهد'],['فتح ',R('تحقيق')]]}/>{t>o?<Stamp text="مصروف كبير؟ ما لقى" x={540} y={1290} s={at('ما')} size={66}/>:null}</>
 :<Cam k={[[l,540,800,1],[q[0],P[0][0]+40,P[0][1],1.65],[q[1]-.12,P[0][0]+40,P[0][1],1.72],[q[1]+.2,P[1][0]-40,P[1][1],1.65],[q[2]-.12,P[1][0]-40,P[1][1],1.72],[q[2]+.25,P[2][0]+40,P[2][1],1.65],[q[3]-.12,P[2][0]+40,P[2][1],1.72],[q[3]+.25,P[3][0]-40,P[3][1],1.6],[z+.5,P[3][0]-40,P[3][1],1.72],[z+1.0,540,800,.97],[Math.max(d,z+1.1),540,800,1.0]]}>
  {P.map(([x,y],n)=><Card key={n} x={x} y={y} w={430} h={500} rot={[-4,3,3,-3][n]} s={l-.2+n*.05} pin seed={n}><div style={{position:'absolute',inset:'22px 22px 104px',background:['#dbe78b','#f3c9a5','#c9d4f0','#f0d9a0'][n]}}/><div style={{position:'absolute',bottom:20,width:'100%',...txt(48,800)}}>{lab[n]}</div></Card>)}
  <svg width="1080" height="1920" style={{position:'absolute',overflow:'visible'}}><path d="M290 240 L790 290 L290 830 L790 880" fill="none" stroke={C.red} strokeWidth="7" pathLength="1" strokeDasharray="1" strokeDashoffset={1-lerp(t,q[0],q[3]+.3,0,1,Easing.linear)}/></svg>
  <Cut src="hot_beverage" x={290} y={440} w={330} s={q[0]} seed={4}/><Cut src="motor_scooter" x={790} y={500} w={350} s={q[1]} from="left" seed={5}/>
  <Cut src="television" x={290} y={1030} w={320} s={q[2]} seed={6}/>{t>q[2]+.5?<Num x={300} y={1040} size={42} c="#fff" s={q[2]+.5} style={{background:C.red,padding:'4px 16px'}}>يتجدد تلقائي</Num>:null}
  <Sack x={t>z?710:790} y={1080} s={q[3]} rot={-4}/><Sack x={885} y={1090} s={z} rot={7}/><Mark p={[795,1080,430,360]} s={z+.12} w={9} seed={6}/>
  {P.map(([x,y],n)=><Stamp key={n} text="مشتبه" x={x+(n%2?90:-90)} y={y-150} s={n===3?z+.45:q[n]+.6} size={48}/>)}
 </Cam>}</Paper>};

export const Waste=({at,d})=>{const t=useT(),h=at('هدر'),n4=at('أربعين'),w=at('وبيوت'),m=at('مليار',1),day=at('كل');
 const F=['bread','poultry_leg','tomato','cooked_rice','red_apple','cheese_wedge','egg','shallow_pan_of_food'];
 if(t<w)return <Paper color="#e3b98f" grid><Src>المصدر: وزارة البيئة والمياه والزراعة، 2021</Src>
  {F.concat(F).map((f,n)=>{const s=h-.3+n*.21,g=t-s;if(g<0||g>1.15)return null;return <Img key={n} src={i('o_'+f)} style={{position:'absolute',left:540+(n%2?1:-1)*(455-(g/1.15)**3*400)-105,top:-220+g*g*1080+g*150,width:210,rotate:`${n*40+g*190}deg`}}/>})}
  <Cut src="wastebasket" x={540} y={1190} w={560} s={0} seed={1}/>{t<h?<Strip y={180} s={0} size={98} lines={[['السالفة ',R('أكبر')],['من بيت أبو فهد']]}/>:null}
  {t>=n4?<><Num x={540} y={370} size={300} c={C.red} s={n4} style={{textShadow:'0 10px 0 #fff'}}>40</Num><Strip y={540} s={n4+.18} size={104} lines={[['مليار ريال'],['هدر كل سنة']]}/><Mark p={[540,372,560,350]} s={n4+.1} w={13} seed={9}/></>:null}</Paper>;
 const G=360,rot=-(t-w)*.75;return <Paper color="#0f3f4d"><Src dark>المصدر: برنامج الأمم المتحدة للبيئة 2024</Src>
  <div style={{position:'absolute',left:540-G,top:830-G,scale:pop(t,w,.5)}}><svg width={2*G} height={2*G} viewBox={`${-G} ${-G} ${2*G} ${2*G}`} style={{overflow:'visible'}}><circle r={G} fill="#7ae3b6" stroke="#fcf9f0" strokeWidth="14"/>
   {Array.from({length:9},(_,n)=>{const q=(n/9*Math.PI+rot)%Math.PI,k=Math.cos(q)*G;return <ellipse key={n} rx={Math.abs(k)} ry={G} fill="none" stroke="#0c3b2a22" strokeWidth="3"/>})}
   {LAND.map(([la,lo],n)=>{const a=lo-.78-rot,x=Math.cos(la)*Math.sin(a),y0=Math.sin(la),z0=Math.cos(la)*Math.cos(a),T=.32,y=y0*Math.cos(T)-z0*Math.sin(T),z=y0*Math.sin(T)+z0*Math.cos(T);return z<.04?null:<circle key={n} cx={(x*G*.97).toFixed(1)} cy={(-y*G*.97).toFixed(1)} r={(4+z*13).toFixed(1)} fill={C.em}/>})}</svg></div>
  {F.map((f,n)=>{const a=n/8*Math.PI*2+t*1.1;return <Img key={n} src={i('o_'+f)} style={{position:'absolute',left:540+Math.cos(a)*430-85,top:830+Math.sin(a)*430-85,width:170,scale:pop(t,w+.1+n*.05)}}/>})}
  <Strip y={130} s={m-.35} size={108} lines={[['+',R('مليار'),' وجبة']]}/>{t>day?<Stamp text="كل يوم!" x={540} y={1340} s={day} size={110} rot={-6}/>:null}</Paper>};

const Room=({x,y,src,c,item,iy=0,w=330})=><div style={{position:'absolute',left:x-250,top:y-240,width:500,height:480,background:c,border:'12px solid #fcf9f0',boxShadow:'0 14px 22px #0005',overflow:'hidden'}}><AbsoluteFill style={{backgroundImage:'repeating-linear-gradient(90deg,#fff2 0 22px,transparent 22px 66px)'}}/><Img src={i(src)} style={{position:'absolute',left:238-w/2,top:80,width:w}}/><Img src={i('o_'+item)} style={{position:'absolute',left:item==='abacus'?300:10,top:iy||20,width:170}}/></div>;
export const Home=({at,d})=>{const t=useT(),a=at('يحسب')-.25,b=at('وأم')-.05,c=at('والعيال')-.05,h=at('بيت'),j=at('وكل')-.1;
 const s=lerp(t,j,j+1.1,0,1,ease),sea=lerp(t,j-.1,j+.7,0,1);
 const P=[[540,430,-150,-60,a,'أبو فهد: يحسب'],[290,930,-10,60,b,'أم فهد: شايلة البيت'],[790,930,20,330,c,'العيال: ما يدرون']];
 return <Paper color={C.sand} grid><AbsoluteFill style={{background:'#2f8fa3',opacity:sea}}/>{sea>0?<svg width="1080" height="1920" style={{position:'absolute',opacity:sea}}>{Array.from({length:16},(_,n)=><path key={n} d={`M-60 ${n*120+40} q30 -22 60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0 t60 0`} transform={`translate(${Math.sin(t*1.4+n)*34} 0)`} fill="none" stroke="#fff5" strokeWidth="6"/>)}</svg>:null}
 <Cam k={[[0,540,760,.92],[a,540,470,1.5],[b-.1,540,470,1.56],[b+.3,310,940,1.55],[c-.1,310,940,1.62],[c+.3,770,940,1.55],[h-.1,770,940,1.62],[h+.45,540,760,.93],[j,540,760,.93],[d,540,800,.82]]}>
  <svg width="1080" height="1920" style={{position:'absolute',overflow:'visible',opacity:1-s}}><path d="M540 -60 L1090 210 L-10 210 Z" fill={C.red} stroke="#fcf9f0" strokeWidth="14"/></svg>
  {P.map(([x,y,dx,dy,,],n)=><div key={n} style={{position:'absolute',inset:0,translate:`${dx*s}px ${dy*s+s*Math.sin(t*2.2+n*2)*14}px`,rotate:`${s*[2,-3,4][n]}deg`,transformOrigin:`${x}px ${y}px`}}>
   {s>0?<div style={{position:'absolute',left:x-330,top:y+165,width:660,height:170,borderRadius:'50%',background:'#ecd08f',border:'10px solid #fcf9f0',opacity:s}}/>:null}
   <Room x={x} y={y} src={['tarek','sara','malak'][n]} c={['#b9cf7a','#d79a86','#8fb3d9'][n]} item={['abacus','memo','video_game'][n]} iy={[30,20,270][n]} w={[330,350,310][n]}/></div>)}
  {P.map(([x,y,,,ts,tx],n)=>t>ts&&t<(P[n+1]?P[n+1][4]:h)?<Strip key={n} x={x} y={y+175} s={ts+.12} size={44} lines={[[tx]]}/>:null)}
 </Cam>{t>j+.3?<Strip y={150} s={j+.3} size={100} lines={[['كل واحد'],['في ',R('جزيرة')]]}/>:null}</Paper>};

export const Father=({at,d})=>{const t=useT(),a=at('أحد',1),q=[at('ما'),at('وما'),at('وما',1)],W=['ما ينام','ما يصارخ','ما ينسى شي'];
 const fl=t<.12?.3:t<.2?1:t<.3?.5:1;
 return <Paper color={C.night}><AbsoluteFill style={{background:'radial-gradient(ellipse 620px 800px at 50% 40%,#d9b96b,#6e5a2c 55%,#071c15 100%)',opacity:fl*.95}}/>
  <AbsoluteFill style={{backgroundImage:'repeating-linear-gradient(90deg,#0002 0 3px,transparent 3px 120px)'}}/>
  <Img src={i('shadow_dad')} style={{position:'absolute',left:540,top:780,width:lerp(t,a-.3,d,640,1120,Easing.out(Easing.cubic)),transform:`translate(-50%,-50%) skewX(${Math.sin(t*1.3)*2}deg)`,opacity:lerp(t,a-.5,a+.5,0,.86),maskImage:'linear-gradient(#000 62%,transparent 94%)',WebkitMaskImage:'linear-gradient(#000 62%,transparent 94%)'}}/>
  <AbsoluteFill style={{background:'linear-gradient(transparent 62%,#04120d 78%)'}}/>
  {t<a?<Strip y={620} s={.3} size={92} bg={C.cream} lines={[['مين يشوف'],['الصورة ',R('كاملة؟')]]}/>:null}
  {W.map((w,n)=>t>q[n]&&t<(q[n+1]??99)?<Strip key={n} y={1150} s={q[n]} size={124} lines={[[w]]} rot={[-3,2,-2][n]}/>:null)}</Paper>};

const Rays=({c1,c2,sp=14})=>{const t=useT();return <AbsoluteFill style={{left:-700,top:-300,width:2480,height:2480,background:`repeating-conic-gradient(${c1} 0 10deg,${c2} 10deg 20deg)`,rotate:`${t*sp}deg`}}/>};
export const Reveal=({at,d})=>{const t=useT(),z=at('زادو');return <Paper color="#a6f5d9">{t<z?<><AbsoluteFill style={{background:'#f3e2a8'}}/><Img src={i('shadow_dad')} style={{position:'absolute',left:540,top:780,width:lerp(t,0,z,1080,560),transform:'translate(-50%,-50%)',opacity:.7,maskImage:'linear-gradient(#000 62%,transparent 94%)',WebkitMaskImage:'linear-gradient(#000 62%,transparent 94%)'}}/></>:<><Rays c1="#a6f5d9" c2="#7ae3b6"/>
  <Cut src="z_hero" x={540} y={760} w={lerp(t,z,d+.3,880,950)} s={z} seed={1}/><Strip y={1165} s={z+.12} size={165} rot={-4} lines={[['زادو']]}/></>}
  <AbsoluteFill style={{background:'#fff',opacity:t<z?0:lerp(t,z,z+.35,1,0)}}/></Paper>};

const Phone=({src,x,y,w,s,children})=>{const t=useT(),p=pop(t,s,.5);return t<s?null:<div style={{position:'absolute',left:x-w/2,top:y-w*1.08,width:w,height:w*2.16,borderRadius:58,border:'16px solid #10241c',background:'#fff',overflow:'hidden',boxShadow:'0 0 0 8px #fcf9f0,0 30px 40px #0006',translate:`0 ${(1-p)*1300}px`,rotate:'-2deg'}}><Img src={i(src)} style={{width:'100%'}}/>{children}</div>};
export const Features=({at,d})=>{const t=useT(),f=at('الفاتورة')-.1,g=at('وزادو')-.05,m=at('أم')-.1,q=at('وش')-.1,r=at('واقترح')-.05,p=at('وقبل')-.1,k=at('كم');
 const J=['tomato','egg','cheese_wedge','cooked_rice','red_apple','bread'];
 if(t<m)return <Paper color="#bfe6cf" grid><AbsoluteFill style={{background:'#fff',opacity:t<f+.35?0:lerp(t,f+.35,f+.6,.95,0)}}/>
  <div style={{position:'absolute',inset:0,translate:`${lerp(t,g-.1,g+.3,0,-1250)}px 0`}}><Cut src="tarek" x={260} y={1020} w={620} s={-.2} from="left" seed={1}/><Cut src="receipt" x={740} y={720} w={520} s={.1} rot={5} seed={2}/>
  <svg width="1080" height="1920" style={{position:'absolute',scale:lerp(t,f-.3,f+.2,1.25,1)}}>{[[470,430,1,1],[1010,430,-1,1],[470,1010,1,-1],[1010,1010,-1,-1]].map(([x,y,a,b],n)=><path key={n} d={`M${x} ${y+b*90}V${y}H${x+a*90}`} fill="none" stroke={C.red} strokeWidth="14"/>)}</svg></div>
  {t>g?<>{[0,1].map(l=><div key={l} style={{position:'absolute',left:150,top:640+l*330,width:780,height:32,background:'#8a5a33',boxShadow:'0 12px 10px #0004'}}/>)}{J.map((n,v)=><Cut key={n} src={n} x={290+(v%3)*250} y={545+Math.floor(v/3)*330} w={225} s={g+.2+v*.09} from="left" seed={v}/>)}{J.map((n,v)=>{const x=290+(v%3)*250+62,y=545+Math.floor(v/3)*330+70;return <Mark key={n} k="linearPath" p={[[[x-34,y],[x-8,y+28],[x+44,y-44]]]} s={at('المخزن')+v*.07} c={C.em} w={13} d={.16} seed={v+1} o={{roughness:1}}/>})}<Cut src="z_help" x={560} y={1210} w={430} s={g+.1} seed={7}/></>:null}
  <Strip y={150} s={t<g?.1:g} size={104} lines={t<g?[['صوّر ',R('الفاتورة')]]:[['والمخزن ',{t:'يترتّب',c:C.em}]]}/></Paper>;
 if(t<p)return <Paper color="#f0d3a1" grid><Cut src="sara" x={270} y={1010} w={650} s={m} from="left" seed={3}/><Cut src="z_chef" x={775} y={1090} w={480} s={q+.15} from="right" seed={4}/>
  {t<r?<Card x={600} y={520} w={680} h={220} s={q} rot={-2} style={{borderRadius:46}}><div style={{...txt(104,900),marginTop:44}}>وش نطبخ؟</div></Card>:<Card x={600} y={540} w={780} h={400} s={r} rot={2} pin><div style={{...txt(76,900),marginTop:44}}>شكشوكة</div><div style={{display:'flex',justifyContent:'center',gap:10}}>{['shallow_pan_of_food','tomato','egg'].map(n=><Img key={n} src={i(n)} style={{width:140}}/>)}</div><div style={txt(44,700,C.em)}>من اللي عندكم ✓</div></Card>}</Paper>;
 return <Paper color="#a9d9c2" grid><Phone src="11_money" x={540} y={830} w={600} s={p}/>{t>k-.1?<><Mark p={[640,560,540,140]} s={k-.1} w={11} seed={2}/><Strip y={1070} s={k+.15} size={92} lines={[['باقي لكم اليوم'],[{t:'200',c:C.em},' ريال']]}/></>:null}<Cut src="z_idea" x={190} y={1150} w={330} s={p+.25} seed={5}/><div style={{position:'absolute',left:70,top:62,...txt(26,500)}}>أرقام للتوضيح</div></Paper>};

export const Family=({at,d})=>{const t=useT(),a=[at('الأب'),at('والأم'),at('والعيال'),at('الجدة')],fl=a[3]+.55;const z=t>fl;
 const pic=<><Cut src="tarek" x={800} y={650} w={560} s={a[0]} from="up" seed={1}/><Cut src="sara" x={290} y={690} w={540} s={a[1]} from="up" seed={2}/><Cut src="teta" x={550} y={830} w={520} s={a[3]} from="up" seed={4}/><Cut src="malak" x={830} y={1040} w={420} s={a[2]} from="up" seed={3}/><Cut src="z_front" x={290} y={1130} w={400} s={0} seed={5}/></>;
 return <Paper color={z?C.sand:'#cfe3a0'} grid={!z}>{z?<div style={{position:'absolute',left:90,top:210,width:900,height:1130,background:'#fffdf6',boxShadow:'0 26px 40px #0005',rotate:'-3deg',scale:lerp(t,fl,fl+.3,1.15,1)}}><div style={{position:'absolute',left:40,top:40,width:820,height:900,background:'#cfe3a0',overflow:'hidden'}}><div style={{position:'absolute',left:-20,top:-170,width:1080,height:1920,transformOrigin:'0 0',scale:.8}}>{pic}</div></div><div style={{position:'absolute',bottom:44,width:'100%',...txt(80,900)}}>على نفس الصفحة</div></div>:<><Rays c1="#cfe3a0" c2="#c0d88a" sp={6}/>{pic}<Strip y={140} s={.1} size={92} lines={[['البيت كله ',{t:'معه',c:C.em}]]}/></>}
 <AbsoluteFill style={{background:'#fff',opacity:t<fl?0:lerp(t,fl,fl+.3,1,0)}}/></Paper>};

export const Cta=({at,d})=>{const t=useT(),z=at('زاد'),h=at('حمله'),q=at('مين')-.1;
 if(t<z)return <Paper color="#c9d98a" grid><Cut src="tarek" x={540} y={840} w={900} s={-1} seed={1}/><Strip y={1140} s={.1} size={96} lines={[['أخيرًا عرفوا'],[{t:'وين يروح',c:C.em}]]}/></Paper>;
 return <Paper color={C.em}><div style={{position:'absolute',left:-80,top:140,rotate:`${t*10}deg`}}><Rosette r={620} n={16} c="#dbe78b44" turn={t*.5}/></div>
  <div style={{position:'absolute',left:540,top:400,transform:`translate(-50%,-50%) scale(${pop(t,z)})`,display:'flex',alignItems:'center',gap:24,direction:'rtl'}}><div style={{width:240,height:240,borderRadius:60,background:'#fcf9f0',display:'grid',placeItems:'center'}}><Img src={i('logo').replace('.png','.svg')} style={{width:210}}/></div><div style={txt(260,900,'#fcf9f0')}>زاد</div></div>
  <div style={{position:'absolute',top:580,width:1080,opacity:lerp(t,z+.35,z+.7,0,1),...txt(58,700,C.lime)}}>تدبير ذكي لبيت هادئ</div>
  <Cut src="z_hero" x={540} y={950} w={600} s={z+.2} seed={2}/>{t>h&&t<q?<Strip y={1250} s={h} size={74} lines={[['حمّله من Google Play']]}/>:null}
  {t>q?<Strip y={1180} s={q} size={78} lines={[['مين ياكل ',R('راتبكم؟')],['اكتبوها في التعليقات']]}/>:null}</Paper>};

const jag=(seed,amp)=>Array.from({length:58},(_,n)=>[((Math.sin(n*12.9898+seed*78.233)*43758.5453)%1)*amp,n*36-60]);
export const Tear=({c=C.lime})=>{const f=useT()*30,x=interpolate(f,[0,11],[1300,-1950]),A=jag(1,46),B=jag(2,46),pth=(o)=>'M'+A.map(([a,y])=>`${(x+o+a).toFixed(1)} ${y}`).join('L')+'L'+[...B].reverse().map(([a,y])=>`${(x+1720-o+a).toFixed(1)} ${y}`).join('L')+'Z';
 return <svg width="1080" height="1920" style={{position:'absolute',filter:'drop-shadow(0 0 16px #0007)'}}><path d={pth(0)} fill="#fffdf6"/><path d={pth(34)} fill={c}/></svg>};
