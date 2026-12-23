import React,{useMemo,useState,useEffect} from 'react';
import {AbsoluteFill,staticFile,interpolate,Easing,delayRender,continueRender,useCurrentFrame} from 'remotion';
import {ThreeCanvas} from '@remotion/three';
import {useThree} from '@react-three/fiber';
import * as THREE from 'three';
import {RoomEnvironment} from 'three/examples/jsm/environments/RoomEnvironment.js';
import VO from './vo.json';
const cl={extrapolateLeft:'clamp',extrapolateRight:'clamp'},io=Easing.bezier(.6,0,.2,1);
const L=(t,a,b,x,y,e=io)=>interpolate(t,[a,b],[x,y],{...cl,easing:e});
const word=(id,w,n=0)=>VO.find(l=>l.id===id).words.filter(x=>x.w.replace(/[^\u0621-\u064A]/g,'')===w)[n].s;
const tex=(f)=>{const [t,s]=useState(null),[h]=useState(()=>delayRender('tex '+f));useEffect(()=>{new THREE.TextureLoader().load(staticFile('x/'+f),(x)=>{x.colorSpace=THREE.SRGBColorSpace;x.anisotropy=8;s(x);requestAnimationFrame(()=>continueRender(h))})},[]);return t};
const Env=()=>{const {gl,scene}=useThree();useMemo(()=>{const p=new THREE.PMREMGenerator(gl);scene.environment=p.fromScene(new RoomEnvironment(),.04).texture},[gl,scene]);return null};
const Look=({p,at=[0,0,0]})=>{const {camera}=useThree();camera.position.set(...p);camera.lookAt(...at);camera.updateMatrixWorld();return null};
// ١٠٠ عملة: بتقع، بيطير منها ٨٩، والـ١١ بيترصّوا فوق بعض
export const COINS=VO.find(l=>l.id==='income').dur+.14-word('income','يعني');
const rnd=(n)=>{const x=Math.sin(n*127.1+3.7)*43758.5453;return x-Math.floor(x)};
export const Coins=()=>{const t=useCurrentFrame()/30,o=word('income','يعني'),out=word('income','يبقى')-o-.05,st=word('income','حدعش')-o;
 const geo=useMemo(()=>new THREE.CylinderGeometry(.42,.42,.1,56),[]),rim=useMemo(()=>new THREE.TorusGeometry(.36,.025,10,56),[]);
 const mat=useMemo(()=>new THREE.MeshStandardMaterial({color:'#e8ab2e',metalness:1,roughness:.26,envMapIntensity:1.35}),[]);
 const keep=useMemo(()=>[44,45,54,55,43,46,53,56,34,35,64],[]);let m=-1;
 return <AbsoluteFill style={{background:'#d8caa6'}}><ThreeCanvas width={1080} height={1920} shadows={{type:THREE.PCFShadowMap}} camera={{fov:34}} gl={{antialias:true}} style={{position:'absolute'}}>
  <Env/><Look p={[L(t,out,st+.2,0,2.6),L(t,out,st+.2,24.5,3.6),L(t,out,st+.2,13.5,8.4)]} at={[0,L(t,out,st+.2,0,-.15),L(t,out,st+.2,1.1,1.4)]}/>
  <directionalLight position={[-6,14,5]} intensity={1.9} castShadow shadow-mapSize={[2048,2048]} shadow-camera-left={-9} shadow-camera-right={9} shadow-camera-top={9} shadow-camera-bottom={-9} shadow-radius={5}/><ambientLight intensity={.22}/>
  <mesh rotation={[-Math.PI/2,0,0]} position={[0,-.05,0]} receiveShadow><planeGeometry args={[80,80]}/><meshStandardMaterial color="#cdb98a" roughness={1} envMapIntensity={.12}/></mesh>
  {Array.from({length:100},(_,n)=>{const gx=(n%10-4.5)*.98,gz=(Math.floor(n/10)-4.5)*.98,k=keep.indexOf(n),d=rnd(n)*.32;let y=L(t,d,d+.3,9+rnd(n+9)*4,0,Easing.in(Easing.quad)),x=gx,z=gz,a=L(t,d,d+.3,3+rnd(n)*4,0,Easing.linear),b=0;const hop=Math.max(0,Math.sin(Math.min(1,Math.max(0,(t-d-.3)/.16))*Math.PI))*.22;y+=hop;
   if(k<0){const g=Math.max(0,t-out-rnd(n+31)*.28);if(g>0){const an=Math.atan2(gz,gx)+(rnd(n+5)-.5),v=9+rnd(n+7)*9;x+=Math.cos(an)*v*g;z+=Math.sin(an)*v*g;y+=(8+rnd(n+3)*9)*g-13*g*g;a=g*(6+rnd(n)*9);b=g*(4+rnd(n+2)*8)}if(g>1.3)return null}
   else{const g=L(t,out+.12+k*.035,st+.02+k*.03,0,1);x=gx*(1-g);z=gz*(1-g)+g*1.4;y+=g*k*.112+Math.sin(g*Math.PI)*2.4;a=g*Math.PI*2;b=(rnd(n)-.5)*.5*g}
   return <group key={n} position={[x,y,z]} rotation={[a,b,k<0?a*.6:0]}><mesh geometry={geo} material={mat} castShadow receiveShadow/><mesh geometry={rim} material={mat} position={[0,.05,0]} rotation={[Math.PI/2,0,0]}/></group>})}
 </ThreeCanvas></AbsoluteFill>};
