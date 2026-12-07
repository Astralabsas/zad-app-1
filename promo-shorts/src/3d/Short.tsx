import React from 'react';
import {ThreeCanvas} from '@remotion/three';
import {AbsoluteFill, Audio, Sequence, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {Camera} from './Camera';
import {Captions} from './Captions';
import {Dad} from './Dad';
import {EndCard} from './EndCard';
import {MoneyBurst, Mark, Sparks} from './effects';
import {useCairo} from './HookScene';
import {Pan, Spoon} from './items';
import {Kitchen, Table} from './Kitchen';
import {blink, clamp, ease, pop, wobble} from './math';
import {PEOPLE, ZADOS} from './poselib';
import {Sara} from './Sara';
import {Screen, useScreens} from './Screen';
import {mouthOf, type Who} from './script';
import {LAND, SHORTS, type ShortId, type ShortSpec} from './shorts';
import {Soundtrack, type Cue} from './Soundtrack';
import {poseAt, type Track} from './track';
import {useZadoSprites, Zado} from './Zado';

const cues = (s: ShortSpec): Cue[] => [
  ['audio/hum.mp3', 0, 0.18],
  ['sfx/whoosh.wav', LAND - 0.5, 0.45],
  ['sfx/pop.wav', LAND, 0.5],
  ['audio/signature.mp3', LAND + 0.05, 0.55],
  ['audio/signature.mp3', s.end + 0.1, 0.7],
  ...(s.money ? ([['sfx/thud.wav', s.money, 0.5], ['audio/rustle.mp3', s.money, 0.8]] as Cue[]) : []),
  ...(s.pan ? ([['audio/sizzle.mp3', s.pan, 0.5], ['audio/clink.mp3', s.pan + 0.9, 0.4]] as Cue[]) : []),
  ...(s.sara ? ([['sfx/thud.wav', s.sara.at + 0.1, 0.5]] as Cue[]) : []),
];

export const Short = ({id}: {id: ShortId}) => {
  const spec: ShortSpec = SHORTS[id];
  const frame = useCurrentFrame();
  const {fps, width, height} = useVideoConfig();
  const fontReady = useCairo();
  const zadoReady = useZadoSprites();
  const t = frame / fps;
  const screens = useScreens(spec.screen ? [spec.screen.file] : [], 'assets/app-sa', false);
  const showing = spec.screen && t >= spec.screen.from && t < spec.screen.to ? spec.screen : undefined;

  const talking = (who: Who) => mouthOf(spec.lines, spec.voice, who, t);
  const person = (who: Who, track: Track<keyof typeof PEOPLE>) => {
    const pose = poseAt(track, PEOPLE, t);
    const m = talking(who);
    return {...pose, mouthOpen: Math.max(pose.mouthOpen, m), smile: m > 0 ? 0 : pose.smile, headNod: pose.headNod + m * 0.05, blink: pose.eyeWide > 0.5 ? 1 : blink(t, who === 'sara' ? 1.1 : 0.7)};
  };

  const air = t < LAND;
  const fall = clamp((t - (LAND - 0.5)) / 0.5);
  const zadoPose = poseAt(spec.zado, ZADOS, t);
  const zadoTalk = talking('zado');
  const waving = t > spec.end + 1.5 ? Math.sin(t * 14) * 0.35 : 0;
  const sara = spec.sara && t >= spec.sara.at ? spec.sara : undefined;

  return (
    <AbsoluteFill style={{background: '#141a2c'}}>
      {screens && zadoReady && <ThreeCanvas width={width} height={height} shadows camera={{fov: 38, position: [0, 3, 8]}}>
        <color attach="background" args={['#141a2c']} />
        <Camera t={t} keys={spec.camera} hits={[[LAND, 0.12], ...(spec.money ? ([[spec.money, 0.07]] as [number, number][]) : [])]} />
        <hemisphereLight args={['#a9bcff', '#2a1a14', 0.75]} />
        <directionalLight position={[2.5, 5, 4.5]} color="#ffd9a8" intensity={2.1} castShadow shadow-mapSize={[2048, 2048]} shadow-bias={-0.0004} shadow-camera-left={-4} shadow-camera-right={4} shadow-camera-top={5} shadow-camera-bottom={-2} />
        <directionalLight position={[-3.5, 3.5, -1.2]} color="#4f9dff" intensity={2.4} />
        <directionalLight position={[-3, 2, 4]} color="#ffc9a0" intensity={0.45} />
        <Kitchen door={1} />
        <Table walletOpen={spec.money ? ease(t, spec.money - 0.1, spec.money + 0.05) * (1 - ease(t, 6.5, 7)) : 0} />
        <group position={[-0.25, 0, -0.45]} rotation={[0, 0.08, 0]}>
          <Dad pose={person('dad', spec.dad)} item={spec.pan && t >= spec.pan + 0.6 && t < spec.end ? <Spoon /> : undefined} />
        </group>
        {sara && (
          <group position={[1.28 + (1 - ease(t, sara.at, sara.at + 0.5)) * 2, 0.15, -0.55]} rotation={[0, -0.15, 0]}>
            <Sara pose={person('sara', sara.track)} />
          </group>
        )}
        {t > LAND - 0.5 && (
          <group position={[0.76, 1.19 + (1 - fall * fall) * 2.6, 0.6]} rotation={[0, -0.3, 0]} scale={0.6}>
            <group position={[0, 0.65, 0]} rotation={[(1 - ease(t, LAND - 0.5, LAND)) * Math.PI * 4, 0, 0]}>
              <group position={[0, -0.65, 0]}>
                <Zado
                  pose={{
                    ...zadoPose,
                    eyes: air ? 'happy' : zadoPose.eyes,
                    mouth: Math.max(zadoTalk, air ? 0.8 : zadoPose.mouth * (zadoTalk ? 0 : 1)),
                    armR: zadoPose.armR + waving,
                    squash: zadoPose.squash + (air ? -0.12 : wobble(t, LAND, 17, 6) * -0.3) + Math.sin(t * 4) * 0.012,
                    blink: blink(t),
                  }}
                />
              </group>
            </group>
          </group>
        )}
        {spec.pan && t >= spec.pan && (
          <group position={[-0.2, 1.27, 0.72]} scale={pop(t, spec.pan)}>
            <Pan full />
          </group>
        )}
        {spec.money && <MoneyBurst t={t} start={spec.money} from={[-0.42, 1.35, 0.72]} />}
        <Mark kind="?" t={t} start={0.25} end={spec.money ?? 2.8} position={[0.7, 3.2, 0.2]} />
        {sara && <Mark kind="!" t={t} start={sara.at + 0.3} end={sara.at + 2.4} position={[-1.0, 3.25, 0.3]} />}
        <Sparks t={t} start={LAND} at={[0.76, 1.25, 0.7]} />
        {showing && <Screen texture={screens[showing.file]} position={[-0.12, 1.87 + Math.sin(t * 1.6) * 0.025, 1.25]} rotationY={0.1} scale={0.78 * pop(t, showing.from)} />}
      </ThreeCanvas>}
      {showing && (
        <div dir="rtl" style={{position: 'absolute', top: 150, right: 60, fontFamily: 'Cairo', fontWeight: 800, fontSize: 30, color: '#fff', background: '#0009', borderRadius: 20, padding: '2px 22px'}}>أرقام للتوضيح</div>
      )}
      {fontReady && t < spec.end && <Captions lines={spec.lines} t={t} />}
      {fontReady && <EndCard t={t} dialect="sa" at={spec.end + 0.2} bottom={1300} visible={ease(t, spec.end, spec.end + 0.3)} />}
      {spec.lines.filter((l) => spec.voice[l.id]).map((l) => (
        <Sequence key={l.id} from={Math.round(l.start * fps)}>
          <Audio src={staticFile(`voice/sa/${id}-3d/${l.id}.mp3`)} />
        </Sequence>
      ))}
      <Soundtrack cues={cues(spec)} lines={spec.lines} />
    </AbsoluteFill>
  );
};
