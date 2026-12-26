import React from 'react';
import {AbsoluteFill, Img, staticFile, Easing, Sequence} from 'remotion';
import {useT, lerp, pop, Mark} from '../kit';
import {Shot} from '../film';
import {cuts} from '../episode';
import {K, GOLD, txt, Au, Plate, Rule, Night, Dust, Notif, Logo, Note, Act, VfxPlate, Day27Card, BankAlert} from './kit4';
import EDIT from './edit.json';

const {Cuts, cutOf, useIn} = cuts(EDIT);
const st = (sc, id) => Math.round(cutOf(sc, id).s * 30) / 30;
const gap = (sc) => { const c = EDIT.cuts[sc].find(x => !x.id); return [Math.round(c.s * 30) / 30, Math.round((c.s + c.d) * 30) / 30]; };

const Dim = ({o = .45}) => <AbsoluteFill style={{background: `linear-gradient(#060a1866,#060a18${Math.round(o * 255).toString(16).padStart(2, '0')} 50%,#060a18d0)`}} />;
const Black = ({children}) => <AbsoluteFill style={{background: '#050814'}}>{children}</AbsoluteFill>;
const Flash = ({s, d = .34, c = '#fff3d0'}) => {
  const t = useT();
  const o = t < s || t > s + d ? 0 : lerp(t, s, s + d, .85, 0, Easing.out(Easing.quad));
  return o ? <AbsoluteFill style={{background: c, opacity: o}} /> : null;
};

// ١. الهوك — السؤال + تصادم القسطين مع مؤثر EffectCraft
export const Hook = ({at}) => {
  const on = useIn('hook');
  const d1 = at('ألفين'), hit = at('ضربة'), q = at('قسطين'), k = at('طيب');
  return (
    <Black>
      <Cuts id="hook" />
      <Dim o={.4} />
      {on('4a1') ? (
        <>
          <Plate y={220} s={0} size={62} c={K.gold}>يوم 27 من الشهر</Plate>
          <Au y={1080} s={at('الراتب')} size={132}>نزل الراتب الصبح</Au>
        </>
      ) : null}
      {on('4a2') ? (
        <>
          <BankAlert title="قسط السيارة" amount="1,850" y={320} s={d1} accent="#ff5a52" />
          <BankAlert title="قسط المكيف" amount="950" y={535} s={d1 + 0.45} accent="#e9a940" />
          <Au y={1020} s={hit} size={130}><bdi dir="ltr">−2,800</bdi> ريال</Au>
          <Plate y={1205} s={hit + 0.15} size={64} c="#fff" style={{background: 'linear-gradient(#c9241fe8,#8c120ef2)', borderColor: '#ff7066'}}>في ضربة وحدة!</Plate>
        </>
      ) : null}
      {on('4a3') ? (
        <>
          <Sequence from={Math.round(q * 30)} layout="none">
            <VfxPlate src="e4_impact_vfx" s={0} opacity={0.95} mode="screen" />
          </Sequence>
          <Flash s={q + 0.4} d={0.28} c="#ff8a7a" />
          <Au y={260} s={q} size={156}>قسطين</Au>
          <Au y={460} s={at('نفس')} size={92} plain="#fff">في نفس اليوم</Au>
          <Au y={1140} s={at('وراتب')} size={126}>وراتب واحد!</Au>
        </>
      ) : null}
      {on('4a4') ? (
        <>
          <Dim o={.48} />
          <Au y={950} s={k} size={172}>طيب...</Au>
          <Au y={1155} s={at('كيف')} size={132} plain="#fff">كيف صارت؟</Au>
        </>
      ) : null}
      <Act />
    </Black>
  );
};

// ٢. ختم «حكاية بيت» + خلفية EffectCraft الذهبية
export const Sting = () => {
  const t = useT(), p = lerp(t, .1, .65, 0, 1);
  return (
    <Black>
      <Shot id="4st" />
      <Dim o={.58} />
      <VfxPlate src="e4_sting_vfx" s={0} opacity={0.92} mode="screen" />
      <Dust seed={9} />
      <Rule y={740} s={.1} w={760} />
      <Rule y={1110} s={.1} w={760} />
      <div style={{position: 'absolute', top: 755, width: 1080, textAlign: 'center', direction: 'rtl', fontFamily: 'Rakkas', fontSize: 270, lineHeight: 1.2, background: GOLD, WebkitBackgroundClip: 'text', color: 'transparent', filter: `drop-shadow(0 10px 30px #000) blur(${(1 - p) * 14}px)`, opacity: p, transform: `scale(${1.12 - .12 * p})`}}>حكاية بيت</div>
      <Au y={1135} s={.6} size={64} w={700} plain="#fff">الحلقة 4: أقساط أبو فهد</Au>
    </Black>
  );
};

