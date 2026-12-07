import React from 'react';
import {Arm, Face, type DadPose} from './Dad';
import {Soft} from './lowpoly';

const SKIN = '#eab187';
const HIJAB = '#8a4a7d';
const CARDIGAN = '#c65a38';

export const Sara = ({pose, hijab = HIJAB, dress = CARDIGAN, front = '#f3e6cf', glasses = false}: {pose: DadPose; hijab?: string; dress?: string; front?: string; glasses?: boolean}) => (
  <group position={[0, 1.0, 0]} rotation={[pose.lean, 0, 0]}>
    <group position={[0, -1.0, 0]}>
      <Soft size={[0.98, 1.5, 0.6]} radius={0.24} color={dress} position={[0, 1.45, 0]} />
      <Soft size={[0.36, 1.1, 0.1]} radius={0.05} color={front} position={[0, 1.5, 0.29]} />
      <group scale={[0.92, 1, 1]}>
        <Arm side={-1} a={pose.armL} color={dress} />
        <Arm side={1} a={pose.armR} color={dress} />
      </group>
      <group position={[0, 2.18, 0]} rotation={[pose.headNod, pose.headYaw, pose.headTilt]}>
        <group position={[0, 0.54, 0]}>
          <Soft size={[0.92, 0.98, 0.94]} radius={0.28} color={SKIN} />
          {/* الحجاب: فوق، ورا، جنبين، وتحت الدقن */}
          <Soft size={[1.08, 0.3, 1.0]} radius={0.15} color={hijab} position={[0, 0.49, -0.07]} />
          <Soft size={[1.08, 1.12, 0.4]} radius={0.18} color={hijab} position={[0, 0.02, -0.36]} />
          {[-1, 1].map((side) => <Soft key={side} size={[0.18, 1.06, 0.78]} radius={0.09} color={hijab} position={[side * 0.49, -0.02, -0.04]} />)}
          <Soft size={[1.04, 0.24, 0.86]} radius={0.12} color={hijab} position={[0, -0.55, 0.02]} />
          <group scale={[0.9, 0.95, 0.94]}>
            <Face pose={pose} />
          </group>
          {glasses && [-1, 1].map((side) => (
            <mesh key={side} position={[side * 0.22, 0.04, 0.56]}>
              <torusGeometry args={[0.16, 0.018, 10, 28]} />
              <meshStandardMaterial color="#c9a24a" />
            </mesh>
          ))}
        </group>
      </group>
      <Soft size={[1.1, 0.5, 0.66]} radius={0.2} color={hijab} position={[0, 2.08, -0.02]} />
    </group>
  </group>
);
