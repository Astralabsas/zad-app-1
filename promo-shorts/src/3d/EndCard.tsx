import React from 'react';
import {AbsoluteFill, Img, staticFile} from 'remotion';
import {clamp, pop} from './math';
import type {Dialect} from './script';

/** اللوجو والطلب في آخر الحلقة */
export const EndCard = ({t, dialect, visible, at = 40.4, bottom = 470}: {t: number; dialect: Dialect; visible: number; at?: number; bottom?: number}) => {
  if (visible <= 0) return null;
  const s = pop(t, at);
  return (
    <AbsoluteFill dir="rtl" style={{justifyContent: 'flex-end', alignItems: 'center', paddingBottom: bottom, fontFamily: 'Cairo', opacity: visible}}>
      <div style={{transform: `scale(${s})`, opacity: clamp(s * 3), background: '#fdfaf3', borderRadius: 52, padding: '30px 60px', display: 'flex', flexDirection: 'column', alignItems: 'center', boxShadow: '0 30px 60px #0008'}}>
        <div style={{display: 'flex', alignItems: 'center', gap: 22}}>
          <Img src={staticFile('logo.svg')} style={{width: 120, height: 120}} />
          <span style={{fontSize: 120, fontWeight: 900, color: '#14573f'}}>زاد</span>
        </div>
        <div style={{fontSize: 52, fontWeight: 900, color: '#fff', background: '#17825a', borderRadius: 30, padding: '8px 44px'}}>حمّله من Google Play</div>
        <div style={{fontSize: 40, fontWeight: 800, color: '#1b2420', marginTop: 14}}>{dialect === 'eg' ? 'اكتب مصيبتك لزادو في كومنت' : 'اكتب مشكلتك لزادو في تعليق'}</div>
      </div>
    </AbsoluteFill>
  );
};