// ٣. التحقيق — قسط السيارة + قسط المكيف (الاتنين يوم ٢٧!)
const BillCard = ({n, title, amount, day, s, accent = K.gold}) => {
  const t = useT();
  if (t < s) return null;
  const p = pop(t, s, 0.34);
  return (
    <div style={{
      position: 'absolute', left: 100, right: 100, top: 215,
      transform: `scale(${p})`, opacity: Math.min(1, p * 1.4),
      background: 'linear-gradient(135deg,#0d1730f0,#070c1cf5)',
      border: `2.5px solid ${accent}`, borderRadius: 30,
      padding: '26px 36px', direction: 'rtl',
      boxShadow: `0 26px 70px #000c, 0 0 32px ${accent}33`,
    }}>
      <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'center'}}>
        <span style={{...txt(34, 800, accent)}}>القسط #{n} · يوم {day}</span>
        <span style={{...txt(54, 900, '#fff')}}>{amount} ريال</span>
      </div>
      <div style={{...txt(62, 900, '#fff'), textAlign: 'right', marginTop: 8}}>{title}</div>
    </div>
  );
};

export const Who = ({at}) => {
  const on = useIn('who');
  return (
    <Black>
      <Cuts id="who" />
      <Dim o={.35} />
      {on('4b1') ? (
        <>
          <BillCard n={1} title="قسط السيارة" amount="1,850" day="27" s={at('قسط')} accent={K.gold} />
          <Mark k="ellipse" p={[230, 265, 290, 95]} s={at('ألف')} c="#ff5a52" w={8} seed={4} />
        </>
      ) : null}
      {on('4b2') ? (
        <>
          <BillCard n={2} title="قسط المكيف" amount="950" day="27" s={at('يوم')} accent="#ff5a52" />
          <Plate y={1180} s={at('تسعمية')} size={68} c="#fff" style={{background: 'linear-gradient(#c9241fe8,#8c120ef2)', borderColor: '#ff7066'}}>برضو يوم 27!</Plate>
        </>
      ) : null}
      <Act />
    </Black>
  );
};

// ٤. كل واحد في جزيرة + كلمة الجدة
export const Twist = ({at}) => {
  const on = useIn('twist');
  return (
    <Black>
      <Cuts id="twist" />
      <Dim o={.38} />
      {on('4c1') ? <Plate y={240} s={at('ما')} size={78}>ما قلت لي!</Plate> : null}
      {on('4c2') ? <Plate y={240} s={at('يعني')} size={70}>يعني ما فيه طلعة؟</Plate> : null}
      {on('4c3') ? (
        <>
          <Au y={950} s={at('المشكلة', 0)} size={96} plain="#fff">المشكلة مو في القسط</Au>
          <Au y={1100} s={at('ما', 2)} size={134}>إنك ما حجزته!</Au>
        </>
      ) : null}
      <Act />
    </Black>
  );
};

// ٥. التصعيد — الرصيد الوهمي ١٠,٦٠٠ + عد تنازلي ليوم ٢٧ + تصادم EffectCraft
export const More = ({at}) => {
  const on = useIn('more');
  const col = at('وارتطم');
  return (
    <Black>
      <Cuts id="more" />
      <Dim o={.4} />
      {on('4d1') ? (
        <>
          <Plate y={220} s={0} size={58} c={K.gold}>قبلها بأسبوع</Plate>
          <Au y={1020} s={at('عشرة')} size={172}>10,600</Au>
          <Au y={1205} s={at('ريال')} size={78} plain="#fff">حسبها كلها له!</Au>
        </>
      ) : null}
      {on('4d2') ? (
        <>
          <Plate y={240} s={at('اشترى')} size={72}>اشترى · طلب · عزم</Plate>
        </>
      ) : null}
      {on('4d3') ? (
        <>
          <Day27Card s={at('لين')} flipFrom={20} flipTo={27} dur={1.15} y={640} />
          <Note>طريق الملك فهد، الرياض · Francisco Anzola · CC BY 2.0</Note>
        </>
      ) : null}
      {on('4d4') ? (
        <>
          <Sequence from={Math.round(col * 30)} layout="none">
            <VfxPlate src="e4_impact_vfx" s={0} opacity={0.95} mode="screen" />
          </Sequence>
          <Flash s={col + 0.35} d={0.28} c="#ff7066" />
          <Au y={250} s={col} size={136}>ارتطم القسطين</Au>
          <Au y={1150} s={at('الساعة')} size={112} plain="#fff">في نفس الساعة!</Au>
        </>
      ) : null}
      {!on('4d3') ? <Act /> : null}
    </Black>
  );
};

