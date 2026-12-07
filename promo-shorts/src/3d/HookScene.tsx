import React, {useEffect, useState} from 'react';
import {ThreeCanvas} from '@remotion/three';
import {loadFont} from '@remotion/fonts';
import {AbsoluteFill, Audio, Sequence, continueRender, delayRender, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {Camera} from './Camera';
import {Captions} from './Captions';
import {Card} from './Card';
import {Dad} from './Dad';
import {Kitchen, Stool} from './Kitchen';
import {MoneyBurst, Mark, Sparks} from './effects';
import {ease, pop} from './math';
import {dadPose, zadoState, LAND, SHOCK} from './poses';
import {CARD, type Dialect} from './script';
import {Zado} from './Zado';

const SFX: [string, number][] = [['thud', SHOCK], ['whoosh', LAND - 0.5], ['pop', LAND], ['ding', 3.8]];

const useCairo = () => {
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
  const t = frame / fps;
  const zado = zadoState(dialect, t);

  return (
    <AbsoluteFill style={{background: '#2a1710'}}>
      <ThreeCanvas width={width} height={height} shadows camera={{fov: 38, position: [0, 3, 8]}}>
        <color attach="background" args={['#2a1710']} />
        <Camera t={t} />
        <hemisphereLight args={['#ffe6c7', '#43291c', 1.3]} />
        <directionalLight position={[3.5, 6, 5]} color="#ffe0b0" intensity={2.4} castShadow shadow-mapSize={[2048, 2048]} shadow-bias={-0.0005} shadow-camera-left={-5} shadow-camera-right={5} shadow-camera-top={6} shadow-camera-bottom={-3} />
        <directionalLight position={[-4, 3, -1]} color="#ff9a5c" intensity={1.1} />
        <pointLight position={[1.4, 3.4, -1.4]} color="#ffb464" intensity={7} distance={5} />
        <Kitchen door={0.55 + ease(t, 0, 0.5) * 0.45} />
        <Stool />
        <group position={[-0.3, 0, -0.15]} rotation={[0, 0.12, 0]}>
          <Dad pose={dadPose(dialect, t)} />
        </group>
        {zado.visible && (
          <group position={[0.78, 1.08 + zado.y, 0.65]} rotation={[0, -0.28, 0]} scale={0.72}>
            {/* الشقلبة حوالين نص الجسم */}
            <group position={[0, 0.65, 0]} rotation={[zado.spin, 0, 0]}>
              <group position={[0, -0.65, 0]}>
                <Zado pose={zado.pose} />
              </group>
            </group>
          </group>
        )}
        <MoneyBurst t={t} start={SHOCK} from={[-0.05, 1.2, 0.2]} />
        <Mark kind="?" t={t} start={0.25} end={SHOCK} position={[0.55, 3.3, 0.3]} />
        <Mark kind="?" t={t} start={0.6} end={SHOCK} position={[-0.95, 3.4, 0.3]} />
        <Mark kind="!" t={t} start={SHOCK + 0.05} end={2.5} position={[0.55, 3.25, 0.4]} />
        <Sparks t={t} start={LAND} at={[0.78, 1.1, 0.8]} />
        {fontReady && <Card {...CARD[dialect]} position={[-0.05, 0.85, 1.55]} scale={pop(t, 3.85)} rotationY={-0.16 + Math.sin(t * 2) * 0.05} />}
      </ThreeCanvas>
      {fontReady && <Captions dialect={dialect} t={t} />}
      {SFX.map(([name, at]) => (
        <Sequence key={name} from={Math.round(at * fps)}>
          <Audio src={staticFile(`sfx/${name}.wav`)} />
        </Sequence>
      ))}
    </AbsoluteFill>
  );
};
