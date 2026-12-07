import React from 'react';
import {Soft} from './lowpoly';

/** [رفع للجنب، لقدّام، تني الكوع لقدّام، تني الكوع للداخل] */
export type ArmPose = [number, number, number, number];
export type DadPose = {
  headYaw: number;
  headTilt: number;
  headNod: number;
  look: number; // اتجاه العين: -1 شمال، 1 يمين
  browUp: number;
  eyeWide: number;
  mouthOpen: number;
  smile: number;
  armL: ArmPose;
  armR: ArmPose;
  lean: number;
  blink: number;
};

const SKIN = '#eab187';
const HOODIE = '#2f62c9';
const HAIR = '#3a2318';
const DARK = '#1c1410';

export const Arm = ({side, a, color = HOODIE, item}: {side: number; a: ArmPose; color?: string; item?: React.ReactNode}) => (
  <group position={[side * 0.68, 1.98, 0]} rotation={[-a[1], 0, side * a[0]]}>
    <Soft size={[0.34, 0.62, 0.36]} radius={0.12} color={color} position={[0, -0.22, 0]} />
    <group position={[0, -0.48, 0]} rotation={[-a[2], 0, side * a[3]]}>
      <Soft size={[0.31, 0.52, 0.33]} radius={0.11} color={color} position={[0, -0.22, 0]} />
      <Soft size={[0.27, 0.25, 0.27]} radius={0.09} color={SKIN} position={[0, -0.58, 0]} />
      <group position={[0, -0.62, 0]}>{item}</group>
    </group>
  </group>
);

export const Face = ({pose}: {pose: DadPose}) => (
  <group position={[0, 0, 0.53]}>
    {[-1, 1].map((side) => (
      <group key={side}>
        <group position={[side * 0.24, 0.04, 0]} scale={[1, pose.blink * (1 + pose.eyeWide * 0.35), 1]}>
          <Soft size={[0.23, 0.21, 0.06]} radius={0.07} color="#ffffff" glow={0.15} />
          <Soft size={[0.11, 0.13, 0.04]} radius={0.045} color={DARK} position={[pose.look * 0.05, -0.01, 0.035]} />
          <Soft size={[0.035, 0.035, 0.01]} radius={0.015} color="#ffffff" glow={1} position={[pose.look * 0.05 + 0.025, 0.025, 0.058]} />
        </group>
        <Soft size={[0.28, 0.075, 0.07]} radius={0.03} color={HAIR} position={[side * 0.24, 0.23 + pose.browUp * 0.09, 0.02]} rotation={[0, 0, side * (pose.browUp * 0.22 - 0.08)]} />
      </group>
    ))}
    <Soft size={[0.14, 0.18, 0.13]} radius={0.055} color="#df9d71" position={[0, -0.13, 0.03]} />
    {pose.smile > 0.5 ? (
      <mesh position={[0, -0.29, 0.04]} rotation={[0, 0, Math.PI]}>
        <circleGeometry args={[0.16, 24, 0, Math.PI]} />
        <meshBasicMaterial color="#fff6ee" />
      </mesh>
    ) : (
      <Soft size={[0.25 - pose.mouthOpen * 0.07, 0.045 + pose.mouthOpen * 0.17, 0.05]} radius={0.05} color="#6b2128" position={[0, -0.31 - pose.mouthOpen * 0.03, 0.015]} />
    )}
  </group>
);

/** thobe = ثوب أبيض، ghutra = شماغ وعقال (للمشاوير) */
export const Dad = ({pose, item, thobe = false, ghutra = false, hair = HAIR}: {pose: DadPose; item?: React.ReactNode; thobe?: boolean; ghutra?: boolean; hair?: string}) => {
  const body = thobe ? '#f4f1ea' : HOODIE;
  return (
  <group position={[0, 1.0, 0]} rotation={[pose.lean, 0, 0]}>
    <group position={[0, -1.0, 0]}>
      <Soft size={[1.12, 1.3, 0.66]} radius={0.22} color={body} position={[0, 1.55, 0]} />
      <Soft size={[0.46, 0.14, 0.5]} radius={0.06} color={thobe ? '#e2ddd0' : '#1f4596'} position={[0, 2.19, 0.02]} />
      {thobe
        ? [1.98, 1.76, 1.54].map((y) => <Soft key={y} size={[0.06, 0.06, 0.03]} radius={0.025} color="#b9b09c" position={[0, y, 0.34]} />)
        : [-0.1, 0.1].map((x) => <Soft key={x} size={[0.035, 0.34, 0.03]} radius={0.015} color="#f1ead8" position={[x, 1.9, 0.35]} />)}
      <Arm side={-1} a={pose.armL} color={body} />
      <Arm side={1} a={pose.armR} color={body} item={item} />
      <group position={[0, 2.22, 0]} rotation={[pose.headNod, pose.headYaw, pose.headTilt]}>
        <group position={[0, 0.55, 0]}>
          <Soft size={[1.14, 1.06, 1.02]} radius={0.24} color={SKIN} />
          {ghutra ? (
            <>
              <Soft size={[1.28, 0.3, 1.14]} radius={0.14} color="#c8352e" position={[0, 0.54, -0.03]} />
              <Soft size={[1.3, 1.5, 0.3]} radius={0.12} color="#e9d6d0" position={[0, -0.1, -0.5]} />
              {[-1, 1].map((side) => <Soft key={side} size={[0.2, 1.35, 0.7]} radius={0.09} color="#d8584f" position={[side * 0.66, -0.12, -0.14]} />)}
              {[0.56, 0.66].map((y) => <Soft key={y} size={[1.32, 0.07, 1.18]} radius={0.035} color="#15120f" position={[0, y, -0.03]} />)}
            </>
          ) : (
            <>
          {/* شعر: قطعة فوق، ورا، وقُصّة */}
          <Soft size={[1.22, 0.36, 1.1]} radius={0.12} color={hair} position={[0, 0.52, -0.03]} />
          <Soft size={[1.2, 0.8, 0.34]} radius={0.12} color={hair} position={[0, 0.2, -0.44]} />
          <Soft size={[0.66, 0.24, 0.3]} radius={0.09} color={hair} position={[0.18, 0.62, 0.44]} rotation={[0, 0, -0.14]} />
            </>
          )}
          {[-1, 1].map((side) => (
            <group key={side}>
              <Soft size={[0.1, 0.42, 0.5]} radius={0.04} color={hair} position={[side * 0.56, 0.24, -0.05]} />
              <Soft size={[0.14, 0.26, 0.2]} radius={0.06} color={SKIN} position={[side * 0.6, -0.08, 0]} />
            </group>
          ))}
          <Face pose={pose} />
        </group>
      </group>
    </group>
  </group>

  );
};
