import React from 'react';
import {Box, Cyl, Gem} from './lowpoly';
import {pop, rand, type Vec} from './math';

/** ورق فلوس وعملات بتطير من الجيب */
export const MoneyBurst = ({t, start, from}: {t: number; start: number; from: Vec}) => (
  <group>
    {Array.from({length: 22}, (_, i) => {
      const k = t - start - i * 0.045;
      if (k <= 0 || k > 2.2) return null;
      const dir = i % 2 ? 1 : -1;
      const pos: Vec = [
        from[0] + dir * (0.25 + rand(i) * 0.9) * k,
        from[1] + (1.6 + rand(i + 9) * 1.6) * k - 1.35 * k * k,
        from[2] + 0.2 + (rand(i + 3) - 0.3) * k,
      ];
      return i % 4 === 0 ? (
        <Cyl key={i} top={0.09} bottom={0.09} h={0.03} seg={10} color="#ffc531" glow={0.35} position={pos} rotation={[1.57 + k * 7, k * 4, 0]} />
      ) : (
        <group key={i} position={pos} rotation={[k * 5 + i, k * 3, i + k * 2]}>
          <Box size={[0.36, 0.19, 0.012]} color="#7fd08f" glow={0.15} />
          <Box size={[0.1, 0.1, 0.018]} color="#2f8a52" />
        </group>
      );
    })}
  </group>
);

/** علامة استفهام أو تعجب ثلاثية الأبعاد */
export const Mark = ({kind, t, start, end, position}: {kind: '?' | '!'; t: number; start: number; end: number; position: Vec}) => {
  if (t < start || t > end) return null;
  const color = kind === '?' ? '#ffd23f' : '#ff5a3c';
  return (
    <group position={[position[0], position[1] + Math.sin(t * 6) * 0.04, position[2]]} scale={pop(t, start)} rotation={[0, 0, Math.sin(t * 5) * 0.15]}>
      {kind === '?' ? (
        <group>
          <mesh position={[0, 0.3, 0]} rotation={[0, 0, -1.2]}>
            <torusGeometry args={[0.14, 0.055, 6, 12, Math.PI * 1.5]} />
            <meshStandardMaterial color={color} emissive={color} emissiveIntensity={0.5} flatShading />
          </mesh>
          <Box size={[0.1, 0.13, 0.1]} color={color} glow={0.5} position={[0, 0.1, 0]} />
        </group>
      ) : (
        <Cyl top={0.09} bottom={0.045} h={0.4} color={color} glow={0.5} position={[0, 0.24, 0]} />
      )}
      <Gem r={0.07} detail={0} color={color} glow={0.5} position={[0, -0.1, 0]} />
    </group>
  );
};

/** شرارات حوالين نزول زادو */
export const Sparks = ({t, start, at}: {t: number; start: number; at: Vec}) => {
  const k = t - start;
  if (k < 0 || k > 0.7) return null;
  return (
    <group position={at}>
      {Array.from({length: 18}, (_, i) => {
        const a = (i / 18) * Math.PI * 2;
        const r = 0.5 + k * (1.4 + rand(i));
        return <Gem key={i} r={0.07 * (1 - k / 0.7)} detail={0} color={i % 3 ? '#8cffc4' : '#ffe27a'} glow={1} position={[Math.cos(a) * r, 0.1 + k * rand(i + 5), Math.sin(a) * r * 0.5]} />;
      })}
    </group>
  );
};