// ٦. الحقيقة
export const Father = ({at}) => (
  <Black>
    <Cuts id="father" />
    <Dim o={.42} />
    <Au y={920} s={at('ما')} size={126} plain="#fff">الراتب ما طار...</Au>
    <Au y={1090} s={at('محجوز')} size={170}>كان محجوز!</Au>
    <Act />
  </Black>
);

// ٧. الإحصائية الموثّقة (البنك المركزي السعودي ساما — ٤٩١ مليار ريال + ثلث الراتب)
const SamaData = ({at}) => {
  const t = useT();
  const s = at('القروض'), numT = at('أربعمية'), thirdT = at('وثلث');
  const val = Math.round(lerp(t, numT, numT + 1.4, 0, 491, Easing.out(Easing.cubic)));
  const barW = lerp(t, thirdT, thirdT + 0.9, 0, 33.3, Easing.out(Easing.cubic));
  return (
    <Night>
      <Dust seed={4} />
      <Plate y={220} s={s} size={48} pad="14px 38px 22px" c={K.gold}>القروض الاستهلاكية في السعودية</Plate>
      <div style={{
        position: 'absolute', top: 345, width: 1080, textAlign: 'center',
        fontFamily: 'Alex', fontWeight: 900, fontSize: 300, lineHeight: 1.0,
        background: GOLD, WebkitBackgroundClip: 'text', color: 'transparent',
        opacity: t < numT ? 0 : 1,
      }}>{val}</div>
      <Au y={655} s={at('مليار')} size={102} plain="#fff">مليار ريال</Au>

      {t >= thirdT - 0.1 ? (
        <div style={{
          position: 'absolute', left: 120, right: 120, top: 860,
          opacity: lerp(t, thirdT - 0.1, thirdT + 0.25, 0, 1),
          background: '#0d1730e6', border: `2px solid ${K.gold}`, borderRadius: 28, padding: '30px 34px',
          direction: 'rtl',
        }}>
          <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 18}}>
            <span style={txt(42, 800, '#fff')}>سقف استقطاع الأقساط من الراتب</span>
            <span style={txt(58, 900, '#ff6f69')}>{barW.toFixed(1)}%</span>
          </div>
          <div style={{height: 36, borderRadius: 18, background: '#1e2c52', overflow: 'hidden'}}>
            <div style={{width: `${barW}%`, height: '100%', background: 'linear-gradient(90deg,#e9a940,#e03b33)', borderRadius: 18}} />
          </div>
          <div style={{...txt(34, 700, '#f3dcae'), textAlign: 'right', marginTop: 18}}>ثلث الراتب محجوز... قبل لا تبدأ الشهر!</div>
        </div>
      ) : null}

      <Note>المصدر: البنك المركزي السعودي (ساما)، النشرة الإحصائية يوليو 2026 وضوابط التمويل المسؤول</Note>
    </Night>
  );
};

export const Waste = ({at}) => {
  const t = useT(), [a] = gap('waste');
  return (
    <Black>
      <Cuts id="waste" />
      {t < a ? (
        <>
          <Dim o={.35} />
          <Au y={1080} s={at('ومو')} size={136}>ومو لحاله!</Au>
          <Note>كافد، الرياض · تصوير حقيقي</Note>
        </>
      ) : <SamaData at={at} />}
    </Black>
  );
};

// ٨. دخول زادو — مع هالة EffectCraft بألوان بطاقة شخصية زادو (#7AE3B6 / #A6F5D9)
export const Reveal = ({at}) => {
  const z = at('زادو');
  return (
    <Black>
      <Cuts id="reveal" />
      <Sequence from={Math.max(0, Math.round((z - 0.15) * 30))} layout="none">
        <VfxPlate src="e4_zado_vfx" s={0} opacity={0.95} mode="screen" />
      </Sequence>
      <Flash s={z} d={.32} c={K.cyan} />
      <Au y={215} s={z + .08} size={265} sh="#0b3b2a">زادو</Au>
    </Black>
  );
};

