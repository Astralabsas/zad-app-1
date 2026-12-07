import React, {useMemo} from 'react';
import * as THREE from 'three';
import type {Vec} from './math';

const W = 900;
const H = 380;

/** إشعار طاير في الهوا: النص مرسوم على canvas عشان العربي يتشكّل صح */
export const Card = ({title, body, position, scale, rotationY}: {title: string; body: string; position: Vec; scale: number; rotationY: number}) => {
  const texture = useMemo(() => {
    const c = document.createElement('canvas');
    c.width = W;
    c.height = H;
    const g = c.getContext('2d')!;
    g.fillStyle = '#fdfaf3';
    g.beginPath();
    g.roundRect(0, 0, W, H, 60);
    g.fill();
    ['#ff5f57', '#febc2e', '#28c840'].forEach((color, i) => {
      g.fillStyle = color;
      g.beginPath();
      g.arc(60 + i * 52, 58, 17, 0, Math.PI * 2);
      g.fill();
    });
    g.direction = 'rtl';
    g.textAlign = 'right';
    g.fillStyle = '#17825a';
    g.font = '800 64px Cairo';
    g.fillText(title, W - 55, 150);
    g.fillStyle = '#1b2420';
    g.font = '900 82px Cairo';
    g.fillText(body, W - 55, 290, W - 100);
    const tex = new THREE.CanvasTexture(c);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.anisotropy = 8;
    return tex;
  }, [title, body]);

  if (scale <= 0) return null;
  return (
    <mesh position={position} scale={scale} rotation={[0, rotationY, 0]} renderOrder={10}>
      <planeGeometry args={[2.1, (2.1 * H) / W]} />
      <meshBasicMaterial map={texture} transparent toneMapped={false} depthTest={false} />
    </mesh>
  );
};
