import React from 'react';
import {AbsoluteFill} from 'remotion';
import {clamp, pop} from './math';
import {LINES, type Dialect} from './script';

const outline = [-6, 0, 6].flatMap((x) => [-6, 0, 6].map((y) => `${x}px ${y}px 0 #14100e`)).join(',');

/** كلمة بكلمة، والكلمة المهمة ملوّنة */
export const Captions = ({dialect, t}: {dialect: Dialect; t: number}) => {
  const line = [...LINES[dialect]].reverse().find((l) => t >= l.start && t < l.end + 0.2);
  if (!line) return null;
  const step = ((line.end - line.start) * 0.7) / line.words.length;
  return (
    <AbsoluteFill style={{alignItems: 'center', paddingTop: 230}}>
      <div dir="rtl" style={{display: 'flex', flexWrap: 'wrap', justifyContent: 'center', columnGap: 26, maxWidth: 900, fontFamily: 'Cairo', fontWeight: 900, fontSize: 108, lineHeight: 1.4}}>
        {line.words.map((w, i) => {
          const s = pop(t, line.start + i * step);
          const hot = line.who === 'zado' ? '#5cf0a8' : '#ffa366';
          return (
            <span key={i} style={{color: i === line.hot ? hot : '#fff', textShadow: `${outline}, 0 16px 30px #0009`, transform: `scale(${s})`, opacity: clamp(s * 3)}}>
              {w}
            </span>
          );
        })}
      </div>
    </AbsoluteFill>
  );
};
