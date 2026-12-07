export type Who = 'sara' | 'tarek' | 'malak';
export type Face = 'angry' | 'shock' | 'innocent' | 'sly' | 'happy';

const look = {
  sara: {skin: '#E8B58F', cloth: '#D95726', hair: '#7A3E6B'},
  tarek: {skin: '#D9A273', cloth: '#3B5BA5', hair: '#2A1E17'},
  malak: {skin: '#EBBB95', cloth: '#E0A526', hair: '#3A2418'},
};

export const Person = ({who, face, frame, size}: {who: Who; face: Face; frame: number; size: number}) => {
  const c = look[who];
  const blink = (frame + 40) % 130 < 7 ? 0.12 : 1;
  const shake = face === 'angry' ? Math.sin(frame / 2.2) * 3 : 0;
  const brow = face === 'angry' ? 14 : face === 'shock' ? -6 : face === 'innocent' ? -10 : 0;
  const side = face === 'sly' ? 6 : face === 'innocent' ? -5 : 0;
  return (
    <svg viewBox="0 0 300 360" width={size} height={size * 1.2} style={{overflow: 'visible'}}>
      <g transform={`translate(${shake} ${Math.sin(frame / 16) * 3})`}>
        <path d="M40,360 C40,262 90,232 150,232 C210,232 260,262 260,360 Z" fill={c.cloth} />
        {who === 'sara' && <path d="M52,300 C30,150 70,40 150,40 C230,40 270,150 248,300 Z" fill={c.hair} />}
        {who === 'malak' && (
          <g fill={c.hair}>
            <circle cx="52" cy="120" r="34" />
            <circle cx="248" cy="120" r="34" />
          </g>
        )}
        <ellipse cx="150" cy="150" rx="82" ry="92" fill={c.skin} />
        {who === 'tarek' && <path d="M66,140 C60,50 120,40 160,46 C216,50 244,80 234,140 C220,100 190,92 150,92 C108,92 80,104 66,140 Z" fill={c.hair} />}
        {who === 'tarek' && <path d="M84,186 C96,250 204,250 216,186 C190,214 110,214 84,186 Z" fill={c.hair} opacity="0.85" />}
        {who === 'malak' && <path d="M70,128 C70,56 230,56 230,128 C200,92 100,92 70,128 Z" fill={c.hair} />}
        {who === 'sara' && <path d="M70,130 C74,62 226,62 230,130 C200,96 100,96 70,130 Z" fill={c.hair} />}
        <g stroke="#2A1E17" strokeWidth="7" strokeLinecap="round">
          <line x1="96" y1={122 - brow / 2} x2="132" y2={122 + brow / 2} />
          <line x1="168" y1={122 + brow / 2} x2="204" y2={122 - brow / 2} />
        </g>
        {[116, 184].map((x) => (
          <g key={x} transform={`translate(${x} 150) scale(1 ${blink})`}>
            <ellipse rx={face === 'shock' ? 17 : 13} ry={face === 'shock' ? 19 : 14} fill="#fff" />
            <circle cx={side} r={face === 'shock' ? 5 : 8} fill="#14181F" />
          </g>
        ))}
        {face === 'shock' && <ellipse cx="150" cy="202" rx="16" ry="22" fill="#6E1F27" />}
        {face === 'angry' && <path d="M122,206 Q150,184 178,206 Q150,200 122,206 Z" fill="#6E1F27" stroke="#6E1F27" strokeWidth="6" strokeLinejoin="round" />}
        {face === 'innocent' && <path d="M128,200 Q139,192 150,200 T172,200" fill="none" stroke="#6E1F27" strokeWidth="6" strokeLinecap="round" />}
        {face === 'sly' && <path d="M124,198 Q158,214 178,188" fill="none" stroke="#6E1F27" strokeWidth="7" strokeLinecap="round" />}
        {face === 'happy' && <path d="M122,192 Q150,232 178,192 Z" fill="#6E1F27" />}
      </g>
    </svg>
  );
};