// ٩. الشاشات الحقيقية من تطبيق فلاتر (obl_list.png -> obl_budget.png) بإحداثيات BOX الدقيقة
const PW = 640, PK = PW / 1080, PH = 2400 * PK;
const Phone = ({img, img2, x2 = 99, s = 0, ry = [-14, 7], rx = 5, k = [1, 1], fy = [0, 0], a = 0, b = 1, children, top = 260}) => {
  const t = useT();
  const p = lerp(t, s, s + .65, 0, 1, Easing.out(Easing.cubic));
  const q = lerp(t, a, b, 0, 1, Easing.bezier(.5, 0, .15, 1));
  const z = k[0] + (k[1] - k[0]) * q, Y = fy[0] + (fy[1] - fy[0]) * q;
  return (
    <AbsoluteFill style={{perspective: 2200}}>
      <div style={{
        position: 'absolute', left: 540 - PW / 2, top: top + (1 - p) * 460, width: PW, height: PH, opacity: p,
        transformStyle: 'preserve-3d',
        transform: `translateY(${Y}px) scale(${z}) rotateY(${ry[0] + (ry[1] - ry[0]) * lerp(t, s, s + 8, 0, 1, Easing.out(Easing.quad))}deg) rotateX(${rx}deg)`,
      }}>
        <div style={{position: 'absolute', inset: -15, borderRadius: 84, background: 'linear-gradient(120deg,#f3d79b,#8a6426 30%,#f0cf8b 55%,#6f4f1c)', boxShadow: '0 70px 140px #000d,0 0 90px #7ae3b633'}} />
        <div style={{position: 'absolute', inset: -7, borderRadius: 77, background: '#0b0d14'}} />
        <div style={{position: 'absolute', inset: 0, borderRadius: 70, overflow: 'hidden'}}>
          <Img src={staticFile(`app/${img}.png`)} style={{width: PW, height: PH}} />
          {img2 ? <Img src={staticFile(`app/${img2}.png`)} style={{position: 'absolute', left: 0, top: 0, width: PW, height: PH, opacity: lerp(t, x2, x2 + .35, 0, 1)}} /> : null}
          {children}
        </div>
      </div>
    </AbsoluteFill>
  );
};

const Base = () => <AbsoluteFill style={{background: 'linear-gradient(#0000 60%,#070c1ce0 70%,#070c1c 76%)'}} />;
const Ring = ({box, s, out = 99, c = '#e0861a'}) => {
  const t = useT();
  if (t < s || t >= out) return null;
  const [a, b, d, e] = box.map(v => v * PK);
  const p = lerp(t, s, s + .28, 0, 1, Easing.out(Easing.cubic));
  return (
    <div style={{
      position: 'absolute', left: a - 12, top: b - 10, width: d - a + 24, height: e - b + 20,
      borderRadius: 20, border: `5px solid ${c}`, opacity: p, transform: `scale(${1.28 - .28 * p})`,
      boxShadow: `0 0 0 5px ${c}33, 0 0 36px ${c}88`,
    }} />
  );
};

export const Features = ({at}) => {
  const t = useT(), [, b] = gap('features');
  const carT = at('السيارة'), acT = at('المكيف'), dayT = at('بموعده'), resT = at('وزاد'), availT = at('المتاح');
  return (
    <Black>
      {t < b ? (
        <Night>
          <Dust seed={5} />
          <Phone
            img="obl_list"
            img2="obl_budget"
            x2={resT}
            s={0}
            top={310}
            a={carT - 0.1}
            b={resT + 0.5}
            k={[0.88, 1.16]}
            fy={[-165, 45]}
          >
            {/* إحداثيات حقيقية من obl_list.png */}
            <Ring box={[160, 820, 920, 945]} s={0.35} out={carT} c={K.gold} />
            <Ring box={[90, 1075, 1000, 1295]} s={carT} out={resT} c="#e05a33" />
            <Ring box={[90, 1460, 1000, 1680]} s={acT} out={resT} c="#e05a33" />
            {/* إحداثيات حقيقية من obl_budget.png: المتاح + محجوز 6,500 */}
            <Ring box={[90, 1010, 1005, 1320]} s={resT + 0.25} out={b} c={K.mint} />
          </Phone>
          <Base />
          {t < carT ? <Plate y={1205} s={0.2} size={62}>إجمالي الالتزامات: 6,500 ر.س</Plate> : null}
          {t >= carT && t < dayT ? <Plate y={1205} s={carT} size={60} c="#fff" style={{background: 'linear-gradient(#c9241fe8,#8c120ef2)', borderColor: '#ff7066'}}>السيارة + المكيف · بعد يومين</Plate> : null}
          {t >= dayT && t < resT ? <Plate y={1205} s={dayT} size={64}>كل قسط بموعده قدّامك</Plate> : null}
          {t >= resT && t < availT ? <Plate y={1205} s={resT} size={62} c="#fff" style={{background: 'linear-gradient(#1b734ef0,#0c3b2af5)', borderColor: K.mint}}>محجوز 6,500 ر.س من الراتب</Plate> : null}
          {t >= availT ? <Plate y={1205} s={availT} size={64} c="#071c15" style={{background: 'linear-gradient(#a6f5d9f5,#7ae3b6f5)', borderColor: '#fff', boxShadow: '0 24px 60px #000a'}}>المتاح الحقيقي: 4,100 ر.س</Plate> : null}
          <Notif y={520} s={dayT + 0.15} out={resT} icon={<Logo />} app="زاد" title="قسطان مستحقان بعد يومين" body="قسط السيارة 1,850 + قسط المكيف 950 ر.س" />
          <Note>شاشة حقيقية من التطبيق، والأرقام للتوضيح</Note>
        </Night>
      ) : null}
      <Cuts id="features" />
      {t >= b ? (
        <>
          <Sequence from={Math.round(b * 30)} layout="none">
            <VfxPlate src="e4_zado_vfx" s={0} opacity={0.65} mode="screen" />
          </Sequence>
          <Au y={215} s={b + 0.05} size={124} sh="#0b3b2a">من أول يوم!</Au>
        </>
      ) : null}
    </Black>
  );
};

