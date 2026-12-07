// صورة اعتماد ستايل الديوراما: عيلة أبو فهد وزادو في المجلس.
import React, {useEffect, useMemo, useState} from 'react';
import * as THREE from 'three';
import {useThree} from '@react-three/fiber';
import {ThreeCanvas} from '@remotion/three';
import {AbsoluteFill, continueRender, delayRender, staticFile, useVideoConfig} from 'remotion';
import {bodyFront, Pen, type FrontOpts, type Outfit} from './toon';
import {paperTexture} from './card';

const UNIT = 0.00216; // متر لكل وحدة رسم
const K = 1.5;
const TOP = 160;
const SKIN = '#e9b98f';

const WHITE_THOBE = {jacket: '#f3efe6', pants: '#d9d3c6', boots: '#7a5233', jarik: '#f3efe6', jarikPlain: true, belt: null, skin: SKIN};

type Member = {o: Outfit; opts: FrontOpts; at: [number, number]; scale?: number};

const FAMILY: Member[] = [
  // الجدة
  {o: {jacket: '#3f6b57', pants: '#2f3a34', boots: '#3a2a20', dress: '#3f6b57', hat: 'hijab', cap: '#e8e0d0', glasses: true, skin: SKIN},
    opts: {mode: 'stand', expr: 'relief', facing: 1, seed: 4}, at: [-1.02, -0.75], scale: 0.92},
  // أبو فهد
  {o: {...WHITE_THOBE, hat: 'shemagh', cap: '#f3efe6', bigBeard: undefined, moustache: '#2b1d16', build: 'stout'},
    opts: {mode: 'stand', expr: 'nervous', arm: 'shrug', seed: 2}, at: [0, -0.95]},
  // أم فهد
  {o: {jacket: '#8a3d5c', pants: '#3a2430', boots: '#3a2430', dress: '#8a3d5c', hat: 'hijab', cap: '#5b2742', skin: SKIN},
    opts: {mode: 'stand', expr: 'skeptic', arm: 'hips', facing: -1, seed: 6}, at: [1.04, -0.7], scale: 0.96},
  // فهد
  {o: {...WHITE_THOBE, hat: 'hair', hair: '#2b1d16', build: 'kid'},
    opts: {mode: 'stand', expr: 'grin', arm: 'up', facing: 1, seed: 9}, at: [-0.82, 0.75], scale: 0.84},
  // لولو
  {o: {jacket: '#f0b429', pants: '#c98a1c', boots: '#8a3d2c', dress: '#f0b429', hat: 'hair', hair: '#2b1d16', hairdo: 'bun', build: 'kid', skin: SKIN},
    opts: {mode: 'stand', expr: 'laugh', wave: 0.4, facing: -1, seed: 11}, at: [0.86, 0.9], scale: 0.78},
];

const drawMember = (m: Member) => {
  const cv = document.createElement('canvas');
  cv.width = 600 * K;
  cv.height = (1000 + TOP) * K;
  const g = cv.getContext('2d')!;
  g.setTransform(K, 0, 0, K, 0, TOP * K);
  bodyFront(new Pen(g), m.o, m.opts);
  g.setTransform(1, 0, 0, 1, 0, 0);
  return paperTexture(cv, 7 * K);
};

const Cutout = ({m}: {m: Member}) => {
  const map = useMemo(() => drawMember(m), [m]);
  const h = (1000 + TOP) * UNIT;
  const s = m.scale ?? 1;
  return (
    <mesh position={[m.at[0], (975 + TOP - (1000 + TOP) / 2) * UNIT * s, m.at[1]]} scale={s} castShadow receiveShadow>
      <planeGeometry args={[600 * UNIT, h]} />
      <meshLambertMaterial map={map} emissive="#ffffff" emissiveMap={map} emissiveIntensity={0.32} alphaTest={0.5} side={THREE.DoubleSide} />
    </mesh>
  );
};

