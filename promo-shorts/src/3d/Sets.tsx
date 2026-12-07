// أماكن «يوم أبو فهد». الشخصيات نص جسم، فكل مكان له حاجة قدّامها (ترابيزة، تابلوه، عربية سوق، مكتب) سطحها على ارتفاع 1.2.
import React from 'react';
import {Ball, Cyl, Soft} from './lowpoly';
import {rand} from './math';

const Floor = ({color}: {color: string}) => <Soft size={[16, 0.1, 12]} radius={0.01} color={color} position={[0, -0.05, 0]} />;
const Wall = ({color}: {color: string}) => <Soft size={[16, 9, 0.2]} radius={0.01} color={color} position={[0, 4.5, -2.6]} />;

const Window = ({x, y, sky, sun, sunY = 0.4}: {x: number; y: number; sky: string; sun: string; sunY?: number}) => (
  <group position={[x, y, -2.45]}>
    <Soft size={[1.8, 2.0, 0.06]} color={sky} glow={0.55} />
    <Ball r={0.24} color={sun} glow={1.3} position={[0.35, sunY, 0.06]} scale={[1, 1, 0.3]} />
    {[-0.93, 0, 0.93].map((v) => <Soft key={v} size={[0.1, 2.1, 0.14]} color="#efe3c8" position={[v, 0, 0.05]} />)}
    {[-1.03, 1.03].map((v) => <Soft key={v} size={[1.96, 0.12, 0.18]} color="#efe3c8" position={[0, v, 0.05]} />)}
    {[-1.25, 1.25].map((v) => <Soft key={v} size={[0.4, 2.5, 0.12]} radius={0.1} color="#b8664a" position={[v, -0.05, 0.1]} />)}
  </group>
);

/** دلّة وفناجيل */
const Dallah = ({x}: {x: number}) => (
  <group position={[x, 1.2, 0.6]}>
    <Cyl top={0.1} bottom={0.19} h={0.3} seg={24} color="#d6a53a" position={[0, 0.16, 0]} />
    <Cyl top={0.05} bottom={0.11} h={0.18} seg={24} color="#d6a53a" position={[0, 0.4, 0]} />
    <Soft size={[0.28, 0.05, 0.05]} radius={0.02} color="#d6a53a" position={[0.18, 0.28, 0]} rotation={[0, 0, 0.7]} />
    {[0.4, 0.58].map((v) => <Cyl key={v} top={0.07} bottom={0.045} h={0.1} seg={20} color="#fbf7ee" position={[v, 0.06, 0.1]} />)}
  </group>
);

const LowTable = ({color = '#9c6238'}: {color?: string}) => (
  <group>
    <Soft size={[5.6, 0.16, 1.35]} radius={0.06} color={color} position={[0, 1.12, 0.5]} />
    <Soft size={[5.3, 1.04, 0.12]} color="#6d4127" position={[0, 0.52, 1.02]} />
  </group>
);

/** جلسة: مساند ونقشة سدو */
const Majlis = ({color}: {color: string}) => (
  <group position={[0, 0, -2.0]}>
    <Soft size={[6, 0.9, 0.8]} radius={0.2} color={color} position={[0, 1.0, 0]} />
    <Soft size={[6, 1.1, 0.35]} radius={0.16} color={color} position={[0, 1.85, -0.28]} />
    {Array.from({length: 19}, (_, i) => <Soft key={i} size={[0.16, 0.16, 0.04]} radius={0.01} color={i % 2 ? '#e9e0cc' : '#1d1a17'} position={[-2.7 + i * 0.3, 2.12, -0.08]} rotation={[0, 0, Math.PI / 4]} />)}
  </group>
);

export const Living = () => (
  <group>
    <Floor color="#c9a77d" />
    <Wall color="#efe0c4" />
    <Window x={1.5} y={3.6} sky="#9fd4ff" sun="#ffe27a" />
    <Majlis color="#9d3b32" />
    <LowTable />
    <Dallah x={-1.2} />
    <pointLight position={[1.4, 3.6, -1.4]} color="#ffe6a8" intensity={8} distance={6} />
  </group>
);

