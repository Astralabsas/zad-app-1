// محرك الحلقات السعودية الجديدة (الجواز، أكلتي يا جدة): نفس أسلوب «المكيّف» بس الحلقة بتعرّف بياناتها وبس.
import React, {useEffect, useLayoutEffect, useMemo, useState} from 'react';
import * as THREE from 'three';
import {useThree} from '@react-three/fiber';
import {ThreeCanvas} from '@remotion/three';
import {AbsoluteFill, continueRender, delayRender, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {useCairo} from '../3d/HookScene';
import {Soundtrack, type Cue} from '../3d/Soundtrack';
import {mouthOf, type Line, type Who as BaseWho} from '../3d/script';
import {bodyFront, Pen, type Outfit} from '../diorama/toon';
import {rigPose, type Beat, type HandPose, type Word} from '../diorama/rig';
import {addPaperEdge, canvasTexture, stickerFromImage} from '../diorama/card';

export const FPS = 30;
export type Spot = [number, number, -1 | 0 | 1];
export type Shot = {
  from: number;
  set: string;
  cast: Record<string, Spot>;
  /** [س، ع، الحجم، الارتفاع] */
  zado?: [number, number, number, number?];
  /** [س، ع، بُعد الكاميرا، ارتفاع نقطة النظر] */
  cam: [number, number, number, number];
  card?: string;
  enter?: string;
  /** مين ماسك إيه */
  hold?: Record<string, string>;
  /** أعلام خاصة بالحلقة */
  flags?: Record<string, boolean | string>;
};
export type Act = Record<string, [string, HandPose, Record<string, string>?]>;
export type React_ = [number, string, string, number];
export type Row = {id: string; who: string; text: string; say?: string};

type Helpers = {line: (id: string) => Line; cut: (id: string, after?: boolean) => number};
type StoryCfg = {
  rows: Row[];
  voice: Record<string, number[]>;
  pause: Record<string, number>;
  /** آخر جملة بعدها كام ثانية قبل النهاية */
  tail: number;
  shots: (h: Helpers) => Shot[];
  act: Act;
  react: (h: Helpers) => React_[];
};

const GAP = 0.22;
const f = (s: number) => Math.round(s * FPS);

export const buildStory = (c: StoryCfg) => {
  let at = 0.9;
  const LINES = c.rows.map((r) => {
    const words = r.text.split(' ').filter((w) => w !== '..');
    const length = c.voice[r.id] ? c.voice[r.id].length / 60 : 0.35 + words.length * 0.36;
    const start = at;
    const end = start + length;
    at = end + GAP + (c.pause[r.id] ?? 0);
    return {id: r.id, who: r.who as unknown as BaseWho, start, end, words, hot: words.length - 1} satisfies Line;
  });
  const SECONDS = LINES[LINES.length - 1].end + c.tail;
  const line = (id: string) => LINES.find((l) => l.id === id)!;
  const cut = (id: string, after = false) => (after ? line(id).end + 0.15 : line(id).start - 0.14);
  const h = {line, cut};
  const SHOTS = c.shots(h);
  const REACT = c.react(h);
  const shotAt = (t: number) => {
    let i = 0;
    while (i + 1 < SHOTS.length && t >= SHOTS[i + 1].from) i++;
    return {shot: SHOTS[i], end: SHOTS[i + 1]?.from ?? SECONDS};
  };
  const whoOf = (l: Line) => l.who as unknown as string;

  const acting = (id: string) => {
    const events: {t: number; beat: Beat; face: [number, any]}[] = [];
    for (const l of LINES) {
      const who = whoOf(l);
      const [expr, pose, others] = c.act[l.id];
      const from = f(l.start - 0.14);
      const {shot} = shotAt(l.start);
      if (who === id) {
        events.push({t: from, beat: {f: from, R: pose, L: pose === 'shrug' ? 'shrug' : 'rest', look: 0, lean: pose === 'point' ? -5 : 0, shoulder: pose === 'shrug' ? 12 : 0}, face: [from, expr]});
        continue;
      }
      const mine = shot.cast[id];
      if (!mine) continue;
      const target = who === 'zado' ? shot.zado?.[0] : shot.cast[who]?.[0];
      events.push({t: from, beat: {f: from, R: 'rest', L: 'rest', lean: 0, shoulder: 0, look: target === undefined ? 0 : Math.sign(target - mine[0]) * 0.8}, face: [from + 6, others?.[id] ?? 'neutral']});
    }
    for (const [t, who, face, look] of REACT) {
      if (who !== id) continue;
      const from = f(t);
      events.push({t: from, beat: {f: from, R: 'rest', L: 'rest', look, lean: 0, shoulder: 0}, face: [from + 2, face]});
    }
    events.sort((a, b) => a.t - b.t);
    const beats: Beat[] = [{f: 0, R: 'rest', L: 'rest', look: 0}, ...events.map((e) => e.beat)];
    const faces: [number, any, number?][] = [[0, 'neutral'], ...events.map((e) => e.face)];
    return {beats, faces};
  };
  const wordsOf = (who: string): Word[] =>
    LINES.filter((l) => whoOf(l) === who).flatMap((l) => {
      const len = (l.end - l.start) / l.words.length;
      return l.words.map((_, i): Word => [f(l.start + i * len), f(len), i === l.hot ? 1 : 0.4]);
    });
  return {LINES, SECONDS, line, cut, SHOTS, shotAt, whoOf, acting, wordsOf, VOICE: c.voice};
};
export type Story = ReturnType<typeof buildStory>;

// ---------------------------------------------------------------- المشهد
const UNIT = 0.00216;
const WIDTH = 900;
const TOP = 160;
const BG_DIV = 3;
const FACES = ['speaking_0', 'speaking_1', 'speaking_2', 'speaking_3', 'happy_0', 'wave_0', 'wave_1'];
export const SKIN = '#e9b98f';

export type Hold = {pose: HandPose; prop?: string; draw?: (g: CanvasRenderingContext2D, fo: any, frame: number) => void};
export type SceneCfg = {
  story: Story;
  cast: Record<string, {o: Outfit; scale: number; seed: number}>;
  holds: Record<string, Hold>;
  Set: React.ComponentType<{shot: Shot; t: number}>;
  Front: React.ComponentType<{shot: Shot; t: number}>;
  tint: (shot: Shot, t: number) => string;
  light: (shot: Shot, t: number) => {hemi: [string, string, number]; dir: [string, number]};
  Card: React.ComponentType<{name: string; age: number}>;
  wordsTop: (shot: Shot) => number;
  cues: Cue[];
  /** آخر جملة في الحلقة: بعدها زادو بيلوّح */
  lastLine: string;
  /** وقت دخول زادو الأول بيتأخر لحد أول لقطة فيها */
  vignette?: number;
};

const Aim = ({position, look}: {position: number[]; look: number[]}) => {
  const camera = useThree((s) => s.camera);
  camera.position.set(position[0], position[1], position[2]);
  camera.lookAt(look[0], look[1], look[2]);
  return null;
};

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

export const makeScene = (cfg: SceneCfg) => {
  const S = cfg.story;
  const {LINES, VOICE, SHOTS, shotAt, whoOf} = S;
  const asBase = (who: string) => who as unknown as BaseWho;

  const Actor = ({id, spot, frame, k, hold, shadows}: {id: string; spot: Spot; frame: number; k: number; hold?: string; shadows: boolean}) => {
    const c = cfg.cast[id];
    const {cv, tex} = useMemo(() => {
      const canvas = document.createElement('canvas');
      canvas.width = WIDTH * k;
      canvas.height = (1000 + TOP) * k;
      return {cv: canvas, tex: canvasTexture(canvas)};
    }, [k]);
    const words = useMemo(() => S.wordsOf(id), [id]);
    const act = useMemo(() => S.acting(id), [id]);
    useLayoutEffect(() => {
      const g = cv.getContext('2d')!;
      g.setTransform(1, 0, 0, 1, 0, 0);
      g.clearRect(0, 0, cv.width, cv.height);
      g.setTransform(k, 0, 0, k, ((WIDTH - 600) / 2) * k, TOP * k);
      const h = hold ? cfg.holds[hold] : undefined;
      const beats = h ? act.beats.map((b) => ({...b, R: h.pose})) : act.beats;
      const {fo} = rigPose(frame, c.o, beats, words, act.faces, c.seed);
      bodyFront(new Pen(g), c.o, {...fo, prop: h?.prop ?? null, facing: spot[2], seed: c.seed, talk: mouthOf(LINES, VOICE, asBase(id), frame / FPS)} as any);
      if (h?.draw) h.draw(g, fo, frame);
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

  const zadoSince = (t: number) => {
    let i = SHOTS.findIndex((s) => s === shotAt(t).shot);
    while (i > 0 && SHOTS[i - 1].zado) i--;
    return SHOTS[i].from;
  };

  const Zado = ({t, at, textures}: {t: number; at: NonNullable<Shot['zado']>; textures: Record<string, THREE.Texture>}) => {
    const age = t - zadoSince(t);
    const pop = 1 - Math.exp(-7 * age) * Math.cos(13 * age);
    const mouth = mouthOf(LINES, VOICE, 'zado' as BaseWho, t);
    const name = t > S.line(cfg.lastLine).end ? `wave_${Math.floor(t * 4) % 2}` : mouth > 0.1 ? `speaking_${Math.min(3, Math.round(mouth * 3))}` : 'happy_0';
    const breathe = Math.sin(t * 3) * 0.015 + mouth * 0.05;
    const s = at[2] * pop;
    const y = (at[3] ?? 0) + Math.max(0, Math.sin(Math.min(age, 0.45) * 7)) * 0.3;
    return (
      <group position={[at[0], y, at[1]]} scale={[s * (1 - breathe * 0.6), s * (1 + breathe), 1]}>
        <mesh position={[0, ZADO_SIZE * 0.23, 0]}>
          <planeGeometry args={[ZADO_SIZE, ZADO_SIZE]} />
          <meshBasicMaterial map={textures[name]} alphaTest={0.5} toneMapped={false} side={THREE.DoubleSide} />
        </mesh>
      </group>
    );
  };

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

  const Scene = ({preview}: {preview: boolean}) => {
    useCairo();
    const {width, height, fps} = useVideoConfig();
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
    const shadows = !preview;
    const walked = Math.min(1, (t - shot.from) / 0.9);
    const entering = (id: string) => (shot.enter === id ? -1.1 * (1 - walked * walked * (3 - 2 * walked)) : 0);
    const L = cfg.light(shot, t);
    const lights = (
      <>
        <hemisphereLight args={[L.hemi[0], L.hemi[1], L.hemi[2]]} />
        <directionalLight position={[3.5, 4.5, 3]} intensity={L.dir[1]} color={L.dir[0]} castShadow={shadows} shadow-mapSize={[1024, 1024]} shadow-camera-left={-4} shadow-camera-right={4} shadow-camera-top={5} shadow-camera-bottom={-3} />
      </>
    );
    return (
      <AbsoluteFill style={{background: '#ead6b2'}}>
        <div style={{position: 'absolute', left: 0, top: 0, width: width / BG_DIV, height: height / BG_DIV, transform: `scale(${BG_DIV})`, transformOrigin: '0 0'}}>
          <ThreeCanvas width={width / BG_DIV} height={height / BG_DIV} shadows={shadows} flat camera={camera}>
            <Aim position={position} look={look} />
            {lights}
            <cfg.Set shot={shot} t={t} />
          </ThreeCanvas>
        </div>
        {textures ? (
          <AbsoluteFill>
            <ThreeCanvas width={width} height={height} shadows={shadows} flat camera={camera} gl={{alpha: true}}>
              <Aim position={position} look={look} />
              {lights}
              <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.06, 0]} receiveShadow>
                <planeGeometry args={[10, 10]} />
                <shadowMaterial opacity={0.28} />
              </mesh>
              {Object.entries(shot.cast).map(([id, spot]) => (
                <Actor key={id} id={id} spot={[spot[0] + entering(id), spot[1], spot[2]]} frame={frame} k={preview ? 0.7 : 1.35} hold={shot.hold?.[id]} shadows={shadows} />
              ))}
              <cfg.Front shot={shot} t={t} />
              {shot.zado ? <Zado t={t} at={shot.zado} textures={textures} /> : null}
            </ThreeCanvas>
          </AbsoluteFill>
        ) : null}
        <AbsoluteFill style={{background: cfg.tint(shot, t)}} />
        <AbsoluteFill style={{background: `radial-gradient(ellipse at 50% 52%, transparent 55%, rgba(40,20,10,${cfg.vignette ?? 0.38}) 100%)`}} />
        {shot.card ? <cfg.Card name={shot.card} age={t - shot.from} /> : null}
        <Words t={t} top={cfg.wordsTop(shot)} />
        <Soundtrack cues={cfg.cues} lines={LINES} />
      </AbsoluteFill>
    );
  };
  return Scene;
};
