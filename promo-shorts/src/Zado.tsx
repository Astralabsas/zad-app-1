// زادو بنفس رسمة website/components/Zado.tsx وألوانه، بس الحركة محسوبة من رقم الفريم.
export type Mood = 'idle' | 'happy' | 'surprised' | 'think' | 'wink';

export const Zado = ({frame, mood, size}: {frame: number; mood: Mood; size: number}) => {
  const breath = 1 + Math.sin(frame / 18) * 0.025;
  const blink = frame % 150 < 8 ? 0.1 : 1;
  const wave = mood === 'happy' ? Math.sin(frame / 5) * 18 : Math.sin(frame / 20) * 4;
  const eye = (cx: number, closed: boolean) =>
    closed ? (
      <path d={`M${cx - 11},154 Q${cx},138 ${cx + 11},154`} fill="none" stroke="#14181F" strokeWidth="5" strokeLinecap="round" />
    ) : (
      <g transform={`translate(${cx} 150) scale(${mood === 'surprised' ? 1.25 : 1} ${(mood === 'surprised' ? 1.25 : 1) * blink})`}>
        <ellipse rx="9.5" ry="12.5" fill="#14181F" />
        <circle cx="3.5" cy="-5" r="3.4" fill="#fff" />
        <circle cx="-3.5" cy="5" r="1.7" fill="#fff" opacity="0.8" />
      </g>
    );
  return (
    <svg viewBox="0 0 240 264" width={size} height={size * 1.1} style={{overflow: 'visible'}}>
      <defs>
        <radialGradient id="zb" cx="36%" cy="28%" r="80%">
          <stop offset="0%" stopColor="#8BF0C4" />
          <stop offset="38%" stopColor="#37C98E" />
          <stop offset="78%" stopColor="#1C9A6E" />
          <stop offset="100%" stopColor="#0B6B4E" />
        </radialGradient>
      </defs>
      <ellipse cx="120" cy="246" rx="62" ry="9" fill="#064E3B" opacity="0.18" />
      <g transform={`translate(120 230) scale(${2 - breath} ${breath}) translate(-120 -230)`}>
        <ellipse cx="86" cy="230" rx="20" ry="11" fill="#1C9A6E" />
        <ellipse cx="154" cy="230" rx="20" ry="11" fill="#1C9A6E" />
        <path d="M120,66 C170,66 206,104 206,158 C206,206 172,230 120,230 C68,230 34,206 34,158 C34,104 70,66 120,66 Z" fill="url(#zb)" />
        <ellipse cx="88" cy="102" rx="28" ry="13" fill="#fff" opacity="0.28" transform="rotate(-24 88 102)" />
        <g transform={`rotate(${wave} 52 170)`}>
          <ellipse cx="38" cy="170" rx="13" ry="17" fill="#37C98E" />
        </g>
        <g transform={`rotate(${-wave} 188 170)`}>
          <ellipse cx="202" cy="170" rx="13" ry="17" fill="#37C98E" />
        </g>
        <ellipse cx="74" cy="172" rx="12" ry="6.5" fill="#FF9DB2" opacity="0.8" />
        <ellipse cx="166" cy="172" rx="12" ry="6.5" fill="#FF9DB2" opacity="0.8" />
        {eye(94, mood === 'happy')}
        {eye(146, mood === 'happy' || mood === 'wink')}
        {mood === 'happy' || mood === 'wink' ? (
          <path d="M108,170 Q120,190 132,170 Z" fill="#7A1F2B" stroke="#14181F" strokeWidth="2.5" strokeLinejoin="round" />
        ) : mood === 'surprised' || mood === 'think' ? (
          <ellipse cx="120" cy="178" rx="6" ry={mood === 'surprised' ? 9 : 4} fill="#14181F" />
        ) : (
          <path d="M111,172 Q120,181 129,172" fill="none" stroke="#14181F" strokeWidth="3.5" strokeLinecap="round" />
        )}
        <g transform={`rotate(${Math.sin(frame / 14) * 6} 120 68)`}>
          <line x1="120" y1="68" x2="120" y2="50" stroke="#2E8B4A" strokeWidth="5" strokeLinecap="round" />
          <ellipse cx="106" cy="46" rx="15" ry="6.5" fill="#45BF68" transform="rotate(26 106 46)" />
          <ellipse cx="134" cy="46" rx="15" ry="6.5" fill="#45BF68" transform="rotate(-26 134 46)" />
        </g>
      </g>
    </svg>
  );
};
