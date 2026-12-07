import React from 'react';
import {Box, Cyl, Gem} from './lowpoly';

export type DadPose = {
  headYaw: number;
  headTilt: number;
  look: number; // اتجاه العين: -1 شمال، 1 يمين
  browUp: number;
  eyeWide: number;
  mouthOpen: number;
  smile: number;
  /** [رفع للجنب، لقدّام، تني الكوع] */
  armL: [number, number, number];
  armR: [number, number, number];
  lean: number;
  blink: number;
};

const SKIN = '#e8ad7e';
const SWEATER = '#4a70bd';
const HAIR = '#4a2f20';

const Arm = ({side, a}: {side: number; a: DadPose['armL']}) => (
  <group position={[side * 0.5, 2.0, 0]} rotation={[-a[1], 0, side * a[0]]}>
    <Gem r={0.19} color={SWEATER} />
    <Cyl top={0.16} bottom={0.13} h={0.6} color={SWEATER} position={[0, -0.28, 0]} />
    <group position={[0, -0.56, 0]} rotation={[-a[2], 0, 0]}>
      <Cyl top={0.13} bottom={0.11} h={0.52} color={SWEATER} position={[0, -0.24, 0]} />
      <Gem r={0.15} color={SKIN} position={[0, -0.58, 0]} scale={[0.9, 1.15, 0.7]} />
    </group>
  </group>
);

export const Dad = ({pose}: {pose: DadPose}) => (
  <group>
    {[-1, 1].map((side) => (
      <group key={side}>
        <Cyl top={0.2} bottom={0.15} h={1.0} color="#4a4f5c" position={[side * 0.22, 0.58, 0]} />
        <Box size={[0.3, 0.16, 0.5]} color="#8a4b32" position={[side * 0.24, 0.08, 0.1]} />
      </group>
    ))}
    <group position={[0, 1.05, 0]} rotation={[pose.lean, 0, 0]}>
      <group position={[0, -1.05, 0]}>
        <Cyl top={0.48} bottom={0.43} h={1.1} seg={8} color={SWEATER} position={[0, 1.6, 0]} scale={[1.1, 1, 0.75]} />
        <Cyl top={0.2} bottom={0.28} h={0.12} color="#e9dcc4" position={[0, 2.18, 0]} />
        <Arm side={-1} a={pose.armL} />
        <Arm side={1} a={pose.armR} />
        <group position={[0, 2.32, 0]} rotation={[0, pose.headYaw, pose.headTilt]}>
          <Cyl top={0.14} bottom={0.15} h={0.2} color={SKIN} />
          <group position={[0, 0.5, 0]}>
            <Gem r={0.55} color={SKIN} scale={[0.95, 1.05, 0.92]} />
            {/* شعر ودقن */}
            <Gem r={0.56} color={HAIR} position={[0, 0.2, -0.13]} scale={[1.02, 0.84, 0.92]} />
            <Gem r={0.22} color={HAIR} position={[0.1, 0.56, 0.22]} rotation={[0, 0, -0.3]} scale={[1.5, 0.65, 1]} />
            <Gem r={0.36} color={HAIR} position={[0, -0.38, 0.15]} scale={[1.15, 0.58, 0.95]} />
            <Gem r={0.11} detail={0} color="#cb8a5e" position={[0, -0.04, 0.54]} scale={[0.9, 1.1, 1]} />
            {[-1, 1].map((side) => (
              <group key={side}>
                <Gem r={0.13} color={SKIN} position={[side * 0.54, -0.02, 0]} scale={[0.6, 1, 0.7]} />
                <group position={[side * 0.19, 0.07, 0.48]} scale={[1, pose.blink, 1]}>
                  <Gem r={0.095 + pose.eyeWide * 0.025} detail={2} color="#ffffff" scale={[1, 1.1, 0.45]} />
                  <Gem r={0.052} detail={2} color="#20140e" position={[pose.look * 0.05, 0, 0.06]} scale={[1, 1, 0.5]} />
                </group>
                <Box size={[0.24, 0.065, 0.07]} color={HAIR} position={[side * 0.2, 0.24 + pose.browUp * 0.09, 0.57]} rotation={[0, side * 0.2, side * (pose.browUp * 0.25 - 0.12)]} />
              </group>
            ))}
            {pose.smile > 0.5 ? (
              <mesh position={[0, -0.19, 0.57]} rotation={[0, 0, Math.PI]}>
                <circleGeometry args={[0.14, 12, 0, Math.PI]} />
                <meshBasicMaterial color="#fff4ea" />
              </mesh>
            ) : (
              <Gem r={0.1} detail={1} color="#5a1f24" position={[0, -0.24, 0.53]} scale={[1.15 - pose.mouthOpen * 0.3, 0.25 + pose.mouthOpen, 0.45]} />
            )}
          </group>
        </group>
      </group>
    </group>
  </group>
);
