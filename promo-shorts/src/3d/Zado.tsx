import React, {useMemo} from 'react';
import * as THREE from 'three';
import {Ball, Cyl} from './lowpoly';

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
const PROFILE: [number, number][] = [[0, 0.03], [0.42, 0.05], [0.7, 0.17], [0.83, 0.42], [0.79, 0.73], [0.64, 1.05], [0.4, 1.29], [0.2, 1.38], [0, 1.41]];
const GREEN = '#43d394';
const DARK = '#171c24';

const Eye = ({side, pose}: {side: number; pose: ZadoPose}) => (
  <group position={[side * 0.26, 0.76, 0.75]} rotation={[-0.22, side * 0.3, 0]}>
    {pose.eyes === 'happy' ? (
      <mesh position={[0, -0.03, 0.04]}>
        <torusGeometry args={[0.1, 0.032, 12, 24, Math.PI]} />
        <meshBasicMaterial color={DARK} />
      </mesh>
    ) : (
      <group scale={[1, pose.blink * (pose.eyes === 'wide' ? 1.3 : 1), 1]}>
        {pose.eyes === 'wide' && <Ball r={0.14} color="#ffffff" glow={0.2} scale={[1, 1, 0.4]} />}
        <Ball r={pose.eyes === 'wide' ? 0.085 : 0.11} color={DARK} rough={0.15} position={[0, 0, 0.05]} scale={[1, 1.15, 0.5]} />
        <mesh position={[0.035, 0.045, 0.12]}>
          <sphereGeometry args={[0.026, 12, 12]} />
          <meshBasicMaterial color="#ffffff" />
        </mesh>
      </group>
    )}
  </group>
);

export const Zado = ({pose}: {pose: ZadoPose}) => {
  const body = useMemo(() => new THREE.LatheGeometry(PROFILE.map(([x, y]) => new THREE.Vector2(x, y)), 64), []);
  const s = pose.squash;
  return (
    <group scale={[1 + s * 0.5, 1 - s, 1 + s * 0.5]} rotation={[0, 0, pose.sway]}>
      <mesh geometry={body} castShadow>
        <meshStandardMaterial color={GREEN} roughness={0.35} emissive={GREEN} emissiveIntensity={0.1} />
      </mesh>
      {[-1, 1].map((side) => (
        <group key={side}>
          <Eye side={side} pose={pose} />
          <Ball r={0.11} color="#ff8fa3" glow={0.15} position={[side * 0.47, 0.56, 0.665]} rotation={[0, side * 0.62, 0]} scale={[1, 0.6, 0.3]} />
          <Ball r={0.22} color={GREEN} position={[side * 0.36, 0.08, 0.44]} scale={[1, 0.55, 1.25]} />
          <group position={[side * 0.72, 0.6, 0.18]} rotation={[0, 0, side * (side < 0 ? pose.armL : pose.armR)]}>
            <Ball r={0.2} color={GREEN} position={[side * 0.2, 0, 0]} scale={[1.35, 0.75, 0.75]} />
          </group>
        </group>
      ))}
      <mesh position={[0, 0.54, 0.845]} rotation={[-0.05, 0, Math.PI]} scale={[1, 0.25 + pose.mouth * 1.1, 1]}>
        <circleGeometry args={[0.13, 32, 0, Math.PI]} />
        <meshBasicMaterial color="#5c1e2c" side={THREE.DoubleSide} />
      </mesh>
      <group position={[0, 1.39, 0]} rotation={[0, 0, -pose.sway * 2 + s * 1.5]}>
        <Cyl top={0.03} bottom={0.045} h={0.3} seg={16} color="#2e8b4a" position={[0, 0.14, 0]} />
        {[-1, 1].map((side) => (
          <Ball key={side} r={0.2} color="#55cf73" position={[side * 0.18, 0.31, 0]} rotation={[0, 0, side * 0.45]} scale={[1, 0.3, 0.6]} />
        ))}
      </group>
    </group>
  );
};
