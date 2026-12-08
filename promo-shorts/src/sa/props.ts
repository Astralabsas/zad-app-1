// حاجات في إيد الشخصيات مش موجودة في toon.ts: الدفتر، ومروحة الخوص، وطرف الشماغ الطاير، والغترة البيضا.
import {INK, Pen} from '../diorama/toon';

type P2 = [number, number];

/** غترة بيضا: نفس رسمة الشماغ بنقشة فاتحة */
export class GhutraPen extends Pen {
  stroke(pts: P2[], w: number, fill?: string) {
    super.stroke(pts, w, fill === '#c0392f' ? '#ddd6c8' : fill);
  }
}

/** دفتر ورق مفتوح بين الإيدين. «flipped»: العنوان والسلك تحت */
export const notebook = (g: CanvasRenderingContext2D, right: P2, left: P2, mode: 'blank' | 'flipped' | 'writing', frame: number) => {
  const cx = (right[0] + left[0]) / 2;
  const cy = (right[1] + left[1]) / 2 - 20;
  g.save();
  g.translate(cx, cy);
  if (mode !== 'blank') g.rotate(Math.PI);
  g.lineJoin = 'round';
  g.fillStyle = '#7c4a2a';
  g.strokeStyle = INK;
  g.lineWidth = 8;
  g.beginPath();
  g.roundRect(-150, -98, 300, 196, 14);
  g.fill();
  g.stroke();
  g.fillStyle = '#fbf5e2';
  g.lineWidth = 4;
  for (const x of [-138, 4]) {
    g.beginPath();
    g.rect(x, -86, 134, 172);
    g.fill();
    g.stroke();
  }
  // شريط العنوان فوق، فلما الدفتر يتقلب يبقى تحت ومقلوب
  g.fillStyle = '#c0392f';
  g.fillRect(-136, -84, 130, 44);
  g.fillRect(6, -84, 130, 44);
  g.fillStyle = '#fff';
  g.font = '900 36px Cairo';
  g.textAlign = 'center';
  g.textBaseline = 'middle';
  g.direction = 'rtl';
  g.fillText('دفتري', 71, -62);
  g.strokeStyle = '#b8c4d0';
  g.lineWidth = 4;
  for (let y = -14; y <= 70; y += 28) {
    for (const x of [-128, 14]) {
      g.beginPath();
      g.moveTo(x, y);
      g.lineTo(x + 114, y);
      g.stroke();
    }
  }
  g.strokeStyle = INK;
  g.lineWidth = 6;
  for (let x = -120; x <= 120; x += 30) {
    g.beginPath();
    g.arc(x, -98, 10, Math.PI * 0.75, Math.PI * 2.25);
    g.stroke();
  }
  g.restore();
  // الإيدين فوق الدفتر
  for (const [x, y] of [right, left]) {
    g.beginPath();
    g.arc(x, y, 16, 0, Math.PI * 2);
    g.fillStyle = INK;
    g.fill();
  }
  if (mode === 'writing') {
    const x = cx - 60 + Math.sin(frame * 0.9) * 22;
    const y = cy + 10 + Math.cos(frame * 1.3) * 6;
    g.lineCap = 'round';
    for (const [w, color] of [[22, INK], [13, '#e8b22a']] as const) {
      g.strokeStyle = color;
      g.lineWidth = w;
      g.beginPath();
      g.moveTo(x, y);
      g.lineTo(x + 52, y - 88);
      g.stroke();
    }
  }
};

/** مروحة خوص بإيد خشب، بتتهز */
export const fan = (g: CanvasRenderingContext2D, hand: P2, frame: number) => {
  g.save();
  g.translate(hand[0], hand[1]);
  g.rotate(-0.15 + Math.sin(frame * 0.55) * 0.35);
  g.lineCap = 'round';
  for (const [w, color] of [[22, INK], [12, '#8a5a34']] as const) {
    g.strokeStyle = color;
    g.lineWidth = w;
    g.beginPath();
    g.moveTo(0, 20);
    g.lineTo(0, -80);
    g.stroke();
  }
  g.fillStyle = '#d9a441';
  g.strokeStyle = INK;
  g.lineWidth = 7;
  g.beginPath();
  g.roundRect(0, -190, 125, 120, [18, 56, 56, 18]);
  g.fill();
  g.stroke();
  for (const [y, color] of [[-165, '#8f2f38'], [-130, '#2f6a55'], [-95, '#8f2f38']] as const) {
    g.strokeStyle = color;
    g.lineWidth = 11;
    g.beginPath();
    g.moveTo(10, y);
    g.lineTo(112, y);
    g.stroke();
  }
  g.restore();
};

/** طرف الشماغ الطاير ورا الراس (بيترسم تحت الشخصية) */
export const flyingCloth = (g: CanvasRenderingContext2D, head: P2, radius: number, frame: number) => {
  const wave = (i: number) => Math.sin(frame * 0.7 - i * 0.9) * 8 * i;
  const top: P2[] = [];
  const bottom: P2[] = [];
  for (let i = 0; i <= 6; i++) {
    const x = head[0] + radius * 0.4 + i * radius * 0.22;
    top.push([x, head[1] - radius * 0.65 - i * 12 + wave(i)]);
    bottom.push([x, head[1] + radius * 0.75 - i * 34 + wave(i)]);
  }
  const shape = () => {
    g.beginPath();
    [...top, ...bottom.reverse()].forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y)));
    bottom.reverse();
    g.closePath();
  };
  g.save();
  g.globalCompositeOperation = 'destination-over';
  // destination-over: اللي يترسم الأول يبقى فوق
  shape();
  g.strokeStyle = INK;
  g.lineWidth = 8;
  g.lineJoin = 'round';
  g.stroke();
  g.save();
  shape();
  g.clip();
  g.strokeStyle = '#c0392f';
  g.lineWidth = 6;
  for (let i = -20; i <= 30; i++) {
    for (const s of [-1, 1]) {
      g.beginPath();
      g.moveTo(head[0] + i * 28 - s * 220, head[1] - 300);
      g.lineTo(head[0] + i * 28 + s * 220, head[1] + 300);
      g.stroke();
    }
  }
  g.restore();
  g.globalCompositeOperation = 'destination-over';
  shape();
  g.fillStyle = '#f7f1e8';
  g.fill();
  g.restore();
};
