import React from 'react';
import {Ball, Cyl, Soft} from './lowpoly';
import {rand} from './math';

const WOOD = '#7a4a2c';
const CABINET = '#1f4a4a';

const Tomato = ({x, y}: {x: number; y: number}) => (
  <group position={[x, y, 0.05]}>
    <Ball r={0.15} color="#e8503a" scale={[1, 0.85, 1]} />
    <Cyl top={0.01} bottom={0.06} h={0.07} seg={5} color="#3e8f4c" position={[0, 0.14, 0]} />
  </group>
);

/** تلاجة مفتوحة: فيها بيض وطماطم بس */
const Fridge = ({door}: {door: number}) => (
  <group position={[-1.25, 0, -1.75]} rotation={[0, 0.25, 0]}>
    <Soft size={[1.5, 3.7, 0.1]} color="#8fc3d9" glow={0.2} position={[0, 1.85, -0.45]} />
    {[-0.75, 0.75].map((x) => <Soft key={x} size={[0.14, 3.7, 0.95]} color="#5f8f99" position={[x, 1.85, 0]} />)}
    {[0.1, 3.65].map((y) => <Soft key={y} size={[1.64, 0.2, 0.95]} color="#5f8f99" position={[0, y, 0]} />)}
    {[0.9, 1.7, 2.5].map((y) => <Soft key={y} size={[1.4, 0.06, 0.8]} radius={0.02} color="#e8f8ff" position={[0, y, -0.02]} />)}
    <Tomato x={-0.2} y={2.68} />
    <Tomato x={0.18} y={2.67} />
    {[0, 1, 2].map((i) => <Ball key={i} r={0.1} color="#f6e6c9" position={[-0.2 + i * 0.22, 1.85, 0.1]} scale={[0.85, 1.15, 0.85]} />)}
    <pointLight position={[0, 2.3, 0.5]} color="#9fdcff" intensity={6} distance={4.5} />
    <group position={[-0.75, 0, 0.47]} rotation={[0, -door * 1.9, 0]}>
      <Soft size={[1.55, 3.7, 0.14]} color="#6fa3ad" position={[0.77, 1.85, 0]} />
    </group>
  </group>
);

/** مطبخ بالليل: غامق وهادي، والنور على الترابيزة */
export const Kitchen = ({door}: {door: number}) => (
  <group>
    <Soft size={[14, 0.1, 10]} radius={0.01} color="#3a2417" position={[0, -0.05, 0]} />
    <Soft size={[14, 8, 0.2]} radius={0.01} color="#2b3350" position={[0, 4, -2.6]} />
    {/* شباك على ليل */}
    <group position={[1.35, 3.1, -2.45]}>
      <Soft size={[1.5, 1.7, 0.06]} color="#2f5da8" glow={0.45} />
      <Ball r={0.17} color="#fff1c2" glow={1} position={[0.32, 0.42, 0.05]} scale={[1, 1, 0.3]} />
      {[-0.78, 0, 0.78].map((x) => <Soft key={x} size={[0.09, 1.78, 0.12]} color="#c9b99a" position={[x, 0, 0.04]} />)}
      {[-0.88, 0.88].map((y) => <Soft key={y} size={[1.66, 0.1, 0.16]} color="#c9b99a" position={[0, y, 0.04]} />)}
    </group>
    <Soft size={[1.9, 0.09, 0.42]} color={WOOD} position={[1.3, 4.4, -2.3]} />
    {['#d9a441', '#a8452f', '#4f8a5f', '#d9d2c0'].map((c, i) => (
      <Cyl key={c} top={0.14} bottom={0.16} h={0.32 + rand(i) * 0.2} seg={20} color={c} position={[0.65 + i * 0.43, 4.64, -2.3]} />
    ))}
    <Soft size={[2.3, 1.5, 0.8]} color={CABINET} position={[1.65, 0.75, -2.1]} />
    <Soft size={[2.45, 0.12, 0.92]} color="#d8cbb0" position={[1.65, 1.56, -2.1]} />
    <Cyl top={0.24} bottom={0.17} h={0.34} seg={20} color="#b5603a" position={[1.85, 1.78, -2.0]} />
    {Array.from({length: 7}, (_, i) => (
      <Ball key={i} r={0.17} color={i % 2 ? '#2f7d4a' : '#43995a'} position={[1.85 + Math.sin(i * 2.2) * 0.17, 2.0 + i * 0.07, -2.0 + Math.cos(i * 1.7) * 0.15]} scale={[1, 0.7, 1]} />
    ))}
    {/* لمبة متدلية */}
    <group position={[1.0, 4.3, -0.5]}>
      <Cyl top={0.012} bottom={0.012} h={2} color="#111111" position={[0, 1.2, 0]} />
      <Cyl top={0.1} bottom={0.42} h={0.32} seg={32} color="#e0913c" position={[0, 0.12, 0]} />
      <Ball r={0.13} color="#ffe3a8" glow={2.5} position={[0, -0.05, 0]} />
      <pointLight position={[0, -0.25, 0.2]} color="#ffbe6b" intensity={9} distance={6} />
    </group>
    <Fridge door={door} />
  </group>
);

/** الترابيزة اللي الأب قاعد عليها، ومحفظته */
export const Table = ({walletOpen}: {walletOpen: number}) => (
  <group>
    <Soft size={[3.6, 0.16, 1.35]} radius={0.06} color="#9c6238" position={[0, 1.12, 0.5]} />
    <Soft size={[3.3, 1.04, 0.12]} color={WOOD} position={[0, 0.52, 1.02]} />
    <group position={[-0.42, 1.24, 0.72]} rotation={[0, 0.25, 0]}>
      <Soft size={[0.46, 0.07, 0.3]} radius={0.03} color="#4a2a1c" />
      <group position={[0, 0.035, -0.15]} rotation={[-walletOpen * 2.1, 0, 0]}>
        <Soft size={[0.46, 0.05, 0.3]} radius={0.02} color="#5c3524" position={[0, 0, 0.15]} />
      </group>
    </group>
    <Cyl top={0.15} bottom={0.13} h={0.3} seg={24} color="#f1ead8" position={[-1.05, 1.35, 0.55]} />
  </group>
);
