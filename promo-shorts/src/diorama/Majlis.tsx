// المجلس المجسّم (بيترسم في طبقة الخلفية عشان يتعزل).
import React from 'react';

type V = [number, number, number];

export const Box = ({at, size, color}: {at: V; size: V; color: string}) => (
  <mesh position={at} castShadow receiveShadow>
    <boxGeometry args={size} />
    <meshStandardMaterial color={color} roughness={0.85} />
  </mesh>
);

const Tube = ({at, r, h, color, tilt = 0}: {at: V; r: [number, number]; h: number; color: string; tilt?: number}) => (
  <mesh position={at} rotation={[0, 0, tilt]} castShadow receiveShadow>
    <cylinderGeometry args={[r[0], r[1], h, 28]} />
    <meshStandardMaterial color={color} roughness={0.75} />
  </mesh>
);

const Frame = ({at, w, h, color}: {at: V; w: number; h: number; color: string}) => (
  <group position={at}>
    <Box at={[0, 0, 0]} size={[w, h, 0.06]} color="#8a5a36" />
    <Box at={[0, 0, 0.035]} size={[w - 0.1, h - 0.1, 0.02]} color={color} />
  </group>
);

const Palm = ({x, z}: {x: number; z: number}) => (
  <group position={[x, 0, z]}>
    <Tube at={[0, 0.22, 0]} r={[0.22, 0.16]} h={0.44} color="#c66f48" />
    {Array.from({length: 9}, (_, i) => (
      <mesh key={i} position={[Math.cos(i * 2.4) * 0.18, 0.68 + (i % 3) * 0.16, Math.sin(i * 2.4) * 0.12]} rotation={[Math.sin(i * 2.4) * 0.7, 0, -Math.cos(i * 2.4) * 0.8]} scale={[0.35, 1.3, 0.12]} castShadow>
        <sphereGeometry args={[0.25, 20, 14]} />
        <meshStandardMaterial color={i % 2 ? '#4f8f5c' : '#69a96f'} />
      </mesh>
    ))}
  </group>
);

export const Majlis = () => (
  <group>
    <mesh rotation={[-Math.PI / 2, 0, 0]} receiveShadow>
      <planeGeometry args={[14, 14]} />
      <meshStandardMaterial color="#b9855a" roughness={0.9} />
    </mesh>
    {([['#7c2430', 3.8, 3.1], ['#e3c290', 3.5, 2.8], ['#8f2f38', 3.35, 2.65]] as const).map(([c, w, d], i) => (
      <mesh key={c} rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.02 + i * 0.012, 0.1]} receiveShadow>
        <planeGeometry args={[w, d]} />
        <meshStandardMaterial color={c} roughness={1} />
      </mesh>
    ))}
    <Box at={[0, 3.5, -2.2]} size={[12, 7, 0.2]} color="#ead6b2" />
    <Box at={[0, 3.55, -2.07]} size={[12, 0.09, 0.05]} color="#b98c5c" />
    {/* شباك بقوس وسما العصر */}
    <group position={[0, 2.25, -2.08]}>
      <mesh><planeGeometry args={[1.25, 0.95]} /><meshBasicMaterial color="#f7b977" /></mesh>
      <mesh position={[0, 0.475, 0]}><circleGeometry args={[0.625, 40, 0, Math.PI]} /><meshBasicMaterial color="#f7b977" /></mesh>
      <mesh position={[0.24, 0.45, 0.01]}><circleGeometry args={[0.16, 40]} /><meshBasicMaterial color="#fff1c4" /></mesh>
      <Box at={[0, -0.52, 0.05]} size={[1.45, 0.09, 0.12]} color="#8a5a36" />
      <Box at={[0, 0.15, 0.05]} size={[0.05, 1.3, 0.05]} color="#8a5a36" />
      <Box at={[-0.65, -0.02, 0.05]} size={[0.08, 1.0, 0.1]} color="#8a5a36" />
      <Box at={[0.65, -0.02, 0.05]} size={[0.08, 1.0, 0.1]} color="#8a5a36" />
      <mesh position={[0, 0.475, 0.04]}><torusGeometry args={[0.65, 0.045, 12, 48, Math.PI]} /><meshStandardMaterial color="#8a5a36" /></mesh>
      {/* ستاير */}
      {[-1, 1].map((s) => <Box key={s} at={[s * 0.9, 0.05, 0.1]} size={[0.3, 1.75, 0.1]} color="#2f6a55" />)}
      <Box at={[0, 1.2, 0.1]} size={[2.3, 0.08, 0.1]} color="#c9a15a" />
    </group>
    <Frame at={[-1.62, 2.4, -2.08]} w={0.6} h={0.8} color="#2f6a55" />
    <Frame at={[1.62, 2.4, -2.08]} w={0.6} h={0.8} color="#8f2f38" />
    {/* رف */}
    <Box at={[0, 4.3, -2.0]} size={[2.6, 0.08, 0.3]} color="#8a5a36" />
    {[-0.9, -0.3, 0.35, 0.95].map((x, i) => <Tube key={x} at={[x, 4.52, -2.0]} r={[0.06 + (i % 2) * 0.05, 0.14]} h={0.36} color={i % 2 ? '#d8a53a' : '#c66f48'} />)}
    {/* كنب أرضي بنقشة سدو */}
    <Box at={[0, 0.28, -1.72]} size={[4.6, 0.55, 0.75]} color="#8f2733" />
    <Box at={[0, 0.95, -2.0]} size={[4.6, 0.8, 0.2]} color="#7a1f2b" />
    {Array.from({length: 23}, (_, i) => (
      <group key={i} position={[-2.2 + i * 0.2, 0.28, -1.33]} rotation={[0, 0, Math.PI / 4]}>
        <Box at={[0, 0, 0]} size={[0.1, 0.1, 0.02]} color={i % 2 ? '#f1e3c6' : '#1f1a1c'} />
      </group>
    ))}
    {[-1.7, 1.7].map((x) => <Tube key={x} at={[x, 0.72, -1.55]} r={[0.17, 0.17]} h={0.55} color="#c9a15a" tilt={Math.PI / 2} />)}
    <Palm x={-1.85} z={-0.9} />
    <Palm x={1.9} z={-1.0} />
  </group>
);

/** طاولة القهوة قدام على جنب، عشان ماتغطيش حد */
export const CoffeeTable = () => (
  <group position={[-0.95, 0, 1.25]}>
    <Box at={[0, 0.09, 0]} size={[0.85, 0.18, 0.45]} color="#6e4326" />
    <Tube at={[-0.2, 0.31, 0]} r={[0.05, 0.11]} h={0.26} color="#d8a53a" />
    <Tube at={[-0.2, 0.5, 0]} r={[0.005, 0.07]} h={0.12} color="#d8a53a" />
    <Tube at={[-0.07, 0.36, 0]} r={[0.008, 0.03]} h={0.2} color="#d8a53a" tilt={-1} />
    {[0.08, 0.22, 0.34].map((x) => <Tube key={x} at={[x, 0.22, 0.05]} r={[0.045, 0.03]} h={0.08} color="#fbf6ea" />)}
  </group>
);
