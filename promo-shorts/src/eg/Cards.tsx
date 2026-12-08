// كروت زاد: رسومات توضيحية للميزة (مش لقطات من التطبيق).
import React from 'react';
import {AbsoluteFill, Img, staticFile} from 'remotion';
import type {CardName} from './story';

const CARDS: Record<Exclude<CardName, 'end'>, {title: string; rows: string[]}> = {
  photo: {title: 'صوّر التلاجة', rows: ['بيض', 'جبنة', 'شبت']},
  recipe: {title: 'من اللي في البيت', rows: ['صينية فراخ بالبطاطس', 'رز بالشعرية']},
  list: {title: 'قائمة المشتريات', rows: ['طماطم', 'خيار', 'بسبوسة']},
  pharmacy: {title: 'صيدليات قريبة منك', rows: ['على حسب مكانك', 'بعد إذن الموقع']},
  dose: {title: 'تذكير الدوا', rows: ['دوا الضغط', 'الصبح قبل الفطار']},
};

const box: React.CSSProperties = {background: '#fffaf0', borderRadius: 38, border: '7px solid #0f4f3c', boxShadow: '0 14px 0 #0003', fontFamily: 'Cairo', color: '#1f1712'};

export const Card = ({name, age}: {name: CardName; age: number}) => {
  const pop = 1 - Math.exp(-9 * age) * Math.cos(11 * age);
  if (name === 'end') {
    return (
      <AbsoluteFill style={{alignItems: 'center', justifyContent: 'flex-end', paddingBottom: 190}}>
        <div dir="rtl" style={{...box, background: '#0f4f3c', color: '#fff', padding: '20px 60px', textAlign: 'center', transform: `scale(${pop})`}}>
          <div style={{fontSize: 84, fontWeight: 900}}>«زاد».. بيتك الرقمي</div>
          <div style={{fontSize: 46, fontWeight: 700, color: '#9ff0c9'}}>حمّله من Google Play</div>
        </div>
      </AbsoluteFill>
    );
  }
  const card = CARDS[name];
  return (
    <AbsoluteFill style={{alignItems: 'center', justifyContent: 'flex-end', paddingBottom: 130}}>
      <div dir="rtl" style={{...box, width: 760, padding: '16px 40px 22px', transform: `scale(${pop})`}}>
        <div style={{display: 'flex', alignItems: 'center', gap: 18}}>
          <Img src={staticFile('assets/zado/happy_0.png')} style={{width: 84, height: 84}} />
          <div style={{fontSize: 50, fontWeight: 900, color: '#0f4f3c'}}>{card.title}</div>
        </div>
        {card.rows.map((row, i) => (
          <div key={row} style={{fontSize: 44, fontWeight: 700, borderTop: '3px dashed #e2d2b4', padding: '4px 0', opacity: age > 0.25 + i * 0.28 ? 1 : 0}}>
            {row}
          </div>
        ))}
      </div>
    </AbsoluteFill>
  );
};
