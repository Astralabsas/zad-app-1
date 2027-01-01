// قصاصة ورق: رسمة على canvas، حواليها هامش ورق أبيض (نفس فكرة قالب الديوراما في السكيل).
import * as THREE from 'three';

// البرواز بيتحسب على نسخة مصغّرة (أخف بحوالي ٦ مرات من رسم الصورة كاملة ٦٠ مرة كل فريم).
const STEP = 2.5;
const scratch: Record<string, HTMLCanvasElement> = {};
const pad = (name: string, w: number, h: number) => {
  const c = (scratch[name] ??= document.createElement('canvas'));
  if (c.width !== w || c.height !== h) {
    c.width = w;
    c.height = h;
  }
  const g = c.getContext('2d')!;
  g.globalCompositeOperation = 'source-over';
  g.clearRect(0, 0, w, h);
  return [c, g] as const;
};

const ring = (g: CanvasRenderingContext2D, src: HTMLCanvasElement, r: number) => {
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2;
    g.drawImage(src, Math.cos(a) * r, Math.sin(a) * r);
  }
};

const tint = (name: string, src: HTMLCanvasElement, color: string) => {
  const [c, g] = pad(name, src.width, src.height);
  g.drawImage(src, 0, 0);
  g.globalCompositeOperation = 'source-in';
  g.fillStyle = color;
  g.fillRect(0, 0, c.width, c.height);
  return c;
};

export const addPaperEdge = (cv: HTMLCanvasElement, margin: number) => {
  const w = Math.ceil(cv.width / STEP);
  const h = Math.ceil(cv.height / STEP);
  const [small, sg] = pad('small', w, h);
  sg.drawImage(cv, 0, 0, cv.width / STEP, cv.height / STEP);
  const white = tint('white', small, '#fffaf0');
  const grey = tint('grey', small, '#8e8272');
  const [edge, eg] = pad('edge', w, h);
  ring(eg, grey, (margin * 1.3) / STEP);
  ring(eg, white, margin / STEP);
  ring(eg, white, (margin * 0.5) / STEP);
  const g = cv.getContext('2d')!;
  g.save();
  g.globalCompositeOperation = 'destination-over';
  g.drawImage(edge, 0, 0, w * STEP, h * STEP);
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
