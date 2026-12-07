import React, {useMemo} from 'react';
import * as THREE from 'three';
import {Cyl, Gem} from './lowpoly';

export type ZadoPose = {
  eyes: 'happy' | 'open' | 'wide';
  mouth: number; // 0 مقفول ← 1 مفتوح على الآخر
  squash: number; // موجب = منفعص
  armL: number;
  armR: number;
  blink: number;
  sway: number;
};

// نفس شكل زادو الأصلي: جسم موتشي أعرض من تحت
const PROFILE = [[0, 0.03], [0.4, 0.06], [0.68, 0.18], [0.82, 0.42], [0.77, 0.74], [0.62, 1.05], [0.37, 1.29], [0, 1.4]];
const GREEN = '#4fdca0';
const DARK = '#171c24';
const SEG = 14;

const Eye = ({side, pose}: {side: number; pose: ZadoPose}) => (
  <group position={[side * 0.26, 0.74, 0.74]} rotation={[-0.2, side * 0.3, 0]}>
    {pose.eyes === 'happy' ? (
      <mesh position={[0, -0.03, 0.03]}>
        <torusGeometry args={[0.1, 0.032, 8, 16, Math.PI]} />
        <meshBasicMaterial color={DARK} />
      </mesh>
    ) : (
      <group scale={[1, pose.blink * (pose.eyes === 'wide' ? 1.3 : 1), 1]}>
        {pose.eyes === 'wide' && <Gem r={0.14} detail={2} color="#ffffff" scale={[1, 1, 0.4]} />}
        <Gem r={pose.eyes === 'wide' ? 0.085 : 0.11} detail={2} color={DARK} rough={0.2} position={[0, 0, 0.045]} scale={[1, 1.15, 0.5]} />
        <mesh position={[0.035, 0.045, 0.115]}>
          <sphereGeometry args={[0.025, 8, 8]} />
          <meshBasicMaterial color="#ffffff" />
        </mesh>
      </group>
    )}
  </group>
);

export const Zado = ({pose}: {pose: ZadoPose}) => {
  const body = useMemo(
    () => new THREE.LatheGeometry(PROFILE.map(([x, y]) => new THREE.Vector2(x, y)), SEG, -Math.PI / SEG),
    [],
  );
  const s = pose.squash;
  return (
    <group scale={[1 + s * 0.5, 1 - s, 1 + s * 0.5]} rotation={[0, 0, pose.sway]}>
      <mesh geometry={body} castShadow receiveShadow>
        <meshStandardMaterial color={GREEN} roughness={0.45} flatShading emissive={GREEN} emissiveIntensity={0.12} />
      </mesh>
      {[-1, 1].map((side) => (
        <group key={side}>
          <Eye side={side} pose={pose} />
          <Gem r={0.11} color="#ff8fa3" position={[side * 0.46, 0.55, 0.66]} rotation={[0, side * 0.6, 0]} scale={[1, 0.6, 0.3]} />
          <Gem r={0.22} color={GREEN} position={[side * 0.36, 0.06, 0.42]} scale={[1, 0.55, 1.25]} />
          <group position={[side * 0.72, 0.58, 0.18]} rotation={[0, 0, side * (side < 0 ? pose.armL : pose.armR)]}>
            <Gem r={0.2} color={GREEN} position={[side * 0.2, 0, 0]} scale={[1.35, 0.75, 0.75]} />
          </group>
        </group>
      ))}
      <mesh position={[0, 0.52, 0.84]} rotation={[-0.05, 0, Math.PI]} scale={[1, 0.25 + pose.mouth * 1.1, 1]}>
        <circleGeometry args={[0.13, 14, 0, Math.PI]} />
        <meshBasicMaterial color="#5c1e2c" side={THREE.DoubleSide} />
      </mesh>
      <group position={[0, 1.38, 0]} rotation={[0, 0, -pose.sway * 2 + s * 1.5]}>
        <Cyl top={0.03} bottom={0.045} h={0.3} color="#2e8b4a" position={[0, 0.14, 0]} />
        {[-1, 1].map((side) => (
          <Gem key={side} r={0.2} color="#49c46a" position={[side * 0.18, 0.31, 0]} rotation={[0, 0, side * 0.45]} scale={[1, 0.34, 0.6]} />
        ))}
      </group>
    </group>
  );
};
