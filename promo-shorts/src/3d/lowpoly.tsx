import React, {useMemo} from 'react';
import {RoundedBoxGeometry} from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import type {ThreeElements} from '@react-three/fiber';
import type {Vec} from './math';

type Props = ThreeElements['mesh'] & {color: string; glow?: number; rough?: number};

const Mat = ({color, glow = 0, rough = 0.75}: {color: string; glow?: number; rough?: number}) => (
  <meshStandardMaterial color={color} roughness={rough} flatShading emissive={color} emissiveIntensity={glow} />
);

const Mesh = ({color, glow, rough, children, ...p}: Props) => (
  <mesh castShadow receiveShadow {...p}>
    {children}
    <Mat color={color} glow={glow} rough={rough} />
  </mesh>
);

export const Box = ({size, ...p}: Props & {size: Vec}) => (
  <Mesh {...p}>
    <boxGeometry args={size} />
  </Mesh>
);

/** كرة بأوجه قليلة */
export const Gem = ({r, detail = 1, ...p}: Props & {r: number; detail?: number}) => (
  <Mesh {...p}>
    <icosahedronGeometry args={[r, detail]} />
  </Mesh>
);

export const Cyl = ({top, bottom, h, seg = 7, ...p}: Props & {top: number; bottom: number; h: number; seg?: number}) => (
  <Mesh {...p}>
    <cylinderGeometry args={[top, bottom, h, seg]} />
  </Mesh>
);

/** مكعب بحواف ناعمة: أساس الشخصيات */
export const Soft = ({size, radius = 0.08, color, rough = 0.6, glow = 0, ...p}: Props & {size: Vec; radius?: number}) => {
  const [w, h, d] = size;
  const geometry = useMemo(() => new RoundedBoxGeometry(w, h, d, 4, Math.min(radius, w / 2, h / 2, d / 2) * 0.98), [w, h, d, radius]);
  return (
    <mesh castShadow receiveShadow geometry={geometry} {...p}>
      <meshStandardMaterial color={color} roughness={rough} emissive={color} emissiveIntensity={glow} />
    </mesh>
  );
};

/** كرة ناعمة */
export const Ball = ({r, color, rough = 0.5, glow = 0, ...p}: Props & {r: number}) => (
  <mesh castShadow receiveShadow {...p}>
    <sphereGeometry args={[r, 32, 24]} />
    <meshStandardMaterial color={color} roughness={rough} emissive={color} emissiveIntensity={glow} />
  </mesh>
);