export const Evening = () => (
  <group>
    <Floor color="#6f4a33" />
    <Wall color="#8d5a55" />
    <Window x={1.5} y={3.6} sky="#ff9a4d" sun="#ffd27a" sunY={-0.55} />
    <Majlis color="#2f5d55" />
    <LowTable />
    <Dallah x={-1.3} />
    <group position={[-1.7, 3.9, -1.9]}>
      <Soft size={[0.34, 0.55, 0.34]} radius={0.08} color="#ffcf7a" glow={1.6} />
      <pointLight color="#ffbe6b" intensity={9} distance={6} />
    </group>
  </group>
);

/** من جوّه السيارة بالنهار: المباني والنخل بيعدّوا ورا */
export const Car = ({t}: {t: number}) => (
  <group>
    <Soft size={[30, 14, 0.1]} radius={0.01} color="#a8dcff" glow={0.5} position={[0, 5, -7]} />
    <Soft size={[30, 2.4, 0.1]} radius={0.01} color="#d9c49a" position={[0, 0.4, -6.4]} />
    {Array.from({length: 12}, (_, i) => {
      const x = ((((i * 2.3 - t * 3.2) % 27.6) + 27.6) % 27.6) - 13.8;
      const h = 1.4 + rand(i) * 2.2;
      return i % 3 === 0 ? (
        <group key={i} position={[x, 1.4, -5.4]}>
          <Cyl top={0.09} bottom={0.14} h={2.4} seg={8} color="#8a5a34" position={[0, 0.6, 0]} />
          {[0, 1, 2, 3, 4, 5].map((k) => <Soft key={k} size={[1.1, 0.12, 0.26]} radius={0.05} color="#3f8f4c" position={[Math.cos(k * 1.05) * 0.45, 1.85 - Math.abs(Math.cos(k * 1.05)) * 0.18, Math.sin(k * 1.05) * 0.45]} rotation={[0, -k * 1.05, -0.35]} />)}
        </group>
      ) : (
        <group key={i} position={[x, h / 2 + 1.2, -5.8]}>
          <Soft size={[1.5, h, 0.6]} radius={0.06} color={['#e8d3ae', '#d9b98c', '#f1e4cc'][i % 3]} />
          {[-0.35, 0.35].map((v) => <Soft key={v} size={[0.3, 0.42, 0.05]} color="#5d8fb0" position={[v, h / 4, 0.32]} />)}
        </group>
      );
    })}
    {/* سقف وأعمدة وكراسي */}
    <Soft size={[8, 0.55, 0.5]} radius={0.15} color="#3b3f47" position={[0, 4.75, -0.9]} />
    {[-2.35, 2.35].map((x) => <Soft key={x} size={[0.3, 4.2, 0.35]} radius={0.12} color="#3b3f47" position={[x, 2.7, -1.2]} rotation={[0, 0, x * 0.07]} />)}
    <Soft size={[6, 1.5, 0.35]} radius={0.15} color="#3b3f47" position={[0, 0.9, -1.55]} />
    {[-0.55, 1.2].map((x) => <Soft key={x} size={[1.2, 1.6, 0.35]} radius={0.3} color="#7a5a43" position={[x, 1.7, -1.35]} />)}
    {/* تابلوه ودركسيون */}
    <Soft size={[6, 0.7, 1.0]} radius={0.28} color="#262a31" position={[0, 0.9, 0.75]} />
    <group position={[-0.35, 1.28, 1.15]} rotation={[-1.05, 0, Math.sin(t * 1.3) * 0.12]}>
      <mesh castShadow>
        <torusGeometry args={[0.52, 0.065, 14, 48]} />
        <meshStandardMaterial color="#111318" roughness={0.5} />
      </mesh>
      <Soft size={[1.0, 0.1, 0.07]} color="#111318" />
    </group>
  </group>
);

