import React, {useEffect, useState} from 'react';
import * as THREE from 'three';
import {continueRender, delayRender, staticFile} from 'remotion';
import {Soft} from './lowpoly';
import type {Vec} from './math';

const W = 1.28;

/** بيحمّل كل الشاشات قبل أول فريم */
export const useScreens = (files: string[], dir = 'assets/app', phoneBars = true) => {
  const [textures, setTextures] = useState<Record<string, THREE.Texture> | null>(null);
  const [handle] = useState(() => delayRender('screens'));
  useEffect(() => {
    Promise.all(
      files.map(async (file) => {
        const tex = await new THREE.TextureLoader().loadAsync(staticFile(`${dir}/${file}`));
        tex.colorSpace = THREE.SRGBColorSpace;
        tex.anisotropy = 8;
        if (phoneBars) {
          tex.repeat.set(1, 2062 / 2340);
          tex.offset.set(0, 133 / 2340);
        }
        return [file, tex] as const;
      }),
    ).then((entries) => setTextures(Object.fromEntries(entries)));
    // الملفات ثابتة طول الحلقة
  }, []);
  useEffect(() => {
    if (textures) continueRender(handle);
  }, [textures, handle]);
  return textures;
};

/** سكرين حقيقية من التطبيق طايرة في الهوا، مقصوص منها شريط الساعة وأزرار أندرويد */
export const Screen = ({texture, scale, position, rotationY}: {texture: THREE.Texture; scale: number; position: Vec; rotationY: number}) => {
  if (scale <= 0) return null;
  const image = texture.image as {width: number; height: number};
  const H = (W * image.height * texture.repeat.y) / image.width;
  return (
    <group position={position} scale={scale} rotation={[0, rotationY, 0]}>
      <Soft size={[W + 0.09, H + 0.09, 0.07]} radius={0.034} color="#10131a" />
      <mesh position={[0, 0, 0.04]}>
        <planeGeometry args={[W, H]} />
        <meshBasicMaterial map={texture} toneMapped={false} />
      </mesh>
    </group>
  );
};
