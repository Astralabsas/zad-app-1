// أوضة الجدة الضهر (تلفزيون وسجادة صلاة وجهاز سكر) وشقة فهد في الغربة (مكتب وكتب وشباك مطر).
import React from 'react';
import {Box} from '../diorama/Majlis';
import {Flat, Floor, Palm, Tube} from '../sa/Sets';
import type {Shot} from '../sa/engine';

type V = [number, number, number];

const Frame = ({w, h, color}: {w: number; h: number; color: string}) => (
  <group>
    {[-w / 2, 0, w / 2].map((x) => <Box key={x} at={[x, 0, 0.04]} size={[0.05, h + 0.07, 0.06]} color={color} />)}
    {[-h / 2, h / 2].map((y) => <Box key={y} at={[0, y, 0.04]} size={[w + 0.12, 0.07, 0.1]} color={color} />)}
  </group>
);

const NoonWindow = ({at}: {at: V}) => (
  <group position={at}>
    <Flat at={[0, 0, 0]} w={0.8} h={0.95} color="#9fd6f5" />
    <mesh position={[0.18, 0.24, 0.01]}>
      <circleGeometry args={[0.13, 32]} />
      <meshBasicMaterial color="#fff6c8" />
    </mesh>
    <Flat at={[0, -0.34, 0.012]} w={0.8} h={0.27} color="#d9b177" />
    <Frame w={0.8} h={0.95} color="#8a5a36" />
    {[-0.55, 0.55].map((x) => <Box key={x} at={[x, -0.02, 0.1]} size={[0.24, 1.2, 0.05]} color="#c9785a" />)}
  </group>
);

/** المسلسل: راجل وست في مشهد درامي، والصورة بتتغير */
const Tv = ({t}: {t: number}) => {
  const cut = Math.floor(t / 1.6) % 2;
  return (
    <group position={[-0.78, 0, -1.55]} rotation={[0, 0.35, 0]}>
      <Box at={[0, 0.3, 0]} size={[0.8, 0.6, 0.4]} color="#7a5233" />
      <Box at={[0, 0.9, 0]} size={[0.74, 0.54, 0.1]} color="#2a2a33" />
      <Flat at={[0, 0.9, 0.056]} w={0.66} h={0.46} color={cut ? '#e89a6a' : '#7a8fd0'} />
      {[-0.15, 0.15].map((x, i) => (
        <group key={x} position={[x + (i === cut ? 0.03 : 0), 0.84, 0.062]}>
          <mesh position={[0, 0.1, 0]}>
            <circleGeometry args={[0.075, 20]} />
            <meshBasicMaterial color="#e9b98f" />
          </mesh>
          <Flat at={[0, -0.08, 0]} w={0.18} h={0.18} color={i ? '#8a3d5c' : '#2f5f8a'} />
        </group>
      ))}
    </group>
  );
};

