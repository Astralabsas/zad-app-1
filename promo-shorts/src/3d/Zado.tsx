// زادو نفسه بتاع التطبيق: صور من CompanionOrb (zad_flutter/test/visual/zado_sprites_test.dart).
import React, {useEffect, useState} from 'react';
import * as THREE from 'three';
import {continueRender, delayRender, staticFile} from 'remotion';

export type ZadoPose = {
  eyes: 'happy' | 'open' | 'wide';
  mouth: number; // 0 مقفول ← 1 مفتوح على الآخر
  squash: number; // موجب = منفعص
  armL: number;
  armR: number;
  blink: number;
  sway: number;
};

const FACES = ['happy', 'speaking', 'celebrating', 'alert', 'idle'] as const;
const NAMES = [...FACES.flatMap((f) => [0, 1, 2, 3].map((i) => `${f}_${i}`)), 'wave_0', 'wave_1'];

let SPRITES: Record<string, THREE.Texture> | null = null;

/** يتنادى من الفيديو نفسه (بره ThreeCanvas)، والمشهد مايترسمش قبل ما يرجّع true */
export const useZadoSprites = () => {
  const [textures, setTextures] = useState<Record<string, THREE.Texture> | null>(null);
  const [handle] = useState(() => delayRender('zado'));
  useEffect(() => {
    Promise.all(
      NAMES.map(async (name) => {
        const tex = await new THREE.TextureLoader().loadAsync(staticFile(`assets/zado/${name}.png`));
        tex.colorSpace = THREE.SRGBColorSpace;
        return [name, tex] as const;
      }),
    ).then((entries) => {
      SPRITES = Object.fromEntries(entries);
      setTextures(SPRITES);
    });
  }, []);
  useEffect(() => {
    if (textures) continueRender(handle);
  }, [textures, handle]);
  return textures !== null;
};

// الصورة 560 بكسل وجسم زادو حوالي 230 منها: العرض ده بيدّيه نفس حجم المجسم القديم، ورجليه عند y=0
const SIZE = 3.9;

export const Zado = ({pose}: {pose: ZadoPose}) => {
  const textures = SPRITES;
  if (!textures) return null;
  const talking = pose.mouth > 0.12;
  const level = Math.min(3, Math.round(pose.mouth * 3));
  // وهو بيتكلم: عيون مفتوحة وبُق بيتحرك. ساكت: ضحكته المعروفة أو عيونه الواسعة
  const name = pose.eyes === 'wide' ? `speaking_${level}` : talking && pose.eyes === 'open' ? `speaking_${level}` : `happy_${level}`;
  const waving = pose.eyes === 'happy' && pose.armR > 0.95 ? `wave_${pose.armR > 1.1 ? 1 : 0}` : null;
  const s = pose.squash;
  return (
    <group scale={[1 + s * 0.5, 1 - s, 1]} rotation={[0, 0, pose.sway]}>
      <mesh position={[0, SIZE * 0.21, 0]}>
        <planeGeometry args={[SIZE, SIZE]} />
        <meshBasicMaterial map={textures[waving ?? name]} transparent alphaTest={0.02} toneMapped={false} depthWrite={false} />
      </mesh>
    </group>
  );
};
