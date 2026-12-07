import {loadFont} from '@remotion/fonts';
import type {CSSProperties, ReactNode} from 'react';
import {AbsoluteFill, Audio, Easing, Img, Sequence, interpolate, spring, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {Person, type Face, type Who} from './People';
import {Zado, type Mood} from './Zado';
import {scripts, type Dialect, type Script} from './script';
import voices from './voices.json';

export const FPS = 60;
loadFont({family: 'Cairo', url: staticFile('cairo.ttf'), weight: '200 1000'});

// بداية كل لقطة بالثواني. مفيش لقطة أطول من ٣ ثواني.
const BEATS = ['hook', 'huda', 'tarek', 'malak', 'call', 'zadoCalm', 'scan', 'breakdown', 'left', 'thread', 'three', 'cta'] as const;
type Beat = (typeof BEATS)[number];
const STARTS = [0, 3, 5.6, 8.2, 10.8, 13, 15.4, 17.8, 20.4, 22.8, 25.6, 27.4];
const END = 31;
export const DURATION = END * FPS;

const from = (i: number) => Math.round(STARTS[i] * FPS);
const len = (i: number) => Math.round((i + 1 < STARTS.length ? STARTS[i + 1] : END) * FPS) - from(i);

const C = {ink: '#1F1F14', emerald: '#064E3B', zado: '#37C98E', mint: '#E6F4EC', rust: '#D95726', gold: '#FFD25E'};

const usePop = (delay = 0) => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  return spring({frame: frame - delay, fps, config: {damping: 12, stiffness: 170, mass: 0.7}});
};

// المنطقة الآمنة: بعيد عن أزرار تيك توك وريلز (تحت ويمين).
const Caption = ({text, color = '#fff', bg = C.ink, top = 330, size = 82}: {text: string; color?: string; bg?: string; top?: number; size?: number}) => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  return (
    <div dir="rtl" style={{position: 'absolute', top, left: 90, right: 150, display: 'flex', flexWrap: 'wrap', justifyContent: 'center', gap: '14px 16px'}}>
      {text.split(' ').map((w, i) => {
        const s = spring({frame: frame - i * 5, fps, config: {damping: 11, stiffness: 190, mass: 0.6}});
        return (
          <span key={i} style={{fontSize: size, fontWeight: 900, color, background: bg, borderRadius: 22, padding: '0 22px', lineHeight: 1.5, transform: `scale(${s}) rotate(${(1 - s) * -8}deg)`, opacity: Math.min(1, s * 2)}}>
            {w}
          </span>
        );
      })}
    </div>
  );
};

const Stage = ({bg, children}: {bg: string; children: ReactNode}) => {
  const frame = useCurrentFrame();
  const zoom = interpolate(frame, [0, 180], [1, 1.09], {extrapolateRight: 'clamp'});
  // دخول مستمر من نفس الاتجاه، كأنها كاميرا واحدة بتتحرك.
  const x = interpolate(frame, [0, 16], [-1080, 0], {extrapolateRight: 'clamp', easing: Easing.out(Easing.cubic)});
  return (
    <AbsoluteFill style={{background: bg, transform: `translateX(${x}px)`, overflow: 'hidden'}}>
      <AbsoluteFill style={{transform: `scale(${zoom})`}}>{children}</AbsoluteFill>
    </AbsoluteFill>
  );
};

const at = (top: number, style: CSSProperties = {}): CSSProperties => ({position: 'absolute', top, left: 0, width: 1080, display: 'flex', justifyContent: 'center', ...style});

const Actor = ({who, face, name}: {who: Who; face: Face; name: string}) => {
  const frame = useCurrentFrame();
  const s = usePop(4);
  return (
    <>
      <div style={at(780, {transform: `translateY(${(1 - s) * 500}px)`})}>
        <Person who={who} face={face} frame={frame} size={640} />
      </div>
      <div style={at(1440)}>
        <span dir="rtl" style={{fontSize: 44, fontWeight: 800, color: C.ink, background: '#fff', borderRadius: 40, padding: '4px 34px'}}>{name}</span>
      </div>
    </>
  );
};

const FlyingMoney = () => {
  const frame = useCurrentFrame();
  return (
    <>
      {Array.from({length: 22}, (_, i) => {
        const t = ((frame * (1.1 + (i % 5) * 0.18) + i * 37) % 190) / 190;
        const angle = (i / 22) * Math.PI * 2;
        return (
          <div key={i} style={{position: 'absolute', left: 470 + Math.cos(angle) * t * 620, top: 1150 + Math.sin(angle) * t * 500 - t * 700, width: 150, height: 80, borderRadius: 12, background: '#7CC48F', border: '6px solid #2E7D4F', transform: `rotate(${i * 47 + frame * 4}deg) scale(${0.5 + t})`}}>
            <div style={{width: 40, height: 40, borderRadius: 20, background: '#2E7D4F', margin: '14px auto'}} />
          </div>
        );
      })}
    </>
  );
};

