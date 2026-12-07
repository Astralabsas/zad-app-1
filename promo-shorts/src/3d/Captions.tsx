import React from 'react';
import {AbsoluteFill} from 'remotion';
import {clamp, pop} from './math';
import type {Line, Who} from './script';

const outline = [-6, 0, 6].flatMap((x) => [-6, 0, 6].map((y) => `${x}px ${y}px 0 #14100e`)).join(',');
const HOT: Record<Who, string> = {dad: '#ffa366', zado: '#5cf0a8', sara: '#ff8fc4', kid: '#ffd84d', lulu: '#c9a0ff', teta: '#7fd8ff'};
const GROUP = 3;

/** تلات كلمات بالكتير على الشاشة، والكلمة المهمة ملوّنة */
export const Captions = ({lines, t}: {lines: Line[]; t: number}) => {
  const line = [...lines].reverse().find((l) => t >= l.start && t < l.end + 0.2);
  if (!line) return null;
  const step = ((line.end - line.start) * 0.85) / line.words.length;
  const spoken = clamp(Math.floor((t - line.start) / step), 0, line.words.length - 1);
  const first = Math.floor(spoken / GROUP) * GROUP;
  return (
    <AbsoluteFill style={{alignItems: 'center', paddingTop: 230}}>
      <div dir="rtl" style={{display: 'flex', flexWrap: 'wrap', justifyContent: 'center', columnGap: 36, maxWidth: 900, fontFamily: 'Cairo', fontWeight: 900, fontSize: 104, lineHeight: 1.4}}>
        {line.words.slice(first, first + GROUP).map((w, j) => {
          const i = first + j;
          const s = pop(t, line.start + i * step);
          return (
            <span key={i} style={{color: i === line.hot ? HOT[line.who] : '#fff', textShadow: `${outline}, 0 16px 30px #0009`, transform: `scale(${Math.min(s, 1.06)})`, opacity: clamp(s * 3)}}>
              {w}
            </span>
          );
        })}
      </div>
    </AbsoluteFill>
  );
};