export const Market = () => (
  <group>
    <Floor color="#e8e6e0" />
    <Wall color="#f4f2ec" />
    <Soft size={[9, 0.6, 0.1]} radius={0.05} color="#1f8a5f" position={[0, 5.4, -2.4]} />
    {[1.0, 2.2, 3.4, 4.6].map((y, row) => (
      <group key={y}>
        <Soft size={[9, 0.1, 0.6]} radius={0.02} color="#b9bec6" position={[0, y - 0.35, -2.2]} />
        {Array.from({length: 20}, (_, i) => {
          const color = ['#e8503a', '#f2b134', '#3f8fd1', '#57a35a', '#8d62b8', '#f27d45'][Math.floor(rand(row * 31 + i) * 6)];
          const h = 0.4 + rand(row * 7 + i) * 0.3;
          return i % 3 ? <Soft key={i} size={[0.32, h, 0.3]} radius={0.05} color={color} position={[-4.3 + i * 0.45, y - 0.3 + h / 2, -2.15]} /> : <Cyl key={i} top={0.15} bottom={0.15} h={h} seg={18} color={color} position={[-4.3 + i * 0.45, y - 0.3 + h / 2, -2.15]} />;
        })}
      </group>
    ))}
    {/* عربية السوق */}
    <group position={[0, 0, 0.8]}>
      {[1.18, 0.86, 0.54].map((y) => <Soft key={y} size={[4.4, 0.07, 0.1]} radius={0.03} color="#9aa3ad" position={[0, y, 0.35]} />)}
      {Array.from({length: 15}, (_, i) => <Soft key={i} size={[0.05, 0.75, 0.06]} radius={0.02} color="#9aa3ad" position={[-2.1 + i * 0.3, 0.85, 0.35]} />)}
      <Soft size={[4.4, 0.08, 0.9]} radius={0.03} color="#c3c9d1" position={[0, 1.12, -0.1]} />
      {[-1.4, -0.95].map((x, i) => <Cyl key={x} top={0.15} bottom={0.15} h={0.55} seg={18} color={i ? '#f2b134' : '#e9eef5'} position={[x, 1.43, -0.1]} />)}
    </group>
  </group>
);

export const KidRoom = () => (
  <group>
    <Floor color="#b98a5e" />
    <Wall color="#bfe0d6" />
    <Window x={-1.5} y={3.7} sky="#ffd9a0" sun="#ffb347" sunY={-0.1} />
    <Soft size={[1.9, 0.1, 0.45]} color="#8a5a34" position={[1.4, 3.9, -2.3]} />
    {['#e8503a', '#3f8fd1', '#f2b134', '#57a35a', '#8d62b8'].map((c, i) => <Soft key={c} size={[0.2, 0.55 + rand(i) * 0.2, 0.32]} radius={0.02} color={c} position={[0.7 + i * 0.25, 4.25, -2.3]} />)}
    <Ball r={0.3} color="#f27d45" position={[1.9, 4.25, -2.25]} />
    <Soft size={[2.2, 1.1, 0.9]} radius={0.2} color="#4d79c7" position={[1.8, 0.8, -1.9]} />
    <Soft size={[0.8, 0.35, 0.6]} radius={0.15} color="#f4f1ea" position={[2.3, 1.5, -1.85]} />
    <LowTable color="#d9a766" />
    {[0, 1, 2].map((i) => <Soft key={i} size={[0.55, 0.08, 0.4]} radius={0.02} color={['#3f8fd1', '#e8503a', '#57a35a'][i]} position={[-1.35, 1.24 + i * 0.085, 0.55]} rotation={[0, i * 0.25, 0]} />)}
  </group>
);

export type Light = {sky: string; ground: string; fill: number; sun: string; sunPower: number; rim: string; rimPower: number; background: string};
export const MORNING: Light = {sky: '#dcefff', ground: '#a98a66', fill: 1.15, sun: '#fff0cf', sunPower: 2.2, rim: '#ffd59a', rimPower: 0.9, background: '#cfe8ff'};
export const NOON: Light = {sky: '#e8f5ff', ground: '#b9a88a', fill: 1.2, sun: '#ffffff', sunPower: 2.0, rim: '#bfe2ff', rimPower: 0.8, background: '#a8dcff'};
export const MALL: Light = {sky: '#ffffff', ground: '#c9c4bb', fill: 1.35, sun: '#fff8ee', sunPower: 1.5, rim: '#dfeaff', rimPower: 0.6, background: '#f4f2ec'};
export const AFTERNOON: Light = {sky: '#fff0d8', ground: '#8f6a4a', fill: 0.95, sun: '#ffc987', sunPower: 2.1, rim: '#8fc7ff', rimPower: 0.8, background: '#bfe0d6'};
export const MAGHRIB: Light = {sky: '#ffe0c8', ground: '#4a3430', fill: 0.95, sun: '#ffc794', sunPower: 1.8, rim: '#8f9bff', rimPower: 1.2, background: '#5a3140'};
