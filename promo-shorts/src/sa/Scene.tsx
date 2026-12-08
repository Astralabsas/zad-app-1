// «المكيّف في أغسطس»: خلفية بدقة قليلة (فبتطلع معزولة من غير blur) والشخصيات فوقها بنفس الكاميرا.
import React, {useEffect, useLayoutEffect, useMemo, useState} from 'react';
import * as THREE from 'three';
import {useThree} from '@react-three/fiber';
import {ThreeCanvas} from '@remotion/three';
import {AbsoluteFill, continueRender, delayRender, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {useCairo} from '../3d/HookScene';
import {Soundtrack, type Cue} from '../3d/Soundtrack';
import {mouthOf, type Who as BaseWho} from '../3d/script';
import {bodyFront, frontRig, Pen, type Outfit} from '../diorama/toon';
import {rigPose} from '../diorama/rig';
import {addPaperEdge, canvasTexture, stickerFromImage} from '../diorama/card';
import {Card} from './Cards';
import {AC_Y, CoffeeTable, Ladder, SetView, Toolbox} from './Sets';
import {fan, flyingCloth, GhutraPen, notebook} from './props';
import {AC_ON, acting, ARRIVE, FIX, FPS, line, LINES, SECONDS, SHOTS, shotAt, VOICE, whoOf, wordsOf, type Id, type Shot, type Spot, type Who} from './story';

const UNIT = 0.00216;
const WIDTH = 900;
const TOP = 160;
const SKIN = '#e9b98f';
const BG_DIV = 3;

const THOBE = {boots: '#7a5233', belt: null, jarikPlain: true, skin: SKIN};
const CAST: Record<Id, {o: Outfit; scale: number; seed: number}> = {
  dad: {o: {...THOBE, jacket: '#f3efe6', pants: '#d9d3c6', jarik: '#f3efe6', hat: 'shemagh', cap: '#f3efe6', moustache: '#2b1d16', build: 'stout'}, scale: 1, seed: 2},
  mom: {o: {jacket: '#8a3d5c', pants: '#3a2430', boots: '#3a2430', dress: '#8a3d5c', hat: 'hijab', cap: '#5b2742', skin: SKIN}, scale: 0.96, seed: 6},
  teta: {o: {jacket: '#3f6b57', pants: '#2f3a34', boots: '#3a2a20', dress: '#3f6b57', hat: 'hijab', cap: '#e8e0d0', glasses: true, skin: SKIN, build: 'stout'}, scale: 0.92, seed: 4},
  lulu: {o: {jacket: '#f0b429', pants: '#8a5a1e', boots: '#c0453a', dress: '#f0b429', hat: 'hair', hair: '#2b1d16', hairdo: 'bun', skin: SKIN, build: 'kid'}, scale: 1.02, seed: 9},
  mishal: {o: {...THOBE, jacket: '#b9ab8e', pants: '#a3977d', jarik: '#b9ab8e', hat: 'shemagh', moustache: '#8d8880', beard: '#8d8880'}, scale: 0.98, seed: 12},
  fanni: {o: {jacket: '#2f6a8a', pants: '#2f3a52', boots: '#3a2a20', hat: 'cap', cap: '#e2653c', moustache: '#2b1d16', skin: '#cf9a6e'}, scale: 0.96, seed: 5},
};

const asBase = (who: Who) => who as unknown as BaseWho;

type ActorProps = {id: Id; spot: Spot; lift: number; frame: number; k: number; fanned: boolean; book?: Shot['notebook']; wind: boolean; shadows: boolean};

const Actor = ({id, spot, lift, frame, k, fanned, book, wind, shadows}: ActorProps) => {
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
    // اللي ماسك حاجة إيده ثابتة عليها
    const beats = book ? act.beats.map((b) => ({...b, R: 'palm' as const, L: 'palm' as const})) : fanned ? act.beats.map((b) => ({...b, R: 'palm' as const})) : act.beats;
    const {fo} = rigPose(frame, c.o, beats, words, act.faces, c.seed);
    const pen = id === 'mishal' ? new GhutraPen(g) : new Pen(g);
    bodyFront(pen, c.o, {...fo, facing: spot[2], seed: c.seed, talk: mouthOf(LINES, VOICE, asBase(id), frame / FPS)});
    if (book) notebook(g, fo.handR!, fo.handL!, book, frame);
    if (fanned) fan(g, fo.handR!, frame);
    if (wind) {
      const r = frontRig(c.o, c.seed);
      flyingCloth(g, [300 + (fo.hipX ?? 0), r.chin - r.HH / 2 + (fo.sink ?? 0)], r.W / 2, frame);
    }
    g.setTransform(1, 0, 0, 1, 0, 0);
    addPaperEdge(cv, 7 * k);
    tex.needsUpdate = true;
  });
  return (
    <mesh position={[spot[0], lift + (975 + TOP - (1000 + TOP) / 2) * UNIT * c.scale, spot[1]]} scale={c.scale} castShadow={shadows} receiveShadow={shadows}>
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

const Zado = ({t, at, hop, textures}: {t: number; at: [number, number, number]; hop: boolean; textures: Record<string, THREE.Texture>}) => {
  const age = t - zadoSince(t);
  const pop = 1 - Math.exp(-7 * age) * Math.cos(13 * age);
  const mouth = mouthOf(LINES, VOICE, 'zado', t);
  const name = t > line('a20').end ? `wave_${Math.floor(t * 4) % 2}` : mouth > 0.1 ? `speaking_${Math.min(3, Math.round(mouth * 3))}` : 'happy_0';
  const breathe = Math.sin(t * 3) * 0.015 + mouth * 0.05;
  const s = at[2];
  // النطة من على المكيّف: من فوقه للأرض في قوس
  const p = hop ? Math.min(1, Math.max(0, (age - 0.35) / 0.55)) : 1;
  const y = hop ? (1 - p) * (AC_Y + 0.05) + Math.sin(p * Math.PI) * 0.35 : Math.max(0, Math.sin(Math.min(age, 0.45) * 7)) * 0.3;
  const z = hop ? -1.7 + (at[1] + 1.7) * p : at[1];
  const size = hop ? s * (0.8 + 0.2 * p) : s * pop;
  return (
    <group position={[at[0], y, z]} scale={[size * (1 - breathe * 0.6), size * (1 + breathe), 1]}>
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

/** قبل الإصلاح النور برتقالي حار، وبعده أبرد */
const Lights = ({cool, shadows}: {cool: boolean; shadows: boolean}) => (
  <>
    <hemisphereLight args={[cool ? '#eef6ff' : '#fff0d6', '#8a5a40', 1.35]} />
    <directionalLight position={[3.5, 4.5, 3]} intensity={cool ? 1.8 : 2.2} color={cool ? '#e6f1ff' : '#ffc888'} castShadow={shadows} shadow-mapSize={[1024, 1024]} shadow-camera-left={-4} shadow-camera-right={4} shadow-camera-top={5} shadow-camera-bottom={-3} />
  </>
);

/** المكيّف فوق: اللقطة القريبة في المجلس كلامها تحت، ولقطة الكارت كلامها فوق المكيّف خالص */
const wordsTop = (s: Shot) => {
  if (s.card) return 20;
  return s.set === 'majlis' && !s.zado && Object.keys(s.cast).length === 1 ? 1500 : 230;
};

/** تلات كلمات في سطر واحد */
const Words = ({t, top}: {t: number; top: number}) => {
  const current = LINES.find((l) => t >= l.start && t < l.end + 0.18);
  if (!current) return null;
  const step = (current.end - current.start) / current.words.length;
  const spoken = Math.min(current.words.length - 1, Math.floor((t - current.start) / step));
  const first = Math.floor(spoken / 3) * 3;
  return (
    <AbsoluteFill style={{alignItems: 'center', paddingTop: top}}>
      <div dir="rtl" style={{display: 'flex', gap: 22, whiteSpace: 'nowrap', fontFamily: 'Cairo', fontWeight: 900, fontSize: 68, color: '#fff', background: '#2a1a12cc', borderRadius: 40, padding: '6px 36px'}}>
        {current.words.slice(first, first + 3).map((w, i) => (
          <span key={first + i} style={{color: first + i === spoken ? '#ffd166' : whoOf(current) === 'zado' ? '#9ff0c9' : '#fff'}}>{w}</span>
        ))}
      </div>
    </AbsoluteFill>
  );
};

const cues: Cue[] = [
  ...LINES.map((l): Cue => [`voice/sa/ac/${l.id}.mp3`, l.start, 1]),
  ['audio/signature.mp3', line('a08').start - 0.3, 0.6],
  ['audio/tap.mp3', ARRIVE + 0.2, 1],
  ['audio/tap.mp3', ARRIVE + 0.5, 1],
  ['audio/clink.mp3', FIX + 0.7, 0.8],
  ['audio/clink.mp3', FIX + 1.9, 0.8],
  ['audio/hum.mp3', AC_ON, 0.7],
  ['audio/rustle.mp3', AC_ON + 0.3, 0.8],
  ['audio/rustle.mp3', line('a15').start - 0.1, 0.8],
  ['audio/signature.mp3', line('a20').end + 0.2, 0.7],
];

export const AcScene = ({preview}: {preview: boolean}) => {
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
  const on = t >= AC_ON;
  const shadows = !preview;
  const walked = Math.min(1, (t - shot.from) / 0.9);
  const entering = (id: Id) => (shot.enter === id ? -1.1 * (1 - walked * walked * (3 - 2 * walked)) : 0);
  const family = shot.set === 'majlis' && !shot.ladder && Object.keys(shot.cast).length > 1;
  return (
    <AbsoluteFill style={{background: '#ead6b2'}}>
      <div style={{position: 'absolute', left: 0, top: 0, width: width / BG_DIV, height: height / BG_DIV, transform: `scale(${BG_DIV})`, transformOrigin: '0 0'}}>
        <ThreeCanvas width={width / BG_DIV} height={height / BG_DIV} shadows={shadows} flat camera={camera}>
          <Aim position={position} look={look} />
          <Lights cool={on} shadows={shadows} />
          <SetView name={shot.set} on={on} t={t} />
          {shot.ladder ? <Ladder /> : null}
        </ThreeCanvas>
      </div>
      {textures ? (
        <AbsoluteFill>
          <ThreeCanvas width={width} height={height} shadows={shadows} flat camera={camera} gl={{alpha: true}}>
            <Aim position={position} look={look} />
            <Lights cool={on} shadows={shadows} />
            <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.06, 0]} receiveShadow>
              <planeGeometry args={[10, 10]} />
              <shadowMaterial opacity={0.28} />
            </mesh>
            {(Object.entries(shot.cast) as [Id, Spot][]).map(([id, spot]) => (
              <Actor
                key={id}
                id={id}
                spot={[spot[0] + entering(id), spot[1], spot[2]]}
                lift={shot.ladder ? 0.5 : 0}
                frame={frame}
                k={preview ? 0.7 : 1.35}
                fanned={shot.fan === true && id === 'teta'}
                book={id === 'mishal' ? shot.notebook : undefined}
                wind={shot.wind === true && id === 'dad'}
                shadows={shadows}
              />
            ))}
            {family ? <CoffeeTable /> : null}
            {shot.toolbox ? <Toolbox /> : null}
            {shot.zado ? <Zado t={t} at={shot.zado} hop={shot.hop === true} textures={textures} /> : null}
          </ThreeCanvas>
        </AbsoluteFill>
      ) : null}
      <AbsoluteFill style={{background: on ? 'rgba(120,185,255,0.07)' : 'rgba(255,130,30,0.09)'}} />
      <AbsoluteFill style={{background: 'radial-gradient(ellipse at 50% 52%, transparent 55%, rgba(60,25,10,0.38) 100%)'}} />
      {shot.card ? <Card name={shot.card} age={t - shot.from} /> : null}
      <Words t={t} top={wordsTop(shot)} />
      <Soundtrack cues={cues} lines={LINES} />
    </AbsoluteFill>
  );
};

export {SECONDS, FPS};
