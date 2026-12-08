import React, {useEffect, useState} from 'react';
import {ThreeCanvas} from '@remotion/three';
import {loadFont} from '@remotion/fonts';
import {AbsoluteFill, Audio, Sequence, continueRender, delayRender, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {Camera, HOOK_CAMERA} from './Camera';
import {Captions} from './Captions';
import {Card} from './Card';
import {Dad} from './Dad';
import {Kitchen, Table} from './Kitchen';
import {MoneyBurst, Mark, Sparks} from './effects';
import {ease, pop} from './math';
import {dadPose, zadoState, LAND, SHOCK} from './poses';
import {CARD, LINES, VOICE, type Dialect} from './script';
import {useZadoSprites, Zado} from './Zado';

const SFX: [string, number][] = [['thud', SHOCK], ['whoosh', LAND - 0.5], ['pop', LAND], ['ding', 3.8]];

export const useCairo = () => {
  const [ready, setReady] = useState(false);
  const [handle] = useState(() => delayRender('cairo'));
  useEffect(() => {
    loadFont({family: 'Cairo', url: staticFile('cairo.ttf'), weight: '200 1000'}).then(() => {
      setReady(true);
      continueRender(handle);
    });
  }, [handle]);
  return ready;
};

export const HookScene = ({dialect}: {dialect: Dialect}) => {
  const frame = useCurrentFrame();
  const {fps, width, height} = useVideoConfig();
  const fontReady = useCairo();
  const zadoReady = useZadoSprites();
  const t = frame / fps;
  const zado = zadoState(dialect, t);

  return (
    <AbsoluteFill style={{background: '#141a2c'}}>
      {zadoReady && <ThreeCanvas width={width} height={height} shadows camera={{fov: 38, position: [0, 3, 8]}}>
        <color attach="background" args={['#141a2c']} />
        <Camera t={t} keys={HOOK_CAMERA} hits={[[SHOCK, 0.07], [LAND, 0.12]]} />
        <hemisphereLight args={['#a9bcff', '#2a1a14', 0.75]} />
        {/* نور دافي على الوش، وحرف أزرق من ورا */}
        <directionalLight position={[2.5, 5, 4.5]} color="#ffd9a8" intensity={2.1} castShadow shadow-mapSize={[2048, 2048]} shadow-bias={-0.0004} shadow-camera-left={-4} shadow-camera-right={4} shadow-camera-top={5} shadow-camera-bottom={-2} />
        <directionalLight position={[-3.5, 3.5, -1.2]} color="#4f9dff" intensity={2.4} />
        <directionalLight position={[-3, 2, 4]} color="#ffc9a0" intensity={0.45} />
        <Kitchen door={0.55 + ease(t, 0, 0.5) * 0.45} />
        <Table walletOpen={ease(t, SHOCK - 0.1, SHOCK + 0.05)} />
        <group position={[-0.25, 0, -0.45]} rotation={[0, 0.08, 0]}>
          <Dad pose={dadPose(dialect, t)} />
        </group>
        {zado.visible && (
          <group position={[0.76, 1.19 + zado.y, 0.55]} rotation={[0, -0.3, 0]} scale={0.6}>
            {/* الشقلبة حوالين نص الجسم */}
            <group position={[0, 0.65, 0]} rotation={[zado.spin, 0, 0]}>
              <group position={[0, -0.65, 0]}>
                <Zado pose={zado.pose} />
              </group>
            </group>
          </group>
        )}
        <MoneyBurst t={t} start={SHOCK} from={[-0.42, 1.35, 0.72]} />
        <Mark kind="?" t={t} start={0.25} end={SHOCK} position={[0.7, 3.2, 0.2]} />
        <Mark kind="?" t={t} start={0.6} end={SHOCK} position={[-0.95, 3.3, 0.2]} />
        <Mark kind="!" t={t} start={SHOCK + 0.05} end={2.5} position={[0.72, 3.15, 0.3]} />
        <Sparks t={t} start={LAND} at={[0.76, 1.25, 0.7]} />
        {fontReady && <Card {...CARD[dialect]} position={[0.05, 1.08, 1.4]} scale={pop(t, 3.85) * 0.78} rotationY={-0.16 + Math.sin(t * 2) * 0.05} />}
      </ThreeCanvas>}
      {fontReady && <Captions lines={LINES[dialect]} t={t} />}
      {LINES[dialect].filter((l) => VOICE[dialect]?.[l.id]).map((l) => (
        <Sequence key={l.id} from={Math.round(l.start * fps)}>
          <Audio src={staticFile(`voice/${dialect}/hook3d/${l.id}.mp3`)} />
        </Sequence>
      ))}
      {SFX.map(([name, at]) => (
        <Sequence key={name} from={Math.round(at * fps)}>
          <Audio src={staticFile(`sfx/${name}.wav`)} volume={0.55} />
        </Sequence>
      ))}
    </AbsoluteFill>
  );
};