// الأرض بالليل (Black Marble 2016، ناسا). zoom: بنبعد من فوق الجزيرة العربية
const Globe=({t,lon,lat,dist})=>{const m=tex('night.jpg');const {camera}=useThree();const a=THREE.MathUtils.degToRad(lon),b=THREE.MathUtils.degToRad(lat);camera.position.set(Math.cos(b)*Math.cos(a)*dist,Math.sin(b)*dist,-Math.cos(b)*Math.sin(a)*dist);camera.lookAt(0,0,0);camera.updateMatrixWorld();
 const at=useMemo(()=>new THREE.ShaderMaterial({transparent:true,side:THREE.BackSide,blending:THREE.AdditiveBlending,depthWrite:false,vertexShader:'varying vec3 n,v;void main(){n=normalize(normalMatrix*normal);v=normalize((modelViewMatrix*vec4(position,1.)).xyz);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',fragmentShader:'varying vec3 n,v;void main(){float f=pow(clamp(1.-abs(dot(n,v))*1.9,0.,1.),0.0)*pow(clamp(dot(n,v),0.,1.),3.2);gl_FragColor=vec4(vec3(.32,.78,1.)*f*2.6,f);}'}),[]);
 const sm=useMemo(()=>m?new THREE.ShaderMaterial({uniforms:{m:{value:m}},vertexShader:'varying vec2 u;varying vec3 n,v;void main(){u=uv;n=normalize(normalMatrix*normal);v=normalize(-(modelViewMatrix*vec4(position,1.)).xyz);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',fragmentShader:'uniform sampler2D m;varying vec2 u;varying vec3 n,v;void main(){vec3 a=texture2D(m,u).rgb;float l=max(0.,a.r-.055);vec3 c=a*vec3(.7,1.15,1.5)*1.1+vec3(1.,.70,.32)*pow(l*1.5,1.2)*2.0;float r=pow(1.-max(0.,dot(n,v)),2.6);c+=vec3(.22,.6,.9)*r*.75;gl_FragColor=vec4(pow(c,vec3(.8)),1.);}'}):null,[m]);
 return <>{sm?<mesh material={sm}><sphereGeometry args={[1,128,96]}/></mesh>:null}<mesh material={at} scale={1.16}><sphereGeometry args={[1,96,64]}/></mesh></>};
const Stars=()=>{const g=useMemo(()=>{const p=new Float32Array(2700);for(let i=0;i<900;i++){const a=rnd(i)*6.283,z=rnd(i+1000)*2-1,r=40;p.set([Math.cos(a)*Math.sqrt(1-z*z)*r,z*r,Math.sin(a)*Math.sqrt(1-z*z)*r],i*3)}const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.BufferAttribute(p,3));return g},[]);return <points geometry={g}><pointsMaterial color="#cfe8ff" size={.09} sizeAttenuation transparent opacity={.75}/></points>};
export const Earth=({mode='out',dur=1.4})=>{const t=useCurrentFrame()/30,q=t/dur;const c=mode==='out'?{lon:L(q,0,1,45,42),lat:L(q,0,1,24,21),dist:L(q,0,1,1.5,4.6,Easing.bezier(.5,0,.1,1))}:{lon:40-q*95,lat:20,dist:4.25-q*.25};
 return <AbsoluteFill style={{background:'#030a0e'}}><ThreeCanvas width={1080} height={1920} camera={{fov:38,near:.05,far:100}} gl={{antialias:true}}><Stars/><Globe t={t} {...c}/></ThreeCanvas></AbsoluteFill>};
