// المجلس وباب البيت الساعة ٣ العصر (طبقة الخلفية)، والمكيّف واقف أو شغال.
import React from 'react';
import {Box} from '../diorama/Majlis';
import type {SetName} from './story';

type V = [number, number, number];

export const Tube = ({at, r, h, color, tilt = 0}: {at: V; r: [number, number]; h: number; color: string; tilt?: number}) => (
  <mesh position={at} rotation={[0, 0, tilt]} castShadow receiveShadow>
    <cylinderGeometry args={[r[0], r[1], h, 28]} />
    <meshStandardMaterial color={color} roughness={0.75} />
  </mesh>
);

export const Flat = ({at, w, h, color}: {at: V; w: number; h: number; color: string}) => (
  <mesh position={at}>
    <planeGeometry args={[w, h]} />
    <meshBasicMaterial color={color} />
  </mesh>
);

export const AC_Y = 2.34;

/** مكيّف سبليت على الحيطة: واقف (لمبة حمرا ومقفول) أو شغال (فتحة وهوا) */
const AirCon = ({on, t}: {on: boolean; t: number}) => (
  <group position={[0.05, AC_Y, -2.05]}>
    <Box at={[0, 0, 0]} size={[1.25, 0.4, 0.24]} color="#f6f7f4" />
    <Box at={[0, 0.19, 0.02]} size={[1.27, 0.04, 0.26]} color="#d5d9d6" />
    <Box at={[0, -0.12, 0.125]} size={[1.05, on ? 0.1 : 0.025, 0.02]} color={on ? '#39434a' : '#b9bfbd'} />
    <mesh position={[0.49, 0.05, 0.13]}>
      <circleGeometry args={[0.035, 20]} />
      <meshBasicMaterial color={on ? '#35d06a' : '#e0453a'} />
    </mesh>
    {on
      ? Array.from({length: 15}, (_, i) => {
          const p = (t * 1.3 + (i % 3) / 3) % 1;
          const x = (Math.floor(i / 3) - 2) * 0.22;
          return (
            <group key={i} position={[x * (1 + p * 0.5), -0.24 - p * 0.75, 0.2]} rotation={[0, 0, x * 0.5 + Math.sin(p * 9 + i) * 0.25]}>
              <Flat at={[0, 0, 0]} w={0.045} h={0.2 * (1 - p * 0.5)} color={i % 2 ? '#bfe9ff' : '#e9f8ff'} />
            </group>
          );
        })
      : null}
  </group>
);

/** شمس العصر ٤٨ درجة */
const HotWindow = ({at}: {at: V}) => (
  <group position={at}>
    <Flat at={[0, 0, 0]} w={0.9} h={1.05} color="#ffd48a" />
    <mesh position={[0.1, 0.22, 0.01]}>
      <circleGeometry args={[0.19, 32]} />
      <meshBasicMaterial color="#fff6c8" />
    </mesh>
    <Flat at={[0, -0.36, 0.012]} w={0.9} h={0.33} color="#d99a5a" />
    {[-0.47, 0, 0.47].map((x) => <Box key={x} at={[x, 0, 0.04]} size={[0.05, 1.12, 0.06]} color="#8a5a36" />)}
    {[-0.55, 0.55].map((y) => <Box key={y} at={[0, y, 0.04]} size={[1.02, 0.07, 0.1]} color="#8a5a36" />)}
  </group>
);

export const Palm = ({x, z}: {x: number; z: number}) => (
  <group position={[x, 0, z]}>
    <Tube at={[0, 0.22, 0]} r={[0.22, 0.16]} h={0.44} color="#c66f48" />
    {Array.from({length: 9}, (_, i) => (
      <mesh key={i} position={[Math.cos(i * 2.4) * 0.18, 0.68 + (i % 3) * 0.16, Math.sin(i * 2.4) * 0.12]} rotation={[Math.sin(i * 2.4) * 0.7, 0, -Math.cos(i * 2.4) * 0.8]} scale={[0.35, 1.3, 0.12]}>
        <sphereGeometry args={[0.25, 20, 14]} />
        <meshStandardMaterial color={i % 2 ? '#4f8f5c' : '#69a96f'} />
      </mesh>
    ))}
  </group>
);

export const Floor = () => (
  <group>
    <mesh rotation={[-Math.PI / 2, 0, 0]} receiveShadow>
      <planeGeometry args={[16, 16]} />
      <meshStandardMaterial color="#b9855a" roughness={0.9} />
    </mesh>
    {([['#7c2430', 3.8, 3.1], ['#e3c290', 3.5, 2.8], ['#8f2f38', 3.35, 2.65]] as const).map(([c, w, d], i) => (
      <mesh key={c} rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.02 + i * 0.012, 0.1]} receiveShadow>
        <planeGeometry args={[w, d]} />
        <meshStandardMaterial color={c} roughness={1} />
      </mesh>
    ))}
  </group>
);

