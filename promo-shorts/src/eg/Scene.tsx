// «الحماة جاية»: خلفية بدقة قليلة (فبتطلع معزولة من غير blur) والشخصيات فوقها بنفس الكاميرا.
import React, {useEffect, useLayoutEffect, useMemo, useState} from 'react';
import * as THREE from 'three';
import {useThree} from '@react-three/fiber';
import {ThreeCanvas} from '@remotion/three';
import {AbsoluteFill, continueRender, delayRender, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {useCairo} from '../3d/HookScene';
import {Soundtrack, type Cue} from '../3d/Soundtrack';
import {mouthOf, type Who as BaseWho} from '../3d/script';
import {bodyFront, Pen, type Outfit} from '../diorama/toon';
import {rigPose} from '../diorama/rig';
import {addPaperEdge, canvasTexture, stickerFromImage} from '../diorama/card';
import {Card} from './Cards';
import {DiningTable, SetView} from './Sets';
import {acting, FPS, line, LINES, SECONDS, SHOTS, shotAt, VOICE, whoOf, wordsOf, type Id, type Spot, type Who} from './story';

const UNIT = 0.00216;
const WIDTH = 900;
const TOP = 160;
const SKIN = '#e3ac80';
const BG_DIV = 3;

const CAST: Record<Id, {o: Outfit; scale: number; seed: number}> = {
  mona: {o: {jacket: '#c4553f', pants: '#3a2430', boots: '#3a2430', dress: '#c4553f', hat: 'hijab', cap: '#2f5d62', skin: SKIN}, scale: 0.96, seed: 6},
  hossam: {o: {jacket: '#4a7fb5', pants: '#3b3f52', boots: '#5a3b2a', hat: 'hair', hair: '#2b1d16', moustache: '#2b1d16', skin: SKIN, build: 'stout'}, scale: 1, seed: 2},
  youssef: {o: {jacket: '#e2a33a', pants: '#3b5b9a', boots: '#f4f1ea', hat: 'hair', hair: '#241a14', skin: SKIN, build: 'kid'}, scale: 1.04, seed: 9},
  hagga: {o: {jacket: '#5a4a7a', pants: '#3a3050', boots: '#3a2a20', dress: '#5a4a7a', hat: 'hijab', cap: '#e8e0d0', glasses: true, skin: SKIN, build: 'stout'}, scale: 0.92, seed: 4},
};

const asBase = (who: Who) => who as unknown as BaseWho;

const Actor = ({id, spot, frame, k, phone, reading, shadows}: {id: Id; spot: Spot; frame: number; k: number; phone: boolean; reading: boolean; shadows: boolean}) => {
  const c = CAST[id];
  const {cv, tex} = useMemo(() => {
    const canvas = document.createElement('canvas');
    canvas.width = WIDTH * k;
    canvas.height = (1000 + TOP) * k;
    return {cv: canvas, tex: canvasTexture(canvas)};
  }, [k]);
  const words = useMemo(() => wordsOf(id), [id]);
  const act = useMemo(() => acting(id), [id]);
  useLayoutEffect(() => {
    const g = cv.getContext('2d')!;
    g.setTransform(1, 0, 0, 1, 0, 0);
    g.clearRect(0, 0, cv.width, cv.height);
    g.setTransform(k, 0, 0, k, ((WIDTH - 600) / 2) * k, TOP * k);
    const hold = phone ? ('ear' as const) : reading ? ('palm' as const) : null;
    const beats = hold ? act.beats.map((b) => ({...b, R: hold})) : act.beats;
    const {fo} = rigPose(frame, c.o, beats, words, act.faces, c.seed);
    bodyFront(new Pen(g), c.o, {...fo, prop: phone ? 'phone' : reading ? 'card' : null, facing: spot[2], seed: c.seed, talk: mouthOf(LINES, VOICE, asBase(id), frame / FPS)});
    g.setTransform(1, 0, 0, 1, 0, 0);
    addPaperEdge(cv, 7 * k);
    tex.needsUpdate = true;
  });
  return (
    <mesh position={[spot[0], (975 + TOP - (1000 + TOP) / 2) * UNIT * c.scale, spot[1]]} scale={c.scale} castShadow={shadows} receiveShadow={shadows}>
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
/** زادو بينط أول ما يدخل لقطة ماكانش في اللي قبلها */
const zadoSince = (t: number) => {
  let i = SHOTS.findIndex((s) => s === shotAt(t).shot);
  while (i > 0 && SHOTS[i - 1].zado) i--;
  return SHOTS[i].from;
};

const Zado = ({t, at, textures}: {t: number; at: [number, number, number]; textures: Record<string, THREE.Texture>}) => {
  const age = t - zadoSince(t);
  const pop = 1 - Math.exp(-7 * age) * Math.cos(13 * age);
  const mouth = mouthOf(LINES, VOICE, 'zado', t);
  const name = t > line('h25').end ? `wave_${Math.floor(t * 4) % 2}` : mouth > 0.1 ? `speaking_${Math.min(3, Math.round(mouth * 3))}` : 'happy_0';
  const breathe = Math.sin(t * 3) * 0.015 + mouth * 0.05;
  const s = at[2];
  return (
    <group position={[at[0], Math.max(0, Math.sin(Math.min(age, 0.45) * 7)) * 0.3, at[1]]} scale={[s * pop * (1 - breathe * 0.6), s * pop * (1 + breathe), 1]}>
      <mesh position={[0, ZADO_SIZE * 0.23, 0]}>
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

const Lights = ({night, shadows}: {night: boolean; shadows: boolean}) => (
  <>
    <hemisphereLight args={[night ? '#cdd6ff' : '#fff4e0', '#8a5a40', night ? 1.15 : 1.35]} />
    <directionalLight position={[3.5, 4.5, 3]} intensity={night ? 1.7 : 2.1} color={night ? '#ffe0b0' : '#ffd7a0'} castShadow={shadows} shadow-mapSize={[1024, 1024]} shadow-camera-left={-4} shadow-camera-right={4} shadow-camera-top={5} shadow-camera-bottom={-3} />
  </>
);

/** تلات كلمات في سطر واحد */
const Words = ({t}: {t: number}) => {
  const current = LINES.find((l) => t >= l.start && t < l.end + 0.18);
  if (!current) return null;
  const step = (current.end - current.start) / current.words.length;
  const spoken = Math.min(current.words.length - 1, Math.floor((t - current.start) / step));
  const first = Math.floor(spoken / 3) * 3;
  return (
    <AbsoluteFill style={{alignItems: 'center', paddingTop: 230}}>
      <div dir="rtl" style={{display: 'flex', gap: 22, whiteSpace: 'nowrap', fontFamily: 'Cairo', fontWeight: 900, fontSize: 68, color: '#fff', background: '#2a1a12cc', borderRadius: 40, padding: '6px 36px'}}>
        {current.words.slice(first, first + 3).map((w, i) => (
          <span key={first + i} style={{color: first + i === spoken ? '#ffd166' : whoOf(current) === 'zado' ? '#9ff0c9' : '#fff'}}>{w}</span>
        ))}
      </div>
    </AbsoluteFill>
  );
};

const cues: Cue[] = [
  ...LINES.map((l): Cue => [`voice/eg/hama/${l.id}.mp3`, l.start, 1]),
  ['audio/buzz.mp3', 0, 0.7],
  ['audio/signature.mp3', line('h05').start - 0.3, 0.6],
  ['audio/tap.mp3', line('h05').end + 0.9, 1],
  ['audio/sizzle.mp3', line('h10').end + 0.2, 0.35],
  ['audio/clink.mp3', line('h14').end + 0.25, 1],
  ['audio/signature.mp3', line('h18').start - 0.3, 0.6],
  ['audio/signature.mp3', line('h25').end + 0.2, 0.7],
];

export const HamaScene = ({preview}: {preview: boolean}) => {
  useCairo();
  const {width, height, fps} = useVideoConfig();
  // كل الحسابات بفريمات 30، حتى لو المعاينة 15
  const frame = Math.round((useCurrentFrame() * FPS) / fps);
  const textures = useZado();
  const t = frame / FPS;
  const {shot, end} = shotAt(t);
  const p = Math.min(1, Math.max(0, (t - shot.from) / (end - shot.from)));
  const [x, z, distance, lookY] = shot.cam;
  const d = distance * (1 - 0.07 * p * p * (3 - 2 * p));
  const position = [x * 0.9, lookY + 0.12 * d, z + d];
  const look = [x, lookY, z];
  const camera = {fov: 31, near: 0.2, far: 60};
  const night = shot.set === 'night';
  const shadows = !preview;
  const table = (shot.set === 'dining' || night) && !shot.noTable;
  return (
    <AbsoluteFill style={{background: '#ead6b2'}}>
      <div style={{position: 'absolute', left: 0, top: 0, width: width / BG_DIV, height: height / BG_DIV, transform: `scale(${BG_DIV})`, transformOrigin: '0 0'}}>
        <ThreeCanvas width={width / BG_DIV} height={height / BG_DIV} shadows={shadows} flat camera={camera}>
          <Aim position={position} look={look} />
          <Lights night={night} shadows={shadows} />
          <SetView name={shot.set} />
        </ThreeCanvas>
      </div>
      {textures ? (
        <AbsoluteFill>
          <ThreeCanvas width={width} height={height} shadows={shadows} flat camera={camera} gl={{alpha: true}}>
            <Aim position={position} look={look} />
            <Lights night={night} shadows={shadows} />
            <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.02, 0]} receiveShadow>
              <planeGeometry args={[10, 10]} />
              <shadowMaterial opacity={0.28} />
            </mesh>
            {(Object.entries(shot.cast) as [Id, Spot][]).map(([id, spot]) => (
              <Actor key={id} id={id} spot={spot} frame={frame} k={preview ? 0.7 : 1.35} phone={shot.phone?.includes(id) ?? false} reading={shot.reading === id} shadows={shadows} />
            ))}
            {table ? <DiningTable food={Object.keys(shot.cast).length > 2} /> : null}
            {shot.zado ? <Zado t={t} at={shot.zado} textures={textures} /> : null}
          </ThreeCanvas>
        </AbsoluteFill>
      ) : null}
      <AbsoluteFill style={{background: 'radial-gradient(ellipse at 50% 52%, transparent 55%, rgba(40,20,20,0.4) 100%)'}} />
      {shot.card ? <Card name={shot.card} age={t - shot.from} /> : null}
      <Words t={t} />
      <Soundtrack cues={cues} lines={LINES} />
    </AbsoluteFill>
  );
};

export {SECONDS, FPS};