const Hero = ({mood, size = 620, top = 820}: {mood: Mood; size?: number; top?: number}) => {
  const frame = useCurrentFrame();
  const s = usePop(2);
  return (
    <div style={at(top, {transform: `translateY(${(1 - s) * -1400}px)`})}>
      <Zado frame={frame} mood={mood} size={size} />
    </div>
  );
};

const Card = ({children, top = 600}: {children: ReactNode; top?: number}) => {
  const s = usePop(8);
  return (
    <div dir="rtl" style={{position: 'absolute', top, left: 110, width: 820, background: '#fff', borderRadius: 48, padding: 48, boxShadow: '0 30px 80px rgba(6,78,59,.22)', transform: `scale(${s})`, color: C.ink}}>
      {children}
    </div>
  );
};

const Receipt = ({scanning}: {scanning: boolean}) => {
  const frame = useCurrentFrame();
  const line = interpolate(frame, [20, 100], [0, 560], {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'});
  return (
    <div style={{position: 'relative', width: 430, height: 580, margin: '0 auto', background: '#F7F5EF', padding: 40, transform: 'rotate(-3deg)'}}>
      {Array.from({length: 9}, (_, i) => (
        <div key={i} style={{height: 20, margin: '0 0 36px', width: `${60 + ((i * 17) % 40)}%`, background: '#C9C5BA', borderRadius: 8}} />
      ))}
      {scanning && <div style={{position: 'absolute', left: 0, right: 0, top: line, height: 10, background: C.zado, boxShadow: `0 0 40px 18px ${C.zado}`}} />}
    </div>
  );
};

const Breakdown = ({t}: {t: Script}) => {
  const frame = useCurrentFrame();
  const max = Math.max(...t.amounts);
  return (
    <Card top={620}>
      {t.cats.map((cat, i) => {
        const g = interpolate(frame, [18 + i * 14, 60 + i * 14], [0, 1], {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'});
        return (
          <div key={cat} style={{marginBottom: 40}}>
            <div style={{display: 'flex', justifyContent: 'space-between', fontSize: 44, fontWeight: 800}}>
              <span>{cat}</span>
              <span>{Math.round(t.amounts[i] * g).toLocaleString('ar-EG')} {t.currency}</span>
            </div>
            <div style={{height: 34, background: C.mint, borderRadius: 20}}>
              <div style={{height: 34, width: `${(t.amounts[i] / max) * 100 * g}%`, background: i === 2 ? C.rust : C.zado, borderRadius: 20}} />
            </div>
          </div>
        );
      })}
    </Card>
  );
};

const Scene = ({beat, t}: {beat: Beat; t: Script}) => {
  const frame = useCurrentFrame();
  const shake = beat === 'hook' ? Math.sin(frame * 2.4) * interpolate(frame, [0, 40], [30, 0], {extrapolateRight: 'clamp'}) : 0;
  switch (beat) {
    case 'hook':
      return (
        <AbsoluteFill style={{background: C.rust, transform: `translateX(${shake}px)`}}>
          <FlyingMoney />
          <Caption text={t.hook} top={300} size={112} />
          <Sequence from={70} layout="none">
            <Caption text={t.hookSub} top={720} size={76} bg="#fff" color={C.rust} />
          </Sequence>
          <div style={at(1050)}><Person who="tarek" face="shock" frame={frame} size={460} /></div>
        </AbsoluteFill>
      );
    case 'huda':
      return (<Stage bg="#F6D9C8"><Actor who="huda" face="angry" name={t.names.huda} /><Caption text={t.huda} /></Stage>);
    case 'tarek':
      return (<Stage bg="#CFDCF5"><Actor who="tarek" face="innocent" name={t.names.tarek} /><Caption text={t.tarek} /></Stage>);
    case 'malak':
      return (
        <Stage bg="#FBE7B0">
          <Actor who="malak" face="sly" name={t.names.malak} />
          {Array.from({length: 7}, (_, i) => (
            <div key={i} style={{position: 'absolute', left: 90 + i * 12, top: 1500 - i * Math.min(46, frame * 1.4), width: 230, height: 44, background: '#fff', border: '3px solid #BBB4A4', transform: `rotate(${(i % 2 ? 1 : -1) * 6}deg)`}} />
          ))}
          <Caption text={t.malak} />
        </Stage>
      );
    case 'call':
      return (
        <Stage bg="#F6D9C8">
          <div style={{position: 'absolute', top: 900, left: 40}}><Person who="huda" face="shock" frame={frame} size={460} /></div>
          <div style={{position: 'absolute', top: 900, left: 580}}><Person who="tarek" face="shock" frame={frame + 30} size={460} /></div>
          <Caption text={t.call} size={104} bg={C.rust} />
        </Stage>
      );
    case 'zadoCalm':
      return (<Stage bg={C.mint}><Hero mood={frame < 40 ? 'surprised' : 'wink'} /><Caption text={t.zadoCalm} bg={C.emerald} /></Stage>);
    case 'scan':
      return (
        <Stage bg={C.mint}>
          <Card top={580}><Receipt scanning /></Card>
          <Hero mood="think" size={300} top={1330} />
          <Caption text={t.scan} bg={C.emerald} />
        </Stage>
      );
    case 'breakdown':
      return (<Stage bg={C.mint}><Breakdown t={t} /><Hero mood="idle" size={330} top={1250} /><Caption text={t.breakdown} bg={C.emerald} /></Stage>);
    case 'left': {
      const n = Math.round(interpolate(frame, [10, 70], [0, t.remaining], {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'}));
      return (
        <Stage bg={C.mint}>
          <Card top={640}>
            <div style={{textAlign: 'center', fontSize: 190, fontWeight: 900, color: C.emerald}}>{n.toLocaleString('ar-EG')}</div>
            <div style={{textAlign: 'center', fontSize: 64, fontWeight: 800}}>{t.currency}</div>
          </Card>
          <Hero mood="happy" size={440} top={1150} />
          <Caption text={t.left} bg={C.emerald} />
        </Stage>
      );
    }
    case 'thread':
      return (
        <Stage bg="#FFF4D6">
          <div style={at(700, {gap: 40})}>
            {[0, 1, 2].map((i) => (
              <div key={i} style={{width: 220, height: 300, borderRadius: 30, background: C.rust, border: '10px solid #A8401A', transform: `scale(${Math.min(1, Math.max(0, (frame - 30 - i * 18) / 8))})`}}>
                <div style={{height: 110, background: '#fff', marginTop: 90}} />
              </div>
            ))}
          </div>
          <Hero mood="wink" size={440} top={1100} />
          <Caption text={t.thread} bg={C.emerald} size={70} />
        </Stage>
      );
    case 'three':
      return (<Stage bg="#F6D9C8"><Actor who="huda" face="shock" name={t.names.huda} /><Caption text={t.three} size={150} bg={C.rust} /></Stage>);
    case 'cta': {
      const calm = interpolate(frame, [0, 45], [0, 1], {extrapolateRight: 'clamp'});
      return (
        <AbsoluteFill style={{background: C.emerald, opacity: 0.4 + calm * 0.6}}>
          <div style={at(250, {transform: `scale(${calm})`})}>
            <div style={{width: 280, height: 280, borderRadius: 80, background: '#FBFAF8', display: 'flex', alignItems: 'center', justifyContent: 'center'}}>
              <Img src={staticFile('logo.svg')} style={{width: 230, height: 230}} />
            </div>
          </div>
          <div dir="rtl" style={at(550, {fontSize: 170, fontWeight: 900, color: '#fff'})}>زاد</div>
          <Caption text={t.tagline} top={840} size={64} bg="transparent" />
          <Hero mood="happy" size={380} top={990} />
          <Caption text={t.cta} top={1440} size={46} bg="#fff" color={C.emerald} />
          <div dir="rtl" style={at(1590, {fontSize: 40, fontWeight: 800, color: C.gold})}>{t.next}</div>
        </AbsoluteFill>
      );
    }
  }
};

const SFX: Record<Beat, string> = {hook: 'thud', huda: 'whoosh', tarek: 'whoosh', malak: 'whoosh', call: 'thud', zadoCalm: 'ding', scan: 'shutter', breakdown: 'pop', left: 'ding', thread: 'pop', three: 'thud', cta: 'ding'};

export const Ep01 = ({dialect}: {dialect: Dialect}) => {
  const t = scripts[dialect];
  const recorded: string[] = voices[dialect];
  return (
    <AbsoluteFill style={{fontFamily: 'Cairo', background: C.mint}}>
      {BEATS.map((beat, i) => (
        // اللقطة بتفضل ١٦ فريم زيادة تحت اللي بعدها عشان الانتقال مايبانش فيه فراغ.
        <Sequence key={beat} from={from(i)} durationInFrames={len(i) + 16} name={beat}>
          <Scene beat={beat} t={t} />
          <Audio src={staticFile(`sfx/${SFX[beat]}.wav`)} volume={0.7} />
          {recorded.includes(beat) && <Audio src={staticFile(`voice/${dialect}/${beat}.mp3`)} />}
        </Sequence>
      ))}
      <div dir="rtl" style={{position: 'absolute', top: 150, left: 70, fontSize: 28, fontWeight: 700, color: '#fff', background: 'rgba(0,0,0,.35)', borderRadius: 20, padding: '0 18px'}}>{t.note}</div>
    </AbsoluteFill>
  );
};