const Room = ({t, door}: {t: number; door: boolean}) => (
  <group>
    <Floor />
    <Box at={[0, 3.5, -2.3]} size={[14, 7, 0.2]} color="#e8dcc0" />
    <Box at={[0, 2.8, -2.18]} size={[14, 0.07, 0.04]} color="#3f6b57" />
    {door ? (
      <group position={[0, 0, -2.18]}>
        <Flat at={[0, 1.2, 0]} w={1.0} h={2.4} color="#f2d9a8" />
        {[-0.55, 0.55].map((x) => <Box key={x} at={[x, 1.22, 0.06]} size={[0.12, 2.44, 0.1]} color="#8a5a36" />)}
        <Box at={[0, 2.46, 0.06]} size={[1.22, 0.12, 0.1]} color="#8a5a36" />
        <Box at={[-0.78, 1.2, 0.12]} size={[0.34, 2.36, 0.07]} color="#a8704a" />
      </group>
    ) : (
      <>
        <NoonWindow at={[0.62, 1.85, -2.17]} />
        {/* سجادة صلاة متعلقة ومسبحة */}
        <Box at={[-0.62, 1.9, -2.18]} size={[0.46, 0.82, 0.03]} color="#2f6a55" />
        <Box at={[-0.62, 1.9, -2.16]} size={[0.34, 0.7, 0.01]} color="#e3c290" />
        <mesh position={[-0.62, 2.04, -2.15]}>
          <circleGeometry args={[0.13, 24]} />
          <meshBasicMaterial color="#2f6a55" />
        </mesh>
        <Flat at={[-0.62, 1.84, -2.148]} w={0.26} h={0.4} color="#2f6a55" />
        <Tv t={t} />
        {/* كرسي الجدة */}
        <Box at={[0.3, 0.45, -1.55]} size={[1.0, 0.9, 0.5]} color="#8f2f38" />
        <Box at={[0.3, 1.1, -1.8]} size={[1.0, 0.8, 0.2]} color="#7a1f2b" />
        {/* دولاب صغير بدرج مفتوح */}
        <Box at={[0.98, 0.35, -1.45]} size={[0.5, 0.7, 0.4]} color="#7a5233" />
        <Box at={[0.95, 0.54, -1.18]} size={[0.42, 0.14, 0.18]} color="#a8704a" />
      </>
    )}
    <Palm x={1.75} z={-1.5} />
  </group>
);

const Rain = ({t}: {t: number}) => (
  <>
    {Array.from({length: 26}, (_, i) => {
      const p = (t * (0.9 + (i % 4) * 0.12) + i * 0.137) % 1;
      return (
        <group key={i} position={[-0.52 + ((i * 7) % 26) * 0.041, 0.55 - p * 1.1, 0.012]} rotation={[0, 0, -0.18]}>
          <Flat at={[0, 0, 0]} w={0.012} h={0.11} color="#cfe6ff" />
        </group>
      );
    })}
  </>
);

const FlatAbroad = ({t}: {t: number}) => (
  <group>
    <mesh rotation={[-Math.PI / 2, 0, 0]} receiveShadow>
      <planeGeometry args={[16, 16]} />
      <meshStandardMaterial color="#6e5a4c" roughness={0.9} />
    </mesh>
    <Box at={[0, 3.5, -2.3]} size={[14, 7, 0.2]} color="#8d9ab5" />
    <group position={[-0.5, 1.85, -2.17]}>
      <Flat at={[0, 0, 0]} w={1.1} h={1.2} color="#33405c" />
      {[[-0.4, -0.38, 0.2, 0.42], [-0.12, -0.3, 0.24, 0.58], [0.34, -0.4, 0.28, 0.38]].map(([x, y, w, h]) => <Flat key={x} at={[x, y, 0.006]} w={w} h={h} color="#222b42" />)}
      {[[-0.14, -0.2], [-0.08, -0.38], [0.36, -0.34]].map(([x, y]) => <Flat key={`${x}${y}`} at={[x, y, 0.008]} w={0.05} h={0.05} color="#ffd48a" />)}
      <Rain t={t} />
      <Frame w={1.1} h={1.2} color="#e8e4da" />
    </group>
    {/* رف كتب */}
    <Box at={[0.72, 2.05, -2.1]} size={[0.8, 0.06, 0.24]} color="#7a5233" />
    {['#c0453a', '#2f6a55', '#e2a23a', '#2f5f8a', '#8a3d5c', '#f1e3c6'].map((c, i) => (
      <Box key={c} at={[0.42 + i * 0.11, 2.23 + (i % 2) * 0.02, -2.1]} size={[0.08, 0.3 + (i % 2) * 0.04, 0.18]} color={c} />
    ))}
    {/* علم صغير من البيت وشنطة */}
    <Box at={[0.75, 1.5, -2.18]} size={[0.46, 0.3, 0.02]} color="#1d6b45" />
    <Box at={[0.75, 1.46, -2.165]} size={[0.28, 0.03, 0.01]} color="#ffffff" />
    <Box at={[1.15, 0.42, -1.8]} size={[0.46, 0.84, 0.28]} color="#8a3d2a" />
    <Box at={[1.15, 0.9, -1.8]} size={[0.2, 0.1, 0.06]} color="#2a2a33" />
  </group>
);