const useZado = () => {
  const [tex, setTex] = useState<THREE.Texture | null>(null);
  const [handle] = useState(() => delayRender('zado'));
  useEffect(() => {
    const img = new Image();
    img.onload = () => {
      const cv = document.createElement('canvas');
      cv.width = img.width;
      cv.height = img.height;
      cv.getContext('2d')!.drawImage(img, 0, 0);
      setTex(paperTexture(cv, 6));
    };
    img.src = staticFile('assets/zado/wave_1.png');
  }, []);
  useEffect(() => {
    if (tex) continueRender(handle);
  }, [tex, handle]);
  return tex;
};

const Box = ({at, size, color}: {at: [number, number, number]; size: [number, number, number]; color: string}) => (
  <mesh position={at} castShadow receiveShadow>
    <boxGeometry args={size} />
    <meshStandardMaterial color={color} roughness={0.85} />
  </mesh>
);

/** مخدة أسطوانية */
const Roll = ({x, color}: {x: number; color: string}) => (
  <mesh position={[x, 0.72, -1.55]} rotation={[0, 0, Math.PI / 2]} castShadow receiveShadow>
    <cylinderGeometry args={[0.17, 0.17, 0.55, 28]} />
    <meshStandardMaterial color={color} roughness={0.9} />
  </mesh>
);

const Majlis = () => (
  <group>
    <mesh rotation={[-Math.PI / 2, 0, 0]} receiveShadow>
      <planeGeometry args={[12, 12]} />
      <meshStandardMaterial color="#b9855a" roughness={0.9} />
    </mesh>
    {/* السجادة */}
    {[['#7c2430', 3.4, 2.9], ['#e3c290', 3.1, 2.6], ['#8f2f38', 2.95, 2.45]].map(([c, w, d], i) => (
      <mesh key={i} rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.02 + i * 0.012, 0.15]} receiveShadow>
        <planeGeometry args={[w as number, d as number]} />
        <meshStandardMaterial color={c as string} roughness={1} />
      </mesh>
    ))}
    <Box at={[0, 2.5, -2.2]} size={[10, 5, 0.2]} color="#e9d3ad" />
    {/* شباك بقوس وسما العصر */}
    <group position={[0, 2.55, -2.08]}>
      <mesh><planeGeometry args={[1.5, 1.3]} /><meshBasicMaterial color="#f6b26b" /></mesh>
      <mesh position={[0, 0.65, 0]}><circleGeometry args={[0.75, 40, 0, Math.PI]} /><meshBasicMaterial color="#f6b26b" /></mesh>
      <mesh position={[0.3, 0.55, 0.01]}><circleGeometry args={[0.2, 40]} /><meshBasicMaterial color="#fff1c4" /></mesh>
      <Box at={[0, -0.7, 0.05]} size={[1.7, 0.1, 0.12]} color="#8a5a36" />
      <Box at={[0, 0.2, 0.05]} size={[0.07, 1.75, 0.06]} color="#8a5a36" />
      <Box at={[-0.78, 0, 0.05]} size={[0.09, 1.35, 0.1]} color="#8a5a36" />
      <Box at={[0.78, 0, 0.05]} size={[0.09, 1.35, 0.1]} color="#8a5a36" />
      <mesh position={[0, 0.65, 0.04]}><torusGeometry args={[0.78, 0.05, 12, 48, Math.PI]} /><meshStandardMaterial color="#8a5a36" /></mesh>
    </group>
    {/* كنب أرضي بنقشة سدو */}
    <Box at={[0, 0.28, -1.72]} size={[3.8, 0.55, 0.75]} color="#8f2733" />
    <Box at={[0, 0.95, -2.0]} size={[3.8, 0.8, 0.2]} color="#7a1f2b" />
    {Array.from({length: 19}, (_, i) => (
      <group key={i} position={[-1.8 + i * 0.2, 0.28, -1.33]} rotation={[0, 0, Math.PI / 4]}>
        <Box at={[0, 0, 0]} size={[0.1, 0.1, 0.02]} color={i % 2 ? '#f1e3c6' : '#1f1a1c'} />
      </group>
    ))}
    <Roll x={-1.35} color="#c9a15a" />
    <Roll x={1.35} color="#c9a15a" />
    {/* الطاولة والدلة والفناجيل */}
    <Box at={[-0.02, 0.1, 1.75]} size={[1.15, 0.2, 0.5]} color="#6e4326" />
    <group position={[-0.3, 0.2, 1.75]}>
      <mesh position={[0, 0.14, 0]} castShadow><cylinderGeometry args={[0.06, 0.13, 0.28, 24]} /><meshStandardMaterial color="#d8a53a" metalness={0.55} roughness={0.35} /></mesh>
      <mesh position={[0, 0.34, 0]} castShadow><coneGeometry args={[0.08, 0.13, 24]} /><meshStandardMaterial color="#d8a53a" metalness={0.55} roughness={0.35} /></mesh>
      <mesh position={[0.13, 0.2, 0]} rotation={[0, 0, -1]} castShadow><coneGeometry args={[0.035, 0.22, 12]} /><meshStandardMaterial color="#d8a53a" metalness={0.55} roughness={0.35} /></mesh>
    </group>
    {[0.05, 0.22, 0.39].map((x) => (
      <mesh key={x} position={[x, 0.25, 1.78]} castShadow><cylinderGeometry args={[0.055, 0.035, 0.09, 20]} /><meshStandardMaterial color="#fbf6ea" /></mesh>
    ))}
    {/* نخلة صغيرة */}
    <group position={[-1.55, 0, -0.9]}>
      <mesh position={[0, 0.2, 0]} castShadow><cylinderGeometry args={[0.2, 0.15, 0.4, 28]} /><meshStandardMaterial color="#c66f48" /></mesh>
      {Array.from({length: 9}, (_, i) => (
        <mesh key={i} position={[Math.cos(i * 2.4) * 0.17, 0.62 + (i % 3) * 0.14, Math.sin(i * 2.4) * 0.12]} rotation={[Math.sin(i * 2.4) * 0.7, 0, -Math.cos(i * 2.4) * 0.8]} scale={[0.35, 1.3, 0.12]} castShadow>
          <sphereGeometry args={[0.23, 20, 14]} />
          <meshStandardMaterial color={i % 2 ? '#4f8f5c' : '#69a96f'} />
        </mesh>
      ))}
    </group>
  </group>
);

