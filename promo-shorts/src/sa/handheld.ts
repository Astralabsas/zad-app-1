// حاجات في الإيد للحلقات الجديدة: الجواز والمسبحة.
import {INK} from '../diorama/toon';

type P2 = [number, number];

/** جواز سفر أخضر؛ المقلوب بيتلف ١٨٠ فالكتابة تبقى بالعكس */
export const passport = (g: CanvasRenderingContext2D, hand: P2, flipped: boolean, frame: number) => {
  g.save();
  g.translate(hand[0], hand[1] - 62);
  g.rotate((flipped ? Math.PI : 0) + Math.sin(frame * 0.25) * 0.07);
  g.fillStyle = '#1d5c43';
  g.strokeStyle = INK;
  g.lineWidth = 8;
  g.lineJoin = 'round';
  g.beginPath();
  g.roundRect(-58, -80, 116, 160, 12);
  g.fill();
  g.stroke();
  g.strokeStyle = '#e8c45a';
  g.lineWidth = 6;
  g.beginPath();
  g.arc(0, 10, 27, 0, Math.PI * 2);
  g.moveTo(-27, 10);
  g.lineTo(27, 10);
  g.moveTo(0, -17);
  g.lineTo(0, 37);
  g.stroke();
  g.fillStyle = '#e8c45a';
  g.font = '900 34px Cairo';
  g.textAlign = 'center';
  g.textBaseline = 'middle';
  g.direction = 'rtl';
  g.fillText('جواز', 0, -47);
  g.fillRect(-30, 52, 60, 7);
  g.restore();
  g.beginPath();
  g.arc(hand[0], hand[1], 17, 0, Math.PI * 2);
  g.fillStyle = INK;
  g.fill();
};

/** مسبحة متدلية من إيد الجدة، حبة بتتحرك كل شوية */
export const beads = (g: CanvasRenderingContext2D, hand: P2, frame: number) => {
  const swing = Math.sin(frame * 0.12) * 6;
  const step = Math.floor(frame / 14) % 16;
  for (let i = 0; i < 16; i++) {
    const a = (i / 16) * Math.PI * 2;
    const x = hand[0] + Math.sin(a) * 26 + swing * (1 - Math.cos(a)) * 0.5;
    const y = hand[1] + 48 - Math.cos(a) * 48;
    g.beginPath();
    g.arc(x, y, i === step ? 12 : 9, 0, Math.PI * 2);
    g.fillStyle = i === step ? '#e8a23a' : '#8a4a22';
    g.fill();
    g.strokeStyle = INK;
    g.lineWidth = 4;
    g.stroke();
  }
  g.fillStyle = '#c0453a';
  g.fillRect(hand[0] - 6 + swing, hand[1] + 98, 12, 30);
};

/** قلم الإنسولين في إيد الجدة */
export const insulinPen = (g: CanvasRenderingContext2D, hand: P2) => {
  g.save();
  g.translate(hand[0], hand[1]);
  g.rotate(-0.7);
  g.lineCap = 'round';
  for (const [w, color, from, to] of [[40, INK, 70, -90], [28, '#3f8fd0', 70, -40], [28, '#f4f7fa', -40, -90], [8, INK, -92, -122]] as const) {
    g.strokeStyle = color;
    g.lineWidth = w;
    g.beginPath();
    g.moveTo(0, from);
    g.lineTo(0, to);
    g.stroke();
  }
  g.restore();
  g.beginPath();
  g.arc(hand[0], hand[1], 17, 0, Math.PI * 2);
  g.fillStyle = INK;
  g.fill();
};
