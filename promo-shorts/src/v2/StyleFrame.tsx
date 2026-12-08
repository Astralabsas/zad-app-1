// صور اعتماد الستايل: صف الشخصيات، ولقطة من العالم.
import React, {useLayoutEffect} from 'react';
import * as THREE from 'three';
import {RoomEnvironment} from 'three/examples/jsm/environments/RoomEnvironment.js';
import {useThree} from '@react-three/fiber';
import {ThreeCanvas} from '@remotion/three';
import {AbsoluteFill, useVideoConfig} from 'remotion';
import {useCairo} from '../3d/HookScene';
import {useZadoSprites, Zado} from '../3d/Zado';
import {Clay, LOOKS, Orb, Person, Pill} from './Cast';

/** نور محيط ناعم (زي استوديو) */
const Studio = () => {
  const {gl, scene} = useThree();
  useLayoutEffect(() => {
    gl.toneMapping = THREE.ACESFilmicToneMapping;
    const pmrem = new THREE.PMREMGenerator(gl);
    scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
    scene.environmentIntensity = 0.45;
  }, [gl, scene]);
  return null;
};

const Aim = ({from, to}: {from: [number, number, number]; to: [number, number, number]}) => {
  const camera = useThree((s) => s.camera);
  camera.position.set(...from);
  camera.lookAt(...to);
  return null;
};

const Palm = ({x, z}: {x: number; z: number}) => (
  <group position={[x, 0, z]}>
    <mesh castShadow position={[0, 0.35, 0]}>
      <cylinderGeometry args={[0.32, 0.24, 0.7, 40]} />
      <Clay color="#d9825b" />
    </mesh>
    {Array.from({length: 11}, (_, i) => (
      <mesh key={i} castShadow position={[Math.cos(i * 2.4) * 0.3, 1.05 + (i % 4) * 0.2, Math.sin(i * 2.4) * 0.22]} rotation={[Math.sin(i * 2.4) * 0.7, 0, -Math.cos(i * 2.4) * 0.7]} scale={[0.45, 1.25, 0.16]}>
        <sphereGeometry args={[0.34, 24, 18]} />
        <Clay color={i % 2 ? '#4f9a63' : '#66b077'} />
      </mesh>
    ))}
  </group>
);

const Room = () => (
  <group>
    <Pill size={[22, 0.2, 14]} radius={0.05} color="#d9ae80" p={[0, -0.1, 0]} />
    <Pill size={[22, 12, 0.2]} radius={0.05} color="#f1e2c8" p={[0, 6, -3.2]} />
    {/* شباك على صباح */}
    <group position={[1.7, 3.9, -3.05]}>
      <mesh>
        <planeGeometry args={[2.5, 2.7]} />
        <meshBasicMaterial color="#bfe4ff" toneMapped={false} />
      </mesh>
      <mesh position={[0.55, 0.65, 0.02]}>
        <circleGeometry args={[0.32, 48]} />
        <meshBasicMaterial color="#ffe28a" toneMapped={false} />
      </mesh>
      {[[-0.5, -0.9, 0.75], [0.25, -0.7, 1.05], [0.9, -1.0, 0.6]].map(([x, y, h]) => <Pill key={x} size={[0.55, h + 0.5, 0.05]} radius={0.04} color="#e3c9a0" p={[x, y, 0.04]} />)}
      {[-1.3, 0, 1.3].map((x) => <Pill key={x} size={[0.13, 2.9, 0.16]} radius={0.06} color="#fdf8ee" p={[x, 0, 0.08]} />)}
      {[-1.4, 1.4].map((y) => <Pill key={y} size={[2.75, 0.14, 0.22]} radius={0.06} color="#fdf8ee" p={[0, y, 0.08]} />)}
      {[-1.75, 1.75].map((x) => <Pill key={x} size={[0.65, 3.4, 0.2]} radius={0.28} color="#c96f52" p={[x, -0.1, 0.16]} />)}
    </group>
    {/* رف وصور */}
    <Pill size={[2.4, 0.12, 0.5]} radius={0.05} color="#9a6a45" p={[-1.7, 4.4, -2.85]} />
    {['#3f8f8a', '#d9a441', '#c96f52', '#6d4a7e', '#4f9a63'].map((c, i) => <Pill key={c} size={[0.22, 0.6 + (i % 3) * 0.14, 0.34]} radius={0.05} color={c} p={[-2.5 + i * 0.27, 4.78 + (i % 3) * 0.07, -2.85]} />)}
    <Orb r={0.24} color="#e9c46a" p={[-1.0, 4.7, -2.85]} />
    {/* كنبة جلسة بنقشة سدو */}
    <group position={[0, 0, -2.2]}>
      <Pill size={[6.8, 0.75, 1.25]} radius={0.3} color="#2f6f68" p={[0, 0.6, 0]} />
      <Pill size={[6.8, 1.25, 0.5]} radius={0.24} color="#357a72" p={[0, 1.45, -0.5]} />
      {[-3.5, 3.5].map((x) => <Pill key={x} size={[0.55, 1.1, 1.35]} radius={0.26} color="#2a625c" p={[x, 0.85, 0]} />)}
      {[-2.5, 2.5].map((x) => <Pill key={x} size={[1.0, 0.85, 0.35]} radius={0.17} color="#c53a32" p={[x, 1.4, -0.05]} rot={[-0.15, 0, x * 0.03]} />)}
      {Array.from({length: 21}, (_, i) => <Pill key={i} size={[0.17, 0.17, 0.05]} radius={0.02} color={i % 2 ? '#f4ead6' : '#c53a32'} p={[-3 + i * 0.3, 1.95, -0.22]} rot={[0, 0, Math.PI / 4]} />)}
    </group>
    <mesh receiveShadow position={[0, 0.015, 0.4]} rotation={[-Math.PI / 2, 0, 0]} scale={[1.7, 1, 1]}>
      <circleGeometry args={[2.4, 80]} />
      <Clay color="#b5453b" rough={0.95} />
    </mesh>
    <mesh receiveShadow position={[0, 0.022, 0.4]} rotation={[-Math.PI / 2, 0, 0]} scale={[1.7, 1, 1]}>
      <ringGeometry args={[1.85, 2.05, 80]} />
      <Clay color="#f0dfc0" rough={0.95} />
    </mesh>
    <Palm x={-3.1} z={-1.0} />
  </group>
);

