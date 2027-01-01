// أماكن شقة العيلة المصرية والسوبرماركت (بتترسم في طبقة الخلفية).
import React from 'react';
import {Box} from '../diorama/Majlis';
import type {SetName} from './story';

type V = [number, number, number];

const Floor = ({color}: {color: string}) => (
  <mesh rotation={[-Math.PI / 2, 0, 0]} receiveShadow>
    <planeGeometry args={[16, 16]} />
    <meshStandardMaterial color={color} roughness={0.9} />
  </mesh>
);
const Wall = ({color}: {color: string}) => <Box at={[0, 3.5, -2.3]} size={[14, 7, 0.2]} color={color} />;
const Ball = ({at, r, color}: {at: V; r: number; color: string}) => (
  <mesh position={at} castShadow>
    <sphereGeometry args={[r, 18, 14]} />
    <meshStandardMaterial color={color} roughness={0.6} />
  </mesh>
);

/** شباك على عماير القاهرة */
const Window = ({at, night}: {at: V; night?: boolean}) => (
  <group position={at}>
    <mesh><planeGeometry args={[1.2, 1.3]} /><meshBasicMaterial color={night ? '#1d2748' : '#a9d4ee'} /></mesh>
    {([[-0.4, 0.55], [-0.08, 0.85], [0.28, 0.45], [0.5, 0.7]] as const).map(([x, h], i) => (
      <group key={x} position={[x, -0.65 + h / 2, 0.01]}>
        <mesh><planeGeometry args={[0.26, h]} /><meshBasicMaterial color={night ? '#2e3a63' : i % 2 ? '#d9b48a' : '#c99a72'} /></mesh>
        <mesh position={[0, h / 2 - 0.12, 0.01]}><planeGeometry args={[0.09, 0.09]} /><meshBasicMaterial color={night ? '#ffd76a' : '#6d5a48'} /></mesh>
      </group>
    ))}
    {night ? <mesh position={[0.33, 0.4, 0.02]}><circleGeometry args={[0.1, 24]} /><meshBasicMaterial color="#fff4cc" /></mesh> : null}
    {[-0.63, 0, 0.63].map((x) => <Box key={x} at={[x, 0, 0.04]} size={[0.06, 1.38, 0.06]} color="#f4efe4" />)}
    {[-0.68, 0.68].map((y) => <Box key={y} at={[0, y, 0.04]} size={[1.34, 0.08, 0.1]} color="#f4efe4" />)}
  </group>
);

const Chandelier = ({y}: {y: number}) => (
  <group position={[0, y, -1.6]}>
    <Box at={[0, 0.3, 0]} size={[0.04, 0.5, 0.04]} color="#c9a15a" />
    <Box at={[0, 0.05, 0]} size={[0.9, 0.05, 0.05]} color="#c9a15a" />
    {[-0.45, -0.15, 0.15, 0.45].map((x) => <Ball key={x} at={[x, -0.06, 0]} r={0.08} color="#fff1c4" />)}
  </group>
);

const Salon = ({night}: {night?: boolean}) => (
  <group>
    <Floor color={night ? '#7a5a48' : '#b98a62'} />
    <Wall color={night ? '#8f8bab' : '#e8cdb4'} />
    <Window at={[-1.15, 2.2, -2.18]} night={night} />
    <Chandelier y={3.5} />
    {/* صورة العيلة وساعة الحيطة */}
    <Box at={[0.9, 2.45, -2.17]} size={[0.8, 0.62, 0.05]} color="#c9a15a" />
    <Box at={[0.9, 2.45, -2.13]} size={[0.66, 0.48, 0.02]} color="#7d9fa8" />
    <mesh position={[1.75, 2.9, -2.16]}><circleGeometry args={[0.2, 32]} /><meshBasicMaterial color="#fbf6ea" /></mesh>
    <Box at={[1.75, 2.96, -2.14]} size={[0.025, 0.13, 0.01]} color="#241726" />
    <Box at={[1.8, 2.9, -2.14]} size={[0.11, 0.025, 0.01]} color="#241726" />
    {/* كنبة الصالون المدهّبة */}
    <Box at={[0, 0.35, -1.8]} size={[3.6, 0.45, 0.8]} color="#7a2f45" />
    <Box at={[0, 0.98, -2.08]} size={[3.4, 0.85, 0.2]} color="#8c3a52" />
    <Box at={[0, 1.45, -2.06]} size={[3.5, 0.09, 0.18]} color="#c9a15a" />
    {[-1.85, 1.85].map((x) => <Box key={x} at={[x, 0.65, -1.75]} size={[0.25, 0.75, 0.85]} color="#c9a15a" />)}
    {[-1.2, 1.2].map((x) => <Ball key={x} at={[x, 0.72, -1.6]} r={0.2} color="#e8c45a" />)}
  </group>
);