const Aim = () => {
  const camera = useThree((s) => s.camera);
  camera.position.set(0, 3.15, 9.2);
  camera.lookAt(0, 1.12, 0);
  return null;
};

export const FamilyFrame = () => {
  const {width, height} = useVideoConfig();
  const zado = useZado();
  return (
    <AbsoluteFill style={{background: '#e9d3ad'}}>
      {zado ? (
        <ThreeCanvas width={width} height={height} shadows flat camera={{fov: 31, near: 0.2, far: 50}}>
          <Aim />
          <hemisphereLight args={['#fff4e0', '#8a5a40', 1.35]} />
          <directionalLight position={[3.5, 4.5, 3]} intensity={2.1} color="#ffd7a0" castShadow shadow-mapSize={[2048, 2048]} shadow-camera-left={-4} shadow-camera-right={4} shadow-camera-top={4} shadow-camera-bottom={-4} />
          <Majlis />
          {FAMILY.map((m, i) => <Cutout key={i} m={m} />)}
          <mesh position={[0.03, 0.42, 1.1]} castShadow>
            <planeGeometry args={[1.75, 1.75]} />
            <meshBasicMaterial map={zado} alphaTest={0.5} toneMapped={false} side={THREE.DoubleSide} />
          </mesh>
        </ThreeCanvas>
      ) : null}
      {/* دفا العصر وتغميق الأطراف، بيدي إحساس المجسّم */}
      <AbsoluteFill style={{background: 'radial-gradient(ellipse at 50% 48%, transparent 52%, rgba(60,25,10,0.45) 100%)'}} />
    </AbsoluteFill>
  );
};
