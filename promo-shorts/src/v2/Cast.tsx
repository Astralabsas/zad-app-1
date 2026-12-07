// ستايل Explainer 3D: أشكال مدورة ناعمة زي الصلصال، رأس كبير، جسم كامل. الرجلين على y=0.
import React, {useMemo} from 'react';
import * as THREE from 'three';
import {RoundedBoxGeometry} from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';

type V = [number, number, number];

export const Clay = ({color, rough = 0.55, sheen = 0.35}: {color: string; rough?: number; sheen?: number}) => (
  <meshPhysicalMaterial color={color} roughness={rough} sheen={sheen} sheenRoughness={0.8} sheenColor="#ffffff" />
);

export const Orb = ({r, color, p, s, rough}: {r: number; color: string; p?: V; s?: V; rough?: number}) => (
  <mesh castShadow receiveShadow position={p} scale={s}>
    <sphereGeometry args={[r, 48, 36]} />
    <Clay color={color} rough={rough} />
  </mesh>
);

export const Cap = ({r, len, color, p, rot, s}: {r: number; len: number; color: string; p?: V; rot?: V; s?: V}) => (
  <mesh castShadow receiveShadow position={p} rotation={rot} scale={s}>
    <capsuleGeometry args={[r, len, 12, 32]} />
    <Clay color={color} />
  </mesh>
);

export const Pill = ({size, radius = 0.1, color, p, rot, rough}: {size: V; radius?: number; color: string; p?: V; rot?: V; rough?: number}) => {
  const [w, h, d] = size;
  const geometry = useMemo(() => new RoundedBoxGeometry(w, h, d, 6, Math.min(radius, w / 2, h / 2, d / 2) * 0.98), [w, h, d, radius]);
  return (
    <mesh castShadow receiveShadow geometry={geometry} position={p} rotation={rot}>
      <Clay color={color} rough={rough} />
    </mesh>
  );
};

/** ذيل مخروطي ناعم للثوب والعباية */
const Gown = ({color, top, bottom, h, y}: {color: string; top: number; bottom: number; h: number; y: number}) => {
  const geometry = useMemo(() => {
    const pts = [[0, 0], [bottom * 0.92, 0], [bottom, 0.08], [(bottom + top) / 2, h * 0.55], [top, h * 0.9], [top * 0.6, h], [0, h]];
    return new THREE.LatheGeometry(pts.map(([x, yy]) => new THREE.Vector2(x, yy)), 64);
  }, [top, bottom, h]);
  return (
    <mesh castShadow receiveShadow geometry={geometry} position={[0, y, 0]} scale={[1, 1, 0.82]}>
      <Clay color={color} />
    </mesh>
  );
};

export type Look = {
  skin: string;
  outfit: string;
  accent: string;
  hair: string;
  cover?: 'shemagh' | 'hijab' | 'none';
  coverColor?: string;
  beard?: boolean;
  glasses?: boolean;
  puffs?: boolean;
  scale: number;
  head?: number;
};

export const LOOKS: Record<'dad' | 'mom' | 'fahd' | 'lulu' | 'teta', Look> = {
  dad: {skin: '#e8ab80', outfit: '#f7f4ec', accent: '#d9d2c2', hair: '#2b1b12', cover: 'shemagh', coverColor: '#c53a32', beard: true, scale: 1},
  mom: {skin: '#efb78c', outfit: '#6d4a7e', accent: '#e9c9a8', hair: '#2b1b12', cover: 'hijab', coverColor: '#8c5f95', scale: 0.93},
  fahd: {skin: '#e8ab80', outfit: '#f7f4ec', accent: '#d9d2c2', hair: '#2b1b12', cover: 'none', scale: 0.7, head: 1.12},
  lulu: {skin: '#efb78c', outfit: '#f2b035', accent: '#fff1cf', hair: '#3a2216', cover: 'none', puffs: true, scale: 0.6, head: 1.16},
  teta: {skin: '#dda57c', outfit: '#4f7458', accent: '#e8e0cc', hair: '#cfc8bd', cover: 'hijab', coverColor: '#ece6da', glasses: true, scale: 0.88},
};

const Eye = ({side}: {side: number}) => (
  <group position={[side * 0.23, 0.03, 0.56]} rotation={[0, side * 0.28, 0]}>
    <Orb r={0.115} color="#ffffff" s={[1, 1.18, 0.5]} rough={0.2} />
    <Orb r={0.078} color="#2a1a12" p={[-side * 0.012, -0.008, 0.045]} s={[1, 1.15, 0.5]} rough={0.1} />
    <mesh position={[0.028, 0.038, 0.095]}>
      <sphereGeometry args={[0.022, 12, 12]} />
      <meshBasicMaterial color="#ffffff" />
    </mesh>
    <Cap r={0.028} len={0.15} color="#2b1b12" p={[0, 0.2, 0.02]} rot={[0, 0, Math.PI / 2 - side * 0.12]} />
  </group>
);