export const SetView = ({shot, t}: {shot: Shot; t: number}) => (shot.set === 'flat' ? <FlatAbroad t={t} /> : <Room t={t} door={shot.set === 'door'} />);

/** طاولة الأكل قدام الجدة: صحن رز ودجاج وجهاز السكر */
const FoodTable = ({half}: {half: boolean}) => (
  <group position={[0, 0, -0.32]}>
    <Box at={[0, 0.3, 0]} size={[1.0, 0.58, 0.34]} color="#7a5233" />
    <Box at={[0, 0.61, 0]} size={[1.08, 0.05, 0.4]} color="#a8704a" />
    <group position={[-0.28, 0.64, 0.04]}>
      <Tube at={[0, 0.015, 0]} r={[0.2, 0.15]} h={0.03} color="#fbf6ea" />
      <mesh position={[half ? -0.06 : 0, 0.03, 0]} scale={half ? [0.55, 0.45, 0.6] : [1, 0.8, 1]}>
        <sphereGeometry args={[0.14, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2]} />
        <meshStandardMaterial color="#f0c860" />
      </mesh>
      {half ? null : <Box at={[0.02, 0.15, 0.02]} size={[0.13, 0.07, 0.09]} color="#b0602a" />}
    </group>
    {/* جهاز السكر */}
    <group position={[0.0, 0.71, 0.08]}>
      <Box at={[0, 0, 0]} size={[0.11, 0.14, 0.05]} color="#2f6a8f" />
      <Flat at={[0, 0.02, 0.027]} w={0.08} h={0.06} color="#cdeed2" />
      <Flat at={[0, -0.045, 0.027]} w={0.03} h={0.02} color="#f4f7fa" />
    </group>
  </group>
);

/** مكتب فهد: لابتوب وكتب ولمبة، وموبايله منور */
const Desk = ({ring, t}: {ring: boolean; t: number}) => (
  <group position={[0, 0, -0.35]}>
    <Box at={[0, 0.33, 0]} size={[1.5, 0.64, 0.34]} color="#5a4434" />
    <Box at={[0, 0.68, 0]} size={[1.58, 0.05, 0.42]} color="#8a6a4a" />
    <group position={[-0.28, 0.72, 0]} rotation={[0, 0.35, 0]}>
      <Box at={[0, 0, 0.06]} size={[0.34, 0.02, 0.22]} color="#c9ccd4" />
      <Box at={[0, 0.12, -0.06]} size={[0.34, 0.23, 0.02]} color="#b6bac4" />
    </group>
    {['#c0453a', '#2f6a55', '#e2a23a'].map((c, i) => <Box key={c} at={[0.42, 0.74 + i * 0.07, 0]} size={[0.28 - i * 0.03, 0.065, 0.22]} color={c} />)}
    <Tube at={[0.66, 0.9, -0.05]} r={[0.012, 0.012]} h={0.4} color="#2a2a33" />
    <Tube at={[0.62, 1.1, -0.05]} r={[0.05, 0.11]} h={0.12} color="#e2a23a" tilt={0.35} />
    {ring ? (
      <group position={[0.12 + Math.sin(t * 55) * 0.008, 0.82, 0.15]} rotation={[0, 0, Math.sin(t * 40) * 0.06]}>
        <Box at={[0, 0, 0]} size={[0.14, 0.24, 0.025]} color="#1f2430" />
        <Flat at={[0, 0, 0.015]} w={0.115} h={0.2} color="#8fe8ff" />
        <Flat at={[0, 0.03, 0.017]} w={0.09} h={0.05} color="#e0453a" />
      </group>
    ) : null}
  </group>
);

export const Front = ({shot, t}: {shot: Shot; t: number}) => (
  <group>
    {shot.set === 'flat' ? <Desk ring={shot.flags?.ring === true} t={t} /> : null}
    {shot.set !== 'flat' && shot.flags?.food ? <FoodTable half={shot.flags.food === 'half'} /> : null}
  </group>
);
