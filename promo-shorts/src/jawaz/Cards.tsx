// كارت «مستنداتي»: رسمة توضيحية (مش لقطة من التطبيق)، الأقرب للانتهاء أول.
import React from 'react';
import {CardShell, EndCard} from '../sa/cardparts';

const ROWS: [string, string, string][] = [
  ['أم فهد', 'انتهى', '#c0392f'],
  ['فهد', 'بعد شهرين', '#c9761a'],
  ['لولو', 'بعد سنتين', '#1d7a52'],
  ['أبو فهد', 'بعد ٣ سنين', '#1d7a52'],
];

const PassportIcon = () => (
  <svg width="46" height="60" viewBox="0 0 46 60">
    <rect x="2" y="2" width="42" height="56" rx="6" fill="#1d5c43" stroke="#241726" strokeWidth="3" />
    <circle cx="23" cy="26" r="10" fill="none" stroke="#e8c45a" strokeWidth="3" />
    <rect x="12" y="43" width="22" height="4" fill="#e8c45a" />
  </svg>
);

export const JawazCard = ({name, age}: {name: string; age: number}) => {
  if (name === 'end') return <EndCard age={age} />;
  return (
    <CardShell title="مستنداتي" note="الأقرب للانتهاء أول" age={age}>
      {ROWS.map(([who, when, color], i) => (
        <div key={who} style={{display: 'flex', alignItems: 'center', gap: 18, fontSize: 50, fontWeight: 700, lineHeight: 1.35, borderTop: '3px dashed #e2d2b4', opacity: age > 0.25 + i * 0.28 ? 1 : 0}}>
          <PassportIcon />
          <span style={{whiteSpace: 'nowrap'}}>جواز {who}</span>
          <span style={{marginRight: 'auto', whiteSpace: 'nowrap', background: color, color: '#fff', borderRadius: 22, padding: '0 24px', fontSize: 42}}>{when}</span>
        </div>
      ))}
    </CardShell>
  );
};