const Majlis = ({on, t}: {on: boolean; t: number}) => (
  <group>
    <Floor />
    <Box at={[0, 3.5, -2.3]} size={[14, 7, 0.2]} color="#ead6b2" />
    <Box at={[0, 2.8, -2.18]} size={[14, 0.07, 0.04]} color="#b98c5c" />
    <HotWindow at={[-1.18, 1.75, -2.17]} />
    {/* برواز */}
    <Box at={[1.12, 1.78, -2.18]} size={[0.62, 0.78, 0.05]} color="#8a5a36" />
    <Box at={[1.12, 1.78, -2.14]} size={[0.5, 0.66, 0.02]} color="#2f6a55" />
    <AirCon on={on} t={t} />
    {/* كنب أرضي بنقشة سدو */}
    <Box at={[0, 0.28, -1.82]} size={[4.6, 0.55, 0.75]} color="#8f2733" />
    <Box at={[0, 0.82, -2.1]} size={[4.6, 0.65, 0.2]} color="#7a1f2b" />
    {Array.from({length: 23}, (_, i) => (
      <group key={i} position={[-2.2 + i * 0.2, 0.28, -1.43]} rotation={[0, 0, Math.PI / 4]}>
        <Box at={[0, 0, 0]} size={[0.1, 0.1, 0.02]} color={i % 2 ? '#f1e3c6' : '#1f1a1c'} />
      </group>
    ))}
    {[-1.5, 1.5].map((x) => <Tube key={x} at={[x, 0.7, -1.65]} r={[0.16, 0.16]} h={0.5} color="#c9a15a" tilt={Math.PI / 2} />)}
    <Palm x={-1.9} z={-1.1} />
    <Palm x={1.9} z={-1.1} />
  </group>
);

/** باب البيت مفتوح على الشارع */
const Door = () => (
  <group>
    <Floor />
    <Box at={[0, 3.5, -2.3]} size={[14, 7, 0.2]} color="#dcc49c" />
    <group position={[0, 0, -2.18]}>
      <Flat at={[0, 1.25, 0]} w={1.5} h={2.5} color="#ffd48a" />
      <mesh position={[0.45, 2.15, 0.01]}>
        <circleGeometry args={[0.17, 32]} />
        <meshBasicMaterial color="#fff6c8" />
      </mesh>
      <Flat at={[0, 0.55, 0.012]} w={1.5} h={1.1} color="#d99a5a" />
      <Flat at={[-0.42, 1.2, 0.02]} w={0.5} h={0.55} color="#c4834c" />
      {[-0.8, 0.8].map((x) => <Box key={x} at={[x, 1.28, 0.06]} size={[0.14, 2.56, 0.1]} color="#8a5a36" />)}
      <Box at={[0, 2.6, 0.06]} size={[1.74, 0.16, 0.1]} color="#8a5a36" />
      <Box at={[-1.08, 1.25, 0.14]} size={[0.4, 2.45, 0.08]} color="#a8704a" />
      <Box at={[-0.95, 1.2, 0.2]} size={[0.06, 0.12, 0.04]} color="#e8c45a" />
    </group>
    <Palm x={1.35} z={-1.4} />
  </group>
);

export const SetView = ({name, on, t}: {name: SetName; on: boolean; t: number}) => (name === 'door' ? <Door /> : <Majlis on={on} t={t} />);

/** سلّم الفني تحت المكيّف */
export const Ladder = () => (
  <group position={[-0.25, 0, -1.5]}>
    {[-0.27, 0.27].map((x) => <Box key={x} at={[x, 0.42, 0]} size={[0.06, 0.84, 0.06]} color="#8f969c" />)}
    {[0.2, 0.46, 0.72].map((y) => <Box key={y} at={[0, y, 0.02]} size={[0.6, 0.06, 0.16]} color="#b6bcc2" />)}
  </group>
);

export const Toolbox = () => (
  <group position={[0.36, 0, -0.35]}>
    <Box at={[0, 0.14, 0]} size={[0.42, 0.26, 0.22]} color="#c0453a" />
    <Box at={[0, 0.29, 0]} size={[0.44, 0.05, 0.24]} color="#8a2a24" />
    <Box at={[0, 0.37, 0]} size={[0.2, 0.04, 0.05]} color="#2a2a33" />
    {[-0.08, 0.08].map((x) => <Box key={x} at={[x, 0.33, 0]} size={[0.035, 0.07, 0.05]} color="#2a2a33" />)}
  </group>
);

/** طاولة القهوة قدام على جنب */
export const CoffeeTable = () => (
  <group position={[-0.85, 0, 0.5]}>
    <Box at={[0, 0.09, 0]} size={[0.6, 0.18, 0.35]} color="#6e4326" />
    <Tube at={[-0.12, 0.31, 0]} r={[0.05, 0.11]} h={0.26} color="#d8a53a" />
    <Tube at={[-0.12, 0.5, 0]} r={[0.005, 0.07]} h={0.12} color="#d8a53a" />
    <Tube at={[0.01, 0.36, 0]} r={[0.008, 0.03]} h={0.2} color="#d8a53a" tilt={-1} />
    {[0.1, 0.22].map((x) => <Tube key={x} at={[x, 0.22, 0.05]} r={[0.045, 0.03]} h={0.08} color="#fbf6ea" />)}
  </group>
);
