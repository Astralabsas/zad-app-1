// إطار الكارت وكارت النهاية (نفس شكل «المكيّف»).
import React from 'react';
import {AbsoluteFill, Img, staticFile} from 'remotion';

const box: React.CSSProperties = {background: '#fffaf0', borderRadius: 38, border: '7px solid #0f4f3c', boxShadow: '0 14px 0 #0003', fontFamily: 'Cairo', color: '#1f1712'};
const popAt = (age: number) => 1 - Math.exp(-9 * age) * Math.cos(11 * age);

export const CardShell = ({title, note, age, children}: {title: string; note?: string; age: number; children: React.ReactNode}) => (
  <AbsoluteFill style={{alignItems: 'center', justifyContent: 'flex-end', paddingBottom: 55}}>
    <div dir="rtl" style={{...box, width: 880, padding: '8px 36px 14px', transform: `scale(${popAt(age)})`}}>
      <div style={{display: 'flex', alignItems: 'center', gap: 18}}>
        <Img src={staticFile('assets/zado/happy_0.png')} style={{width: 84, height: 84}} />
        <div style={{fontSize: 60, fontWeight: 900, color: '#0f4f3c', whiteSpace: 'nowrap'}}>{title}</div>
        {note ? <div style={{marginRight: 'auto', fontSize: 34, fontWeight: 700, color: '#7a6a58', whiteSpace: 'nowrap'}}>{note}</div> : null}
      </div>
      {children}
    </div>
  </AbsoluteFill>
);

export const EndCard = ({age}: {age: number}) => (
  <AbsoluteFill style={{alignItems: 'center', justifyContent: 'flex-end', paddingBottom: 190}}>
    <div dir="rtl" style={{...box, background: '#0f4f3c', color: '#fff', padding: '20px 60px', textAlign: 'center', transform: `scale(${popAt(age)})`}}>
      <div style={{fontSize: 84, fontWeight: 900}}>«زاد».. بيتك الرقمي</div>
      <div style={{fontSize: 46, fontWeight: 700, color: '#9ff0c9'}}>حمّله من Google Play</div>
    </div>
  </AbsoluteFill>
);
