import React from 'react';
import {Box, Cyl, Gem} from './lowpoly';
import {rand} from './math';

const WOOD = '#9a5f38';
const CREAM = '#efe3c8';

const Tomato = ({x, y}: {x: number; y: number}) => (
  <group position={[x, y, 0.05]}>
    <Gem r={0.15} color="#e8503a" scale={[1, 0.85, 1]} />
    <Cyl top={0.01} bottom={0.06} h={0.07} seg={5} color="#3e8f4c" position={[0, 0.14, 0]} />
  </group>
);

/** تلاجة مفتوحة: فيها بيض وطماطم بس */
const Fridge = ({door}: {door: number}) => (
  <group position={[-1.3, 0, -1.25]} rotation={[0, 0.28, 0]}>
    <Box size={[1.5, 3.6, 0.1]} color="#d8ecee" glow={0.35} position={[0, 1.8, -0.45]} />
    {[-0.75, 0.75].map((x) => <Box key={x} size={[0.12, 3.6, 0.95]} color="#7fb7ad" position={[x, 1.8, 0]} />)}
    {[0.1, 3.55].map((y) => <Box key={y} size={[1.62, 0.2, 0.95]} color="#7fb7ad" position={[0, y, 0]} />)}
    {[0.9, 1.7, 2.5].map((y) => <Box key={y} size={[1.4, 0.06, 0.8]} color="#f2fbfc" position={[0, y, -0.02]} />)}
    <Tomato x={-0.3} y={2.67} />
    <Tomato x={0.05} y={2.66} />
    {[0, 1, 2].map((i) => <Gem key={i} r={0.1} color="#f6e6c9" position={[-0.25 + i * 0.22, 1.85, 0.1]} scale={[0.85, 1.15, 0.85]} />)}
    <Cyl top={0.1} bottom={0.14} h={0.4} color="#f4f4f0" position={[0.4, 1.12, 0]} />
    <pointLight position={[0, 2.3, 0.35]} color="#cfefff" intensity={4} distance={4} />
    <group position={[-0.75, 0, 0.47]} rotation={[0, -door * 1.9, 0]}>
      <Box size={[1.55, 3.6, 0.14]} color="#8fc4ba" position={[0.77, 1.8, 0]} />
      <Box size={[0.09, 1.2, 0.12]} color="#e7e2d5" position={[1.35, 2.1, 0.12]} />
    </group>
  </group>
);

export const Kitchen = ({door}: {door: number}) => (
  <group>
    {Array.from({length: 11}, (_, i) => (
      <Box key={i} size={[0.98, 0.1, 9]} color={i % 2 ? WOOD : '#8c5431'} position={[-5 + i, -0.05, 0]} />
    ))}
    <Box size={[14, 8, 0.2]} color="#c97b52" position={[0, 4, -2.3]} />
    <Box size={[14, 1.3, 0.1]} color="#2f6b57" position={[0, 0.65, -2.15]} />
    {/* شباك بغروب */}
    <group position={[1.35, 3.35, -2.15]}>
      <Box size={[1.7, 1.9, 0.08]} color="#ff9f5a" glow={0.35} />
      <Box size={[1.9, 0.14, 0.16]} color={CREAM} position={[0, 0.98, 0]} />
      <Box size={[1.9, 0.18, 0.3]} color={CREAM} position={[0, -0.98, 0]} />
      {[-0.9, 0, 0.9].map((x) => <Box key={x} size={[0.1, 1.95, 0.14]} color={CREAM} position={[x, 0, 0]} />)}
    </group>
    {/* رف وبرطمانات */}
    <Box size={[2.2, 0.1, 0.45]} color={WOOD} position={[1.2, 4.75, -2.0]} />
    {['#d9a441', '#8a3b2a', '#4f8a5f', '#d9d2c0'].map((c, i) => (
      <Cyl key={c} top={0.15} bottom={0.18} h={0.35 + rand(i) * 0.2} color={c} position={[0.45 + i * 0.5, 5.0, -2.0]} />
    ))}
    {/* رخامة */}
    <Box size={[2.3, 1.15, 0.8]} color="#3d7a63" position={[1.65, 0.57, -1.7]} />
    <Box size={[2.45, 0.12, 0.92]} color={CREAM} position={[1.65, 1.2, -1.7]} />
    <Cyl top={0.3} bottom={0.22} h={0.28} color="#b5651d" position={[1.9, 1.4, -1.65]} />
    {/* زرع */}
    <group position={[2.0, 0, -0.9]}>
      <Cyl top={0.3} bottom={0.22} h={0.55} color="#b25a38" position={[0, 0.27, 0]} />
      {Array.from({length: 7}, (_, i) => (
        <Gem key={i} r={0.28} detail={0} color={i % 2 ? '#2f7d4a' : '#43995a'} position={[Math.sin(i * 2.2) * 0.22, 0.75 + i * 0.11, Math.cos(i * 1.7) * 0.2]} scale={[1, 0.65, 1]} />
      ))}
    </group>
    <Fridge door={door} />
  </group>
);

/** الكرسي اللي زادو بينزل عليه */
export const Stool = () => (
  <group position={[0.78, 0, 0.65]}>
    <Cyl top={0.62} bottom={0.55} h={0.14} seg={9} color="#c98a4b" position={[0, 1.0, 0]} />
    {[0, 1, 2, 3].map((i) => (
      <Cyl key={i} top={0.07} bottom={0.06} h={0.95} color="#6e4026" position={[Math.cos(i * 1.57 + 0.78) * 0.38, 0.47, Math.sin(i * 1.57 + 0.78) * 0.38]} />
    ))}
  </group>
);