// ١٠. البيت الرقمي — برج المملكة
export const Family = ({at}) => (
  <Black>
    <Cuts id="family" />
    <Dim o={.32} />
    <Au y={950} s={at('اللي', 0)} size={102} plain="#fff">يعرف اللي له...</Au>
    <Au y={1105} s={at('عليه')} size={136}>واللي عليه!</Au>
    <Note>برج المملكة، الرياض · Sammy Six · CC BY 2.0</Note>
  </Black>
);

// ١١. القفلة + CTA
export const Cta = ({at}) => {
  const t = useT(), e = st('cta', '4j2'), z = at('زاد'), h = at('حمّله'), q = at('واكتب');
  return (
    <Black>
      <Cuts id="cta" />
      {t < e ? (
        <>
          <Dim o={.28} />
          <Plate y={1185} s={at('مرتاح')} size={70} c="#fff" style={{background: 'linear-gradient(#1b734ef0,#0c3b2af5)', borderColor: K.mint}}>ليلة 27... وهو مرتاح</Plate>
          <Act />
        </>
      ) : (
        <>
          <Dust seed={7} />
          <div style={{position: 'absolute', left: 540, top: 290, transform: `translate(-50%,-50%) scale(${pop(t, e)})`, display: 'flex', alignItems: 'center', gap: 24, direction: 'rtl'}}>
            <div style={{width: 200, height: 200, borderRadius: 52, background: '#fcf9f0', display: 'grid', placeItems: 'center', boxShadow: `0 0 0 4px ${K.mint}`}}>
              <Logo w={174} />
            </div>
            <div style={txt(220, 900, '#fcf9f0')}>زاد</div>
          </div>
          <Au y={460} s={z + .4} out={h} size={70} w={700}>تدبير ذكي لبيت هادئ</Au>
          <Plate y={450} s={h} out={q} size={70} c="#071c15" style={{background: 'linear-gradient(#a6f5d9f5,#7ae3b6f5)', borderColor: '#fff'}}>حمّله من Google Play</Plate>
          <Au y={420} s={q} size={102}>كم قسط يطيح عليك</Au>
          <Au y={555} s={at('في')} size={92} plain="#fff">في نفس اليوم؟</Au>
        </>
      )}
    </Black>
  );
};

// ١٢. السلوجن + تشويقة الحلقة ٥ («السلفة المنسية»)
export const Outro = ({at}) => {
  const t = useT(), e = st('outro', '4k2');
  return (
    <Black>
      <Cuts id="outro" />
      {t < e ? (
        <>
          <Au y={200} s={at('بيت')} size={170}>بيت واحد</Au>
          <Au y={420} s={at('على')} size={84} plain="#fff">على نفس الصفحة</Au>
          <Act />
        </>
      ) : (
        <>
          <Dim o={.38} />
          <Plate y={210} s={at('والحلقة')} size={64} c={K.gold}>الحلقة الجاية</Plate>
          <Au y={1000} s={at('سلفة')} size={142}>سلفة منسية</Au>
          <Au y={1185} s={at('ومين')} size={96} plain="#fff">ومين عليه لمين؟</Au>
          <Act />
        </>
      )}
    </Black>
  );
};
