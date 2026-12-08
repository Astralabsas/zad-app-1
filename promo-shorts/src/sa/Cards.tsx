// كروت زاد: رسومات توضيحية للميزة (مش لقطات من التطبيق)، وكلامها من السكريبت بس.
import React from 'react';
import {AbsoluteFill, Img, staticFile} from 'remotion';
import type {CardName} from './story';

const CARDS: Record<Exclude<CardName, 'end'>, {title: string; rows: string[]}> = {
  warranty: {title: 'صيانة المنزل والضمان', rows: ['ضمان المكيّف يخلص بكرة', 'فنيين وثقتوا فيهم قبل', 'أولهم فني التكييف']},
  next: {title: 'الصيانة الجاية', rows: ['صيانة المكيّف', 'بعد ٦ شهور', 'قبل الصيف الجاي']},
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
    <AbsoluteFill style={{alignItems: 'center', justifyContent: 'flex-end', paddingBottom: 55}}>
      <div dir="rtl" style={{...box, width: 860, padding: '8px 36px 14px', transform: `scale(${pop})`}}>
        <div style={{display: 'flex', alignItems: 'center', gap: 18}}>
          <Img src={staticFile('assets/zado/happy_0.png')} style={{width: 84, height: 84}} />
          <div style={{fontSize: 60, fontWeight: 900, color: '#0f4f3c'}}>{card.title}</div>
        </div>
        {card.rows.map((row, i) => (
          <div key={row} style={{fontSize: 50, lineHeight: 1.35, fontWeight: 700, borderTop: '3px dashed #e2d2b4', opacity: age > 0.25 + i * 0.28 ? 1 : 0}}>
            {row}
          </div>
        ))}
      </div>
    </AbsoluteFill>
  );
};
