// رسومات توضيحية (مش لقطات من التطبيق): تنبيه المرافق وصفحة متابعة السكر. زاد ما بيدّيش نصيحة طبية.
import React from 'react';
import {CardShell, EndCard} from '../sa/cardparts';

const icon = (kind: 'pen' | 'plate' | 'bell' | 'doctor') => (
  <svg width="58" height="58" viewBox="0 0 58 58" style={{flexShrink: 0}}>
    {kind === 'pen' ? (
      <g transform="rotate(45 29 29)">
        <rect x="22" y="12" width="14" height="36" rx="5" fill="#3f8fd0" stroke="#241726" strokeWidth="3" />
        <rect x="27" y="3" width="4" height="9" fill="#241726" />
      </g>
    ) : null}
    {kind === 'plate' ? (
      <g>
        <circle cx="29" cy="29" r="24" fill="#fff" stroke="#241726" strokeWidth="3" />
        <circle cx="29" cy="29" r="13" fill="#f0c860" />
      </g>
    ) : null}
    {kind === 'bell' ? (
      <g fill="#e8a23a" stroke="#241726" strokeWidth="3">
        <path d="M12 42 Q16 36 16 26 Q18 11 29 11 Q40 11 42 26 Q42 36 46 42 Z" />
        <circle cx="29" cy="48" r="5" />
      </g>
    ) : null}
    {kind === 'doctor' ? (
      <g>
        <circle cx="29" cy="29" r="24" fill="#1d7a52" />
        <path d="M24 15 h10 v9 h9 v10 h-9 v9 h-10 v-9 h-9 v-10 h9z" fill="#fff" />
      </g>
    ) : null}
  </svg>
);

const Row = ({kind, text, show, color}: {kind: 'pen' | 'plate' | 'bell' | 'doctor'; text: string; show: boolean; color?: string}) => (
  <div style={{display: 'flex', alignItems: 'center', gap: 18, fontSize: 50, fontWeight: color ? 900 : 700, lineHeight: 1.35, borderTop: '3px dashed #e2d2b4', color, opacity: show ? 1 : 0}}>
    {icon(kind)}
    <span style={{whiteSpace: 'nowrap'}}>{text}</span>
  </div>
);

export const GaddahCard = ({name, age}: {name: string; age: number}) => {
  if (name === 'end') return <EndCard age={age} />;
  if (name === 'alert') {
    return (
      <CardShell title="تنبيه لفهد" age={age}>
        <Row kind="bell" text="جدة حصة ما ردّت على «أكلتي؟»" show={age > 0.25} />
      </CardShell>
    );
  }
  return (
    <CardShell title="متابعة السكر والدواء" age={age}>
      <Row kind="pen" text="جرعة الغدا" show={age > 0.25} />
      <Row kind="plate" text="سؤال: أكلتي؟" show={age > 0.55} />
      <Row kind="bell" text="تنبيه فهد مثل ما اتفقتوا" show={age > 0.85} />
      <Row kind="doctor" text="القرار لدكتوركم" show={age > 1.15} color="#1d7a52" />
    </CardShell>
  );
};