export const StyleFrame = ({view}: {view: 'cast' | 'room'}) => {
  const {width, height} = useVideoConfig();
  const zado = useZadoSprites();
  const font = useCairo();
  const names: [keyof typeof LOOKS, string, number][] = [['teta', 'الجدة', -3.1], ['dad', 'أبو فهد', -1.45], ['mom', 'أم فهد', 0.15], ['fahd', 'فهد', 1.65], ['lulu', 'لولو', 2.85]];
  return (
    <AbsoluteFill style={{background: 'linear-gradient(#fbf0dc, #efd9b8)'}}>
      {zado && (
        <ThreeCanvas width={width} height={height} shadows="soft" camera={{fov: view === 'cast' ? 26 : 34, position: [0, 3, 12]}}>
          <Studio />
          {view === 'cast' ? <Aim from={[0, 2.6, 17.5]} to={[0.1, 1.55, 0]} /> : <Aim from={[0.9, 3.5, 10.4]} to={[0.05, 2.0, -0.4]} />}
          <hemisphereLight args={['#fff3e0', '#b58a66', 0.55]} />
          <directionalLight position={[4, 7, 5]} color="#ffe2b8" intensity={2.3} castShadow shadow-mapSize={[2048, 2048]} shadow-radius={9} shadow-bias={-0.0003} shadow-camera-left={-7} shadow-camera-right={7} shadow-camera-top={8} shadow-camera-bottom={-3} />
          <directionalLight position={[-5, 3, -1]} color="#9fc4ff" intensity={1.1} />
          {view === 'cast' ? (
            <>
              <mesh receiveShadow rotation={[-Math.PI / 2, 0, 0]}>
                <planeGeometry args={[60, 30]} />
                <shadowMaterial opacity={0.22} />
              </mesh>
              {names.map(([key, , x]) => (
                <group key={key} position={[x, 0, 0]}>
                  <Person look={LOOKS[key]} />
                </group>
              ))}
              <group position={[0.1, 0, 2.2]} scale={0.7}>
                <Zado pose={{eyes: 'happy', mouth: 0.4, squash: 0, armL: 0, armR: 0, blink: 1, sway: 0}} />
              </group>
            </>
          ) : (
            <>
              <Room />
              <group position={[-1.2, 0, -0.6]} rotation={[0, 0.2, 0]}><Person look={LOOKS.dad} /></group>
              <group position={[0.35, 0, -1.0]} rotation={[0, -0.05, 0]}><Person look={LOOKS.mom} /></group>
              <group position={[1.75, 0, -0.35]} rotation={[0, -0.25, 0]}><Person look={LOOKS.lulu} wave /></group>
              <group position={[0.25, 0, 1.15]} scale={0.8}>
                <Zado pose={{eyes: 'open', mouth: 0.5, squash: 0, armL: 0, armR: 0, blink: 1, sway: 0}} />
              </group>
            </>
          )}
        </ThreeCanvas>
      )}
      {font && (
        <div dir="rtl" style={{position: 'absolute', top: 70, left: 0, right: 0, textAlign: 'center', fontFamily: 'Cairo', fontWeight: 900, fontSize: 62, color: '#14573f'}}>
          {view === 'cast' ? 'شخصيات «بيت أبو فهد»' : 'العالم: صالة البيت الصبح'}
        </div>
      )}
      {font && view === 'cast' && (
        <div dir="ltr" style={{position: 'absolute', bottom: 250, left: 0, right: 0, display: 'flex', justifyContent: 'center', gap: 28, fontFamily: 'Cairo', fontWeight: 800, fontSize: 36, color: '#3a2a1c'}}>
          {names.map(([key, name]) => <span key={key} style={{width: 170, textAlign: 'center'}}>{name}</span>)}
        </div>
      )}
    </AbsoluteFill>
  );
};