const Kitchen = () => (
  <group>
    <Floor color="#cbb79a" />
    <Wall color="#dfe9e2" />
    {Array.from({length: 6}, (_, row) => <Box key={row} at={[0, 1.2 + row * 0.35, -2.18]} size={[14, 0.015, 0.02]} color="#b4c6bc" />)}
    {Array.from({length: 21}, (_, i) => <Box key={i} at={[-3.5 + i * 0.35, 2.1, -2.18]} size={[0.015, 1.9, 0.02]} color="#b4c6bc" />)}
    {/* رخامة ودواليب */}
    <Box at={[-1.65, 0.45, -1.85]} size={[2.4, 0.9, 0.6]} color="#2f6a62" />
    <Box at={[-1.65, 0.93, -1.82]} size={[2.5, 0.08, 0.68]} color="#efe6d6" />
    <Box at={[-1.65, 3.1, -2.05]} size={[2.4, 0.75, 0.35]} color="#2f6a62" />
    {[-2.25, -1.65, -1.05].map((x) => <Box key={x} at={[x, 3.1, -1.86]} size={[0.03, 0.6, 0.02]} color="#e8c45a" />)}
    <Box at={[-1.2, 1.1, -1.8]} size={[0.5, 0.26, 0.4]} color="#c0453a" />
    <Box at={[-1.2, 1.26, -1.8]} size={[0.56, 0.05, 0.44]} color="#8a2a24" />
    {/* التلاجة مفتوحة وشبه فاضية */}
    <group position={[0.08, 0, -1.9]}>
      <Box at={[0, 1.15, 0]} size={[0.95, 2.3, 0.5]} color="#f3f1ec" />
      <Box at={[0, 1.2, 0.26]} size={[0.8, 1.9, 0.02]} color="#cfe6f0" />
      {[0.65, 1.15, 1.65].map((y) => <Box key={y} at={[0, y, 0.32]} size={[0.8, 0.03, 0.14]} color="#9db8c4" />)}
      {[-0.22, -0.08].map((x) => <Ball key={x} at={[x, 1.73, 0.34]} r={0.07} color="#f6e3c4" />)}
      <Box at={[0.15, 1.24, 0.34]} size={[0.24, 0.14, 0.1]} color="#ffd966" />
      {[-0.15, -0.09, -0.03].map((x) => <Box key={x} at={[x, 0.76, 0.34]} size={[0.025, 0.2, 0.025]} color="#4f8f4c" />)}
      <Box at={[0.66, 1.15, 0.35]} size={[0.28, 2.3, 0.08]} color="#e4e1da" />
    </group>
  </group>
);

const GOODS = ['#d9534f', '#f0ad4e', '#5cb85c', '#4a90d9', '#9b6bc4', '#e8c45a'];
const Product = ({x, y, can, color}: {x: number; y: number; can: boolean; color: string}) => {
  const h = can ? 0.24 : 0.38;
  return (
    <group position={[x, y + h / 2, -1.95]}>
      {can ? (
        <mesh><cylinderGeometry args={[0.1, 0.1, h, 20]} /><meshStandardMaterial color={color} roughness={0.5} /></mesh>
      ) : (
        <Box at={[0, 0, 0]} size={[0.2, h, 0.2]} color={color} />
      )}
      <Box at={[0, 0, 0.11]} size={[0.13, h * 0.36, 0.01]} color="#fbf6ea" />
    </group>
  );
};

const Market = () => (
  <group>
    <Floor color="#d9d6cf" />
    <Wall color="#eef1ec" />
    <Box at={[0, 3.75, -2.15]} size={[4, 0.4, 0.05]} color="#2f8a5b" />
    {[0.35, 1.05, 1.75, 2.45, 3.15].map((y, row) => (
      <group key={y}>
        <Box at={[0, y - 0.04, -1.95]} size={[4.6, 0.06, 0.45]} color="#8f969c" />
        {Array.from({length: 17}, (_, i) => (
          <Product key={i} x={-2.1 + i * 0.26} y={y} can={(Math.floor(i / 3) + row) % 2 === 0} color={GOODS[(Math.floor(i / 3) * 5 + row * 2) % GOODS.length]} />
        ))}
      </group>
    ))}
  </group>
);

export const SetView = ({name}: {name: SetName}) => {
  if (name === 'kitchen') return <Kitchen />;
  if (name === 'market') return <Market />;
  return <Salon night={name === 'night'} />;
};

/** السفرة قدام العيلة (في طبقة الشخصيات عشان تغطي رجليهم) */
export const DiningTable = ({food}: {food: boolean}) => (
  <group position={[0, 0, 0.05]}>
    <Box at={[0, 0.6, 0]} size={[2.7, 0.07, 0.7]} color="#7a4a2a" />
    {/* مفرش لحد الأرض */}
    <Box at={[0, 0.29, 0.34]} size={[2.72, 0.58, 0.03]} color="#f3ead8" />
    <Box at={[0, 0.4, 0.36]} size={[2.72, 0.05, 0.01]} color="#2f6a62" />
    {food ? (
      <group position={[0, 0.65, 0]}>
        <Box at={[0, 0, 0]} size={[0.5, 0.04, 0.3]} color="#4a4a52" />
        {[-0.14, 0, 0.14].map((x) => <Ball key={x} at={[x, 0.05, 0]} r={0.055} color="#b9722e" />)}
        <Box at={[0.62, 0, 0.05]} size={[0.3, 0.04, 0.24]} color="#f4f1ea" />
        <Ball at={[0.62, 0.03, 0.05]} r={0.07} color="#fbf6e6" />
        <Box at={[-0.62, 0, 0.05]} size={[0.26, 0.04, 0.22]} color="#e8e3d8" />
        {([[-0.68, '#d9534f'], [-0.62, '#5cb85c'], [-0.56, '#d9534f']] as const).map(([x, c]) => <Ball key={x} at={[x, 0.045, 0.07]} r={0.035} color={c} />)}
      </group>
    ) : null}
  </group>
);
