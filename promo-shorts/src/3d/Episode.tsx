import React from 'react';
import {ThreeCanvas} from '@remotion/three';
import {AbsoluteFill, Audio, Sequence, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {Camera} from './Camera';
import {Captions} from './Captions';
import {Dad} from './Dad';
import {EndCard} from './EndCard';
import {MoneyBurst, Mark, Sparks} from './effects';
import {AT, CAMERA, EP_LINES, EP_VOICE, SCREENS} from './ep01';
import {dadAt, phoneAt, saraAt, zadoAt} from './ep01poses';
import {useCairo} from './HookScene';
import {Pan, Phone, Spoon} from './items';
import {Kitchen, Table} from './Kitchen';
import {ease, pop} from './math';
import {Sara} from './Sara';
import {Screen, useScreens} from './Screen';
import type {Dialect} from './script';
import {Soundtrack, type Cue} from './Soundtrack';
import {useZadoSprites, Zado} from './Zado';

const sfx = (name: string) => `sfx/${name}.wav`;
const own = (name: string) => `audio/${name}.mp3`;
const CUES: Cue[] = [
  [own('hum'), 0, 0.18], [sfx('thud'), AT.shock, 0.5], [own('rustle'), AT.shock, 0.8], [sfx('whoosh'), AT.land - 0.5, 0.45],
  [sfx('pop'), AT.land, 0.5], [own('signature'), AT.land + 0.05, 0.55], [own('buzz'), AT.phone, 0.35], [sfx('whoosh'), AT.snatch, 0.5],
  [own('signature'), AT.screens + 0.1, 0.55], [own('tap'), AT.screens + 0.6, 0.9], [own('tap'), 19, 0.9], [own('tap'), 22, 0.9], [own('tap'), 25.2, 0.9],
  [own('sizzle'), AT.pan, 0.5], [own('clink'), 31.9, 0.4], [own('clink'), 33.15, 0.35], [sfx('thud'), AT.sara + 0.1, 0.5], [own('signature'), AT.end + 0.4, 0.7],
];

export const Episode = ({dialect}: {dialect: Dialect}) => {
  const frame = useCurrentFrame();
  const {fps, width, height} = useVideoConfig();
  const fontReady = useCairo();
  const zadoReady = useZadoSprites();
  const screens = useScreens(SCREENS.map((s) => s.file));
  const t = frame / fps;
  const lines = EP_LINES[dialect];
  const voice = EP_VOICE[dialect];
  const zado = zadoAt(dialect, t);
  const phone = phoneAt(t);
  const eating = t >= AT.pan + 0.7 && t < AT.sara - 1.4;
  const endCard = ease(t, AT.end + 0.3, AT.end + 0.6) * (1 - ease(t, AT.loop, AT.loop + 0.3));
  const showing = SCREENS.some((s) => t >= s.from && t < s.to);

  return (
    <AbsoluteFill style={{background: '#141a2c'}}>
      {screens && zadoReady && <ThreeCanvas width={width} height={height} shadows camera={{fov: 38, position: [0, 3, 8]}}>
        <color attach="background" args={['#141a2c']} />
        <Camera t={t} keys={CAMERA} hits={[[AT.shock, 0.07], [AT.land, 0.12], [AT.snatch + 0.3, 0.08], [AT.sara + 0.1, 0.07]]} />
        <hemisphereLight args={['#a9bcff', '#2a1a14', 0.75]} />
        <directionalLight position={[2.5, 5, 4.5]} color="#ffd9a8" intensity={2.1} castShadow shadow-mapSize={[2048, 2048]} shadow-bias={-0.0004} shadow-camera-left={-4} shadow-camera-right={4} shadow-camera-top={5} shadow-camera-bottom={-2} />
        <directionalLight position={[-3.5, 3.5, -1.2]} color="#4f9dff" intensity={2.4} />
        <directionalLight position={[-3, 2, 4]} color="#ffc9a0" intensity={0.45} />
        <Kitchen door={1} />
        <Table walletOpen={ease(t, AT.shock - 0.1, AT.shock + 0.05) * (1 - ease(t, 6.5, 7))} />
        <group position={[-0.25, 0, -0.45]} rotation={[0, 0.08, 0]}>
          <Dad pose={dadAt(dialect, t)} item={t >= AT.phone && t < AT.snatch ? <Phone /> : eating ? <Spoon /> : undefined} />
        </group>
        {t >= AT.sara && t < AT.loop && (
          <group position={[1.28 + (1 - ease(t, AT.sara, AT.sara + 0.5)) * 2, 0.15, -0.55]} rotation={[0, -0.15, 0]}>
            <Sara pose={saraAt(dialect, t)} />
          </group>
        )}
        {zado.visible && (
          <group position={zado.position} rotation={[0, -0.3, 0]} scale={0.6}>
            <group position={[0, 0.65, 0]} rotation={[zado.spin, 0, 0]}>
              <group position={[0, -0.65, 0]}>
                <Zado pose={zado.pose} />
              </group>
            </group>
          </group>
        )}
        {phone && (
          <group position={phone} rotation={[0, -0.2, 0.25]}>
            <Phone />
          </group>
        )}
        {t >= AT.pan && t < AT.loop && (
          <group position={[-0.2, 1.27, 0.72]} scale={pop(t, AT.pan)}>
            <Pan full={t < AT.sara - 1.4} />
          </group>
        )}
        {SCREENS.map((s) => (
          <Screen key={s.file} texture={screens[s.file]} position={[-0.28, 2.12 + Math.sin(t * 1.6) * 0.025, 1.25]} rotationY={0.1} scale={t >= s.from && t < s.to ? pop(t, s.from) : 0} />
        ))}
        <MoneyBurst t={t} start={AT.shock} from={[-0.42, 1.35, 0.72]} />
        <Mark kind="?" t={t} start={0.25} end={AT.shock} position={[0.7, 3.2, 0.2]} />
        <Mark kind="?" t={t} start={0.6} end={AT.shock} position={[-0.95, 3.3, 0.2]} />
        <Mark kind="!" t={t} start={AT.shock + 0.05} end={2.6} position={[0.72, 3.15, 0.3]} />
        <Mark kind="!" t={t} start={AT.snatch + 0.1} end={12.4} position={[0.5, 3.2, 0.3]} />
        <Mark kind="!" t={t} start={AT.sara + 0.3} end={37.8} position={[-1.0, 3.25, 0.3]} />
        <Sparks t={t} start={AT.land} at={[0.76, 1.25, 0.7]} />
      </ThreeCanvas>}
      {fontReady && t < AT.loop && <Captions lines={lines} t={t} />}
      {showing && (
        <div dir="rtl" style={{position: 'absolute', top: 150, right: 60, fontFamily: 'Cairo', fontWeight: 800, fontSize: 30, color: '#fff', background: '#0009', borderRadius: 20, padding: '2px 22px'}}>أرقام للتوضيح</div>
      )}
      {fontReady && <EndCard t={t} dialect={dialect} visible={endCard} />}
      {lines.filter((l) => voice?.[l.id]).map((l) => (
        <Sequence key={l.id} from={Math.round(l.start * fps)}>
          <Audio src={staticFile(`voice/${dialect}/ep01-3d/${l.id}.mp3`)} />
        </Sequence>
      ))}
      <Soundtrack cues={CUES} lines={lines} />
    </AbsoluteFill>
  );
};
