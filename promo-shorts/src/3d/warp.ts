// ردود أسرع: أي سكوت أطول من PAUSE بعد جملة بيتلعب مضغوط، فالحركة تفضل ناعمة والكلام ورا بعضه.
import type {Line} from './script';

const PAUSE = 0.25;

export const warp = (lines: Line[], voice: Record<string, number[]>, seconds: number, tail: number) => {
  // نقط [زمن المصدر، زمن الخرج]
  const points: [number, number][] = [[0, 0]];
  const add = (src: number, out: number) => points.push([src, out]);
  lines.forEach((line, i) => {
    const spoken = voice[line.id] ? voice[line.id].length / 60 : line.end - line.start;
    const [lastSrc, lastOut] = points[points.length - 1];
    const startOut = lastOut + (i === 0 ? line.start - lastSrc : 0);
    if (i === 0) add(line.start, startOut);
    const end = Math.min(line.start + spoken, lines[i + 1]?.start ?? seconds);
    add(end, points[points.length - 1][1] + (end - line.start));
    const next = lines[i + 1]?.start;
    if (next !== undefined) add(next, points[points.length - 1][1] + Math.min(next - end, PAUSE));
  });
  const [src, out] = points[points.length - 1];
  add(seconds, out + Math.min(seconds - src, tail));
  const map = (v: number, from: 0 | 1, to: 0 | 1) => {
    let i = 0;
    while (i < points.length - 2 && v > points[i + 1][from]) i++;
    const a = points[i];
    const b = points[i + 1];
    const span = b[from] - a[from];
    return span <= 0 ? b[to] : a[to] + ((v - a[from]) / span) * (b[to] - a[to]);
  };
  return {seconds: points[points.length - 1][1], source: (t: number) => map(t, 1, 0), output: (t: number) => map(t, 0, 1)};
};
