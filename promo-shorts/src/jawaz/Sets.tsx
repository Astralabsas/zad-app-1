// المجلس بالليل والشنط مفتوحة: نفس مجلس «المكيّف» (كنب سدو ونخلتين وبرواز) بشباك ليل ولمبة.
import React from 'react';
import {Box} from '../diorama/Majlis';
import {CoffeeTable, Flat, Floor, Palm, Tube} from '../sa/Sets';
import type {Shot} from '../sa/engine';

type V = [number, number, number];

const NightWindow = ({at}: {at: V}) => (
  <group position={at}>
    <Flat at={[0, 0, 0]} w={0.9} h={1.05} color="#1c2a55" />
    <mesh position={[0.14, 0.24, 0.01]}>
      <circleGeometry args={[0.15, 32]} />
      <meshBasicMaterial color="#fdf3c4" />
    </mesh>
    <mesh position={[0.2, 0.28, 0.015]}>
      <circleGeometry args={[0.13, 32]} />
      <meshBasicMaterial color="#1c2a55" />
    </mesh>
    {[[-0.3, 0.3], [-0.18, 0.05], [0.3, -0.1], [-0.32, -0.28], [0.1, -0.32]].map(([x, y]) => <Flat key={`${x}${y}`} at={[x, y, 0.012]} w={0.035} h={0.035} color="#ffffff" />)}
    {[-0.47, 0, 0.47].map((x) => <Box key={x} at={[x, 0, 0.04]} size={[0.05, 1.12, 0.06]} color="#8a5a36" />)}
    {[-0.55, 0.55].map((y) => <Box key={y} at={[0, y, 0.04]} size={[1.02, 0.07, 0.1]} color="#8a5a36" />)}
  </group>
);

/** شنطة مفتوحة: القاعدة والغطا واقف ورا والهدوم طالعة */
export const Suitcase = ({at, color, turn = 0}: {at: V; color: string; turn?: number}) => (
  <group position={at} rotation={[0, turn, 0]}>
    <Box at={[0, 0.09, 0]} size={[0.62, 0.18, 0.4]} color={color} />
    <group position={[0, 0.18, -0.2]} rotation={[-0.25, 0, 0]}>
      <Box at={[0, 0.2, 0]} size={[0.62, 0.4, 0.07]} color={color} />
      <Box at={[0, 0.2, 0.04]} size={[0.52, 0.31, 0.01]} color="#3a2a2a" />
    </group>
    <Box at={[-0.14, 0.21, 0.02]} size={[0.26, 0.08, 0.3]} color="#f3efe6" />
    <Box at={[0.14, 0.22, 0]} size={[0.24, 0.09, 0.28]} color="#4f8f9c" />
    <Box at={[0.06, 0.27, 0.1]} size={[0.18, 0.05, 0.2]} color="#e2a23a" />
    <Box at={[0.2, 0.1, 0.21]} size={[0.08, 0.1, 0.02]} color="#f2dfae" />
  </group>
);

export const NightMajlis = () => (
  <group>
    <Floor />
    <Box at={[0, 3.5, -2.3]} size={[14, 7, 0.2]} color="#cbb48e" />
    <Box at={[0, 2.8, -2.18]} size={[14, 0.07, 0.04]} color="#9a7048" />
    <NightWindow at={[-1.18, 1.75, -2.17]} />
    <Box at={[1.12, 1.78, -2.18]} size={[0.62, 0.78, 0.05]} color="#8a5a36" />
    <Box at={[1.12, 1.78, -2.14]} size={[0.5, 0.66, 0.02]} color="#2f6a55" />
    {/* لمبة متعلقة */}
    <Box at={[0, 3.0, -1.9]} size={[0.02, 0.7, 0.02]} color="#4a3a2a" />
    <Tube at={[0, 2.56, -1.9]} r={[0.1, 0.24]} h={0.2} color="#c9a15a" />
    <mesh position={[0, 2.43, -1.9]}>
      <sphereGeometry args={[0.08, 20, 14]} />
      <meshBasicMaterial color="#fff2b8" />
    </mesh>
    <Box at={[0, 0.28, -1.82]} size={[4.6, 0.55, 0.75]} color="#8f2733" />
    <Box at={[0, 0.82, -2.1]} size={[4.6, 0.65, 0.2]} color="#7a1f2b" />
    {Array.from({length: 23}, (_, i) => (
      <group key={i} position={[-2.2 + i * 0.2, 0.28, -1.43]} rotation={[0, 0, Math.PI / 4]}>
        <Box at={[0, 0, 0]} size={[0.1, 0.1, 0.02]} color={i % 2 ? '#f1e3c6' : '#1f1a1c'} />
      </group>
    ))}
    {/* شنطتين على الكنب */}
    <Suitcase at={[-0.68, 0.56, -1.7]} color="#2f6a8a" turn={0.3} />
    <Suitcase at={[0.72, 0.56, -1.7]} color="#8a3d2a" turn={-0.3} />
    <Palm x={-1.9} z={-1.1} />
    <Palm x={1.9} z={-1.1} />
  </group>
);

export const JawazFront = ({shot}: {shot: Shot}) => (
  <group>
    {shot.flags?.coffee ? <CoffeeTable /> : null}
    {shot.flags?.table ? (
      <group position={[0, 0, 0.45]}>
        <Box at={[0, 0.16, 0]} size={[0.66, 0.08, 0.34]} color="#6e4326" />
        {[-0.27, 0.27].map((x) => <Box key={x} at={[x, 0.06, 0]} size={[0.06, 0.12, 0.28]} color="#4a2c18" />)}
      </group>
    ) : null}
    {shot.flags?.coffee || shot.flags?.table ? <Suitcase at={[0.78, 0, 0.2]} color="#3f6b57" turn={-0.4} /> : null}
  </group>
);