export const Person = ({look, wave = false}: {look: Look; wave?: boolean}) => {
  const {skin, outfit, accent, hair, cover, coverColor = '#ffffff', beard, glasses, puffs, scale, head = 1} = look;
  return (
    <group scale={scale}>
      {[-1, 1].map((s) => <Pill key={s} size={[0.34, 0.2, 0.52]} radius={0.1} color="#6b4630" p={[s * 0.24, 0.1, 0.08]} />)}
      <Gown color={outfit} top={0.4} bottom={0.66} h={1.5} y={0.16} />
      <Pill size={[0.1, 0.7, 0.06]} radius={0.03} color={accent} p={[0, 1.2, 0.45]} rot={[-0.1, 0, 0]} />
      {[-1, 1].map((s) => {
        const up = wave && s === 1;
        return (
          <group key={s} position={[s * 0.45, 1.45, 0]} rotation={[0, 0, up ? s * 2.45 : s * 0.38]}>
            <Cap r={0.14} len={0.52} color={outfit} p={[0, -0.33, 0]} />
            <Orb r={0.15} color={skin} p={[0, -0.76, 0]} />
          </group>
        );
      })}
      <group position={[0, 2.27, 0]} scale={head}>
        <Orb r={0.66} color={skin} s={[1, 0.97, 0.94]} />
        {[-1, 1].map((s) => <Eye key={s} side={s} />)}
        <Orb r={0.085} color="#dc9a70" p={[0, -0.13, 0.64]} s={[1, 0.85, 0.8]} />
        {[-1, 1].map((s) => <Orb key={s} r={0.1} color="#f08f80" p={[s * 0.4, -0.17, 0.46]} s={[1, 0.65, 0.25]} />)}
        {beard && <Orb r={0.4} color={hair} p={[0, -0.3, 0.27]} s={[1.12, 0.78, 0.86]} />}
        <mesh position={[0, -0.29, beard ? 0.625 : 0.6]} rotation={[-0.2, 0, Math.PI]}>
          <torusGeometry args={[0.11, 0.026, 12, 28, Math.PI]} />
          <meshStandardMaterial color="#7a2b2b" />
        </mesh>
        {glasses && [-1, 1].map((s) => (
          <mesh key={s} position={[s * 0.23, 0.03, 0.66]} rotation={[0, s * 0.28, 0]}>
            <torusGeometry args={[0.17, 0.02, 12, 36]} />
            <meshStandardMaterial color="#c9a24a" metalness={0.6} roughness={0.3} />
          </mesh>
        ))}
        {cover === 'none' && (
          <>
            <mesh castShadow position={[0, 0.06, -0.05]} rotation={[-0.5, 0, 0]}>
              <sphereGeometry args={[0.7, 48, 32, 0, Math.PI * 2, 0, Math.PI * 0.44]} />
              <Clay color={hair} />
            </mesh>
            {!puffs && [-0.22, 0.04, 0.28].map((x, i) => <Orb key={x} r={0.19} color={hair} p={[x, 0.56 - i * 0.03, 0.3]} s={[1.1, 0.7, 1]} />)}
          </>
        )}
        {puffs && [-1, 1].map((s) => <Orb key={s} r={0.32} color={hair} p={[s * 0.6, 0.46, -0.1]} />)}
        {cover === 'hijab' && (
          <>
            {/* قبة مفتوحة من قدّام للوش، وذيل على الكتاف */}
            <mesh castShadow position={[0, 0.02, -0.03]} rotation={[-Math.PI / 2, 0, 0]}>
              <sphereGeometry args={[0.75, 64, 48, 0, Math.PI * 2, 0, Math.PI * 0.66]} />
              <meshPhysicalMaterial color={coverColor} roughness={0.6} side={THREE.DoubleSide} />
            </mesh>
            <mesh castShadow position={[0, 0, 0.2]}>
              <torusGeometry args={[0.66, 0.085, 20, 64]} />
              <Clay color={coverColor} />
            </mesh>
            <Orb r={0.56} color={coverColor} p={[0, -0.68, -0.08]} s={[1.15, 0.55, 0.95]} />
          </>
        )}
        {cover === 'shemagh' && (
          <>
            <mesh castShadow position={[0, 0.05, -0.04]} rotation={[-0.35, 0, 0]}>
              <sphereGeometry args={[0.72, 48, 32, 0, Math.PI * 2, 0, Math.PI * 0.4]} />
              <Clay color={coverColor} />
            </mesh>
            {[-1, 1].map((s) => <Pill key={s} size={[0.2, 1.15, 0.5]} radius={0.1} color={coverColor} p={[s * 0.68, -0.22, -0.14]} rot={[0, 0, s * 0.12]} />)}
            <Pill size={[1.25, 1.2, 0.18]} radius={0.09} color="#e6cfca" p={[0, -0.2, -0.58]} />
            {[0.42, 0.52].map((y) => (
              <mesh key={y} position={[0, y, -0.1]} rotation={[Math.PI / 2 - 0.3, 0, 0]}>
                <torusGeometry args={[0.56 - (y - 0.42) * 0.5, 0.036, 14, 64]} />
                <Clay color="#1b1613" />
              </mesh>
            ))}
          </>
        )}
      </group>
    </group>
  );
};
