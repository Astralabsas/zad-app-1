import React from 'react';
import {Ball, Cyl, Soft} from './lowpoly';

export const Phone = () => (
  <group>
    <Soft size={[0.28, 0.52, 0.05]} radius={0.03} color="#14171f" />
    <Soft size={[0.23, 0.44, 0.01]} radius={0.004} color="#7fd8ff" glow={0.7} position={[0, 0, 0.03]} />
  </group>
);

export const Spoon = () => (
  <group rotation={[1.3, 0, 0]}>
    <Cyl top={0.025} bottom={0.025} h={0.4} seg={10} color="#d7dbe0" position={[0, 0.12, 0]} />
    <Ball r={0.08} color="#d7dbe0" position={[0, 0.34, 0]} scale={[1, 1.3, 0.5]} />
  </group>
);

/** طاسة شكشوكة، full = لسه فيها أكل */
export const Pan = ({full}: {full: boolean}) => (
  <group>
    <Cyl top={0.46} bottom={0.4} h={0.14} seg={32} color="#2b2f36" />
    <Soft size={[0.5, 0.07, 0.11]} radius={0.03} color="#1d2026" position={[-0.66, 0.02, 0]} />
    {full ? (
      <group position={[0, 0.075, 0]}>
        <Cyl top={0.4} bottom={0.4} h={0.03} seg={32} color="#c9381f" />
        {[[-0.15, 0.08], [0.17, -0.07]].map(([x, z]) => (
          <group key={x} position={[x, 0.025, z]}>
            <Cyl top={0.13} bottom={0.14} h={0.025} seg={20} color="#fff6e6" />
            <Ball r={0.065} color="#ffbf24" glow={0.2} position={[0, 0.015, 0]} scale={[1, 0.6, 1]} />
          </group>
        ))}
        {[[0.02, -0.2], [-0.02, 0.24], [0.25, 0.14]].map(([x, z]) => <Ball key={x} r={0.035} color="#3f9b4f" position={[x, 0.03, z]} />)}
      </group>
    ) : (
      <Cyl top={0.4} bottom={0.4} h={0.01} seg={32} color="#7a2a18" position={[0, 0.07, 0]} />
    )}
  </group>
);
