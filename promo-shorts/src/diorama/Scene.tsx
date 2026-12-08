// المشهد المتحرك: طبقة خلفية (معزولة شوية) وطبقة الشخصيات فوقها بنفس الكاميرا.
import React, {useEffect, useLayoutEffect, useMemo, useState} from 'react';
import * as THREE from 'three';
import {useThree} from '@react-three/fiber';
import {ThreeCanvas} from '@remotion/three';
import {AbsoluteFill, continueRender, delayRender, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {useCairo} from '../3d/HookScene';
import {Soundtrack} from '../3d/Soundtrack';
import {mouthOf} from '../3d/script';
import {bodyFront, Pen, type Outfit} from './toon';
import {rigPose} from './rig';
import {addPaperEdge, canvasTexture, stickerFromImage} from './card';
import {CoffeeTable, Majlis} from './Majlis';
import {ACTING, FPS, LINES, SHOTS, VOICE, wordsOf, ZADO_IN} from './scene';

const UNIT = 0.00216;
const K = 1.35;
const WIDTH = 900; // أعرض من الرسمة (600) عشان الإيدين ماتتقصش
const TOP = 160;
const SKIN = '#e9b98f';

type Id = 'sara' | 'dad' | 'teta';
const CAST: Record<Id, {o: Outfit; at: [number, number]; scale: number; seed: number; facing: -1 | 0 | 1}> = {
  teta: {o: {jacket: '#3f6b57', pants: '#2f3a34', boots: '#3a2a20', dress: '#3f6b57', hat: 'hijab', cap: '#e8e0d0', glasses: true, skin: SKIN}, at: [-1.05, -0.75], scale: 0.92, seed: 4, facing: 1},
  dad: {o: {jacket: '#f3efe6', pants: '#d9d3c6', boots: '#7a5233', jarik: '#f3efe6', jarikPlain: true, belt: null, skin: SKIN, hat: 'shemagh', cap: '#f3efe6', moustache: '#2b1d16', build: 'stout'}, at: [0, -0.95], scale: 1, seed: 2, facing: 0},
  sara: {o: {jacket: '#8a3d5c', pants: '#3a2430', boots: '#3a2430', dress: '#8a3d5c', hat: 'hijab', cap: '#5b2742', skin: SKIN}, at: [1.05, -0.7], scale: 0.96, seed: 6, facing: -1},
};

const Actor = ({id, frame}: {id: Id; frame: number}) => {
  const c = CAST[id];
  const {cv, tex} = useMemo(() => {
    const canvas = document.createElement('canvas');
    canvas.width = WIDTH * K;
    canvas.height = (1000 + TOP) * K;
    return {cv: canvas, tex: canvasTexture(canvas)};
  }, []);
  const words = useMemo(() => wordsOf(id), [id]);
  useLayoutEffect(() => {
    const g = cv.getContext('2d')!;
    g.setTransform(1, 0, 0, 1, 0, 0);
    g.clearRect(0, 0, cv.width, cv.height);
    g.setTransform(K, 0, 0, K, ((WIDTH - 600) / 2) * K, TOP * K);
    const {fo} = rigPose(frame, c.o, ACTING[id].beats, words, ACTING[id].faces, c.seed);
    bodyFront(new Pen(g), c.o, {...fo, facing: c.facing, seed: c.seed, talk: mouthOf(LINES, VOICE, id, frame / FPS)});
    g.setTransform(1, 0, 0, 1, 0, 0);
    addPaperEdge(cv, 7 * K);
    tex.needsUpdate = true;
  }, [frame, c, cv, tex, id, words]);
  return (
    <mesh position={[c.at[0], (975 + TOP - (1000 + TOP) / 2) * UNIT * c.scale, c.at[1]]} scale={c.scale} castShadow receiveShadow>
      <planeGeometry args={[WIDTH * UNIT, (1000 + TOP) * UNIT]} />
      <meshLambertMaterial map={tex} emissive="#ffffff" emissiveMap={tex} emissiveIntensity={0.34} alphaTest={0.5} side={THREE.DoubleSide} />
    </mesh>
  );
};

const FACES = ['speaking_0', 'speaking_1', 'speaking_2', 'speaking_3', 'happy_0', 'wave_0', 'wave_1'];

const useZado = () => {
  const [textures, setTextures] = useState<Record<string, THREE.Texture> | null>(null);
  const [handle] = useState(() => delayRender('zado'));
  useEffect(() => {
    Promise.all(
      FACES.map(
        (name) =>
          new Promise<[string, THREE.Texture]>((resolve, reject) => {
            const img = new Image();
            img.onload = () => resolve([name, stickerFromImage(img)]);
            img.onerror = reject;
            img.src = staticFile(`assets/zado/${name}.png`);
          }),
      ),
    ).then((entries) => setTextures(Object.fromEntries(entries)));
  }, []);
  useEffect(() => {
    if (textures) continueRender(handle);
  }, [textures, handle]);
  return textures;
};

const ZADO_SIZE = 1.75;

const Zado = ({t, textures}: {t: number; textures: Record<string, THREE.Texture>}) => {
  const age = t - ZADO_IN;
  if (age < 0) return null;
  const pop = 1 - Math.exp(-7 * age) * Math.cos(13 * age); // دخول بنطّة
  const mouth = mouthOf(LINES, VOICE, 'zado', t);
  const end = LINES[LINES.length - 1].end;
  const name = t > end ? `wave_${Math.floor(t * 4) % 2}` : mouth > 0.1 ? `speaking_${Math.min(3, Math.round(mouth * 3))}` : 'happy_0';
  const breathe = Math.sin(t * 3) * 0.015 + mouth * 0.05;
  return (
    <group position={[0.38, Math.max(0, Math.sin(Math.min(age, 0.45) * 7)) * 0.3, 0.75]} scale={[pop * (1 - breathe * 0.6), pop * (1 + breathe), 1]}>
      <mesh position={[0, ZADO_SIZE * 0.23, 0]} castShadow>
        <planeGeometry args={[ZADO_SIZE, ZADO_SIZE]} />
        <meshBasicMaterial map={textures[name]} alphaTest={0.5} toneMapped={false} side={THREE.DoubleSide} />
      </mesh>
    </group>
  );
};

const Aim = ({position, look}: {position: number[]; look: number[]}) => {
  const camera = useThree((s) => s.camera);
  camera.position.set(position[0], position[1], position[2]);
  camera.lookAt(look[0], look[1], look[2]);
  return null;
};

const Lights = () => (
  <>
    <hemisphereLight args={['#fff4e0', '#8a5a40', 1.35]} />
    <directionalLight position={[3.5, 4.5, 3]} intensity={2.1} color="#ffd7a0" castShadow shadow-mapSize={[2048, 2048]} shadow-camera-left={-4} shadow-camera-right={4} shadow-camera-top={5} shadow-camera-bottom={-3} />
  </>
);

/** تلات كلمات في سطر واحد */
const Words = ({t}: {t: number}) => {
  const line = LINES.find((l) => t >= l.start && t < l.end + 0.2);
  if (!line) return null;
  const step = (line.end - line.start) / line.words.length;
  const spoken = Math.min(line.words.length - 1, Math.floor((t - line.start) / step));
  const first = Math.floor(spoken / 3) * 3;
  return (
    <AbsoluteFill style={{alignItems: 'center', paddingTop: 250}}>
      <div dir="rtl" style={{display: 'flex', gap: 24, whiteSpace: 'nowrap', fontFamily: 'Cairo', fontWeight: 900, fontSize: 76, color: '#fff', background: '#2a1a12cc', borderRadius: 40, padding: '6px 40px'}}>
        {line.words.slice(first, first + 3).map((w, i) => (
          <span key={first + i} style={{color: first + i === spoken ? '#ffd166' : '#fff'}}>{w}</span>
        ))}
      </div>
    </AbsoluteFill>
  );
};

export const DioramaScene = () => {
  useCairo();
  const frame = useCurrentFrame();
  const {width, height} = useVideoConfig();
  const textures = useZado();
  const t = frame / FPS;
  const shot = SHOTS.find((s) => t >= s[0] && t < s[1]) ?? SHOTS[SHOTS.length - 1];
  const p = Math.min(1, Math.max(0, (t - shot[0]) / (shot[1] - shot[0])));
  const e = p * p * (3 - 2 * p);
  const position = shot[2].map((v, i) => v + (shot[3][i] - v) * e);
  const camera = {fov: 31, near: 0.2, far: 60};
  return (
    <AbsoluteFill style={{background: '#ead6b2'}}>
      <AbsoluteFill style={{filter: `blur(${shot[5]}px)`, transform: 'scale(1.02)'}}>
        <ThreeCanvas width={width} height={height} shadows flat camera={camera}>
          <Aim position={position} look={shot[4]} />
          <Lights />
          <Majlis />
        </ThreeCanvas>
      </AbsoluteFill>
      {textures ? (
        <AbsoluteFill>
          <ThreeCanvas width={width} height={height} shadows flat camera={camera} gl={{alpha: true}}>
            <Aim position={position} look={shot[4]} />
            <Lights />
            {/* أرضية شفافة بتستقبل الضل بس */}
            <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.06, 0]} receiveShadow>
              <planeGeometry args={[10, 10]} />
              <shadowMaterial opacity={0.28} />
            </mesh>
            {(Object.keys(CAST) as Id[]).map((id) => <Actor key={id} id={id} frame={frame} />)}
            <CoffeeTable />
            <Zado t={t} textures={textures} />
          </ThreeCanvas>
        </AbsoluteFill>
      ) : null}
      <AbsoluteFill style={{background: 'radial-gradient(ellipse at 50% 52%, transparent 55%, rgba(60,25,10,0.4) 100%)'}} />
      <Words t={t} />
      <Soundtrack cues={LINES.map((l) => [`voice/sa/diorama/${l.id}.mp3`, l.start, 1])} lines={LINES} />
    </AbsoluteFill>
  );
};
