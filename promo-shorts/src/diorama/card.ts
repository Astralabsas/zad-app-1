// قصاصة ورق: رسمة على canvas، حواليها هامش ورق أبيض (نفس فكرة قالب الديوراما في السكيل).
import * as THREE from 'three';

const ring = (g: CanvasRenderingContext2D, src: HTMLCanvasElement, r: number) => {
  for (let i = 0; i < 20; i++) {
    const a = (i / 20) * Math.PI * 2;
    g.drawImage(src, Math.cos(a) * r, Math.sin(a) * r);
  }
};

const tint = (cv: HTMLCanvasElement, color: string) => {
  const c = document.createElement('canvas');
  c.width = cv.width;
  c.height = cv.height;
  const g = c.getContext('2d')!;
  g.drawImage(cv, 0, 0);
  g.globalCompositeOperation = 'source-in';
  g.fillStyle = color;
  g.fillRect(0, 0, c.width, c.height);
  return c;
};

export const addPaperEdge = (cv: HTMLCanvasElement, margin: number) => {
  const g = cv.getContext('2d')!;
  const white = tint(cv, '#fffaf0');
  const grey = tint(cv, '#8e8272');
  g.save();
  g.globalCompositeOperation = 'destination-over';
  ring(g, white, margin * 0.5);
  ring(g, white, margin);
  ring(g, grey, margin * 1.3);
  g.restore();
};

export const canvasTexture = (cv: HTMLCanvasElement) => {
  const tex = new THREE.CanvasTexture(cv);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 8;
  return tex;
};

/** صورة زادو فيها هالة شفافة، فلازم تتشال قبل قص الورق وإلا تطلع دايرة بيضا */
export const stickerFromImage = (img: HTMLImageElement) => {
  const cv = document.createElement('canvas');
  cv.width = img.width;
  cv.height = img.height;
  const g = cv.getContext('2d')!;
  g.drawImage(img, 0, 0);
  const data = g.getImageData(0, 0, cv.width, cv.height);
  for (let i = 3; i < data.data.length; i += 4) {
    data.data[i] = data.data[i] < 150 ? 0 : 255;
  }
  g.putImageData(data, 0, 0);
  addPaperEdge(cv, 6);
  return canvasTexture(cv);
};
