import React from 'react';
import {AbsoluteFill, Img, Sequence, staticFile, Easing} from 'remotion';
import {
  useT,
  lerp,
  pop,
  txt,
  Flash,
  C,
  Rosette,
  Tag,
  Strip,
  Stamp,
  Big,
  Src,
  Act,
  Notif,
  Logo,
  EmeraldBg,
  Dust,
  HouseThreads,
  MediaShot,
} from './kit4';
import EDIT from './edit.json';

const FPS = 30;
const F = (s) => Math.round(s * FPS);
const BaseDark = ({children}) => <AbsoluteFill style={{background: C.night}}>{children}</AbsoluteFill>;
const Dim = ({o = 0.48}) => (
  <AbsoluteFill style={{background: `linear-gradient(180deg,rgba(7,28,21,${o}),rgba(7,28,21,0.28) 55%,rgba(7,28,21,0.92))`}} />
);

const cutOf = (sc, id) => EDIT.cuts[sc].find((c) => c.id === id);
const useIn = (sc) => {
  const t = useT();
  return (id) => {
    const c = cutOf(sc, id);
    if (!c) return false;
    return t >= c.s && t < c.s + c.d;
  };
};

const SceneCuts = ({id}) => {
  const L = EDIT.cuts[id] || [];
  return L.map((c, idx) => {
    if (!c.media) return null;
    const from = F(c.s);
    const nextFrom = idx < L.length - 1 ? F(L[idx + 1].s) : F(c.s + c.d + 0.5);
    return (
      <Sequence key={c.id || idx} from={from} durationInFrames={Math.max(1, nextFrom - from)} layout="none">
        <MediaShot {...c.media} dur={c.d} />
      </Sequence>
    );
  });
};

// ── ١. الهوك: فريم 0 حيّ فوراً + إيداع الراتب ← تصادم رسالتين القسطين ─────────
export const Hook = ({at}) => {
  const t = useT();
  const on = useIn('hook');
  const m1 = at('رسالتين');
  const q1 = at('قسطين');
  return (
    <BaseDark>
      <SceneCuts id="hook" />
      {on('4a1') ? (
        <>
          <Notif y={210} s={0.18} tone="success" app="البنك · يوم 27" title="إيداع الراتب الشهري" amount="+18,000 ر.س" body="تم الإيداع في حسابك" />
          <Tag text="18,000 ريال... نزل الراتب" y={1235} s={at('الراتب')} size={64} />
          <Act />
        </>
      ) : null}
      {on('4a2') ? (
        <>
          <AbsoluteFill
            style={{
              background: 'radial-gradient(circle at 50% 45%, #ff4b3e00 38%, #ff4b3e48 100%)',
              opacity: lerp(t, m1, m1 + 0.35, 0, 1),
            }}
          />
          <Notif y={156} s={m1} compact tone="danger" app="البنك · الآن" title="خصم قسط السيارة" amount="−2,850 ر.س" body="استقطاع آلي — يوم 27" />
          <Notif y={330} s={m1 + 0.36} compact tone="danger" app="البنك · الآن" title="استحقاق دفعة الإيجار" amount="−3,500 ر.س" body="نفس اليوم — يوم 27" />
          <Act />
        </>
      ) : null}
      {on('4a3') ? (
        <>
          <Strip y={205} s={q1} size={62} bg={C.lime} lines={[['يوم 27... نفس الدقيقة!']]} />
          <Big y={1080} s={q1 + 0.04} size={136}>
            قسطين <span style={{color: C.redBright}}>وراتب واحد!</span>
          </Big>
          <Act />
        </>
      ) : null}
    </BaseDark>
  );
};

// ── ٢. ختم «حكاية بيت» — مطابق تماماً لهوية الحلقة الأولى ───────────────────
export const Sting = () => {
  const t = useT();
  return (
    <BaseDark>
      <MediaShot file="r_kafd.jpg" isVideo={false} z0={1.1} z1={1.22} dur={2.0} dim={0.52} />
      <Dim o={0.56} />
      <div style={{position: 'absolute', left: 540 - 560, top: 900 - 560, opacity: lerp(t, 0.08, 0.45, 0, 1), rotate: `${t * 22}deg`}}>
        <Rosette r={560} n={16} c="#cfe8c455" turn={t} />
      </div>
      <div
        style={{
          position: 'absolute',
          left: 540,
          top: 900,
          transform: `translate(-50%,-50%) rotate(-3deg) scale(${lerp(t, 0.1, 0.25, 2.7, 1, Easing.in(Easing.quad))})`,
          opacity: lerp(t, 0.1, 0.18, 0, 1),
          background: C.mintSoft,
          padding: '26px 74px 58px',
          border: `9px double ${C.emDark}`,
          outline: `16px solid ${C.mintSoft}`,
          boxShadow: `0 0 0 24px ${C.emDark}, 0 40px 90px #000c`,
          textAlign: 'center',
        }}
      >
        <div style={{fontFamily: 'Rakkas', fontSize: 230, lineHeight: 1.05, color: C.emDark, whiteSpace: 'nowrap', direction: 'rtl'}}>حكاية بيت</div>
      </div>
      <div
        style={{
          position: 'absolute',
          top: 1205,
          width: 1080,
          textAlign: 'center',
          direction: 'rtl',
          fontFamily: 'Alex',
          fontWeight: 800,
          fontSize: 54,
          color: '#fff',
          opacity: lerp(t, 0.55, 0.78, 0, 1),
          textShadow: '0 4px 16px #000',
        }}
      >
        الحلقة 4: أقساط أبو فهد
      </div>
    </BaseDark>
  );
};

// ── ٣. التحقيق: جدول الأقساط + أم فهد + فهد ──────────────────────────────────
export const Who = ({at}) => {
  const on = useIn('who');
  return (
    <BaseDark>
      <SceneCuts id="who" />
      {on('4b1') ? (
        <>
          <Strip y={210} s={at('فتح')} size={70} lines={[['فتح الجدول...']]} />
          <Tag text="قسط السيارة: 2,850 ر.س" sub="كل يوم 27 في الشهر" y={1210} s={at('السيارة')} c="#a81712" bg={C.redSoft} size={58} />
          <Act />
        </>
      ) : null}
      {on('4b2') ? (
        <>
          <Tag text="دفعة الإيجار: 3,500 ر.س" sub="صادفت نفس اليوم!" y={1210} s={at('الإيجار')} c="#a81712" bg={C.redSoft} size={58} />
          <Act />
        </>
      ) : null}
      {on('4b3') ? (
        <>
          <Tag text="رسوم الباص: 800 ر.س" sub="بعد يومين بس!" y={1210} s={at('رسوم')} c={C.emDark} bg={C.lime} size={58} />
          <Act />
        </>
      ) : null}
    </BaseDark>
  );
};

// ── ٤. حكمة الجدة (التوقيع الكوميدي الدافئ للعيلة) ───────────────────────────
export const Twist = ({at}) => (
  <BaseDark>
    <SceneCuts id="twist" />
    <Big y={975} s={at('القسط')} size={88}>
      القسط ما فاجأك...
    </Big>
    <Strip y={1135} s={at('نسيت')} size={76} bg={C.lime} lines={[['إنت اللي نسيت موعده!']]} />
    <Act />
  </BaseDark>
);

// ── ٥. موشن جرافيكس حصري بهوية زاد: سراب الراتب vs الحجز الفعلي ──────────────
export const More = ({at}) => {
  const t = useT();
  const sDrop = at('لين');
  const sHit = at('وطاح');
  const sTight = at('وضاق');
  const p1 = lerp(t, sDrop, sDrop + 0.55, 0, 1, Easing.out(Easing.cubic));
  const p2 = lerp(t, sHit, sHit + 0.65, 0, 1, Easing.out(Easing.cubic));
  const shown = Math.round(18000 - 3500 * p1 - 3650 * p2);
  const pctLeft = Math.max(40, (shown / 18000) * 100);
  const pctLock = 100 - pctLeft;

  return (
    <BaseDark>
      <EmeraldBg>
        <div style={{position: 'absolute', left: 540 - 540, top: 380 - 540, opacity: 0.28, rotate: `${t * 7}deg`}}>
          <Rosette r={540} n={12} c="#7ae3b644" turn={t * 0.4} />
        </div>
        <Dust seed={14} color={p2 > 0.2 ? '#ff9d96' : C.lime} />
        <div style={{position: 'absolute', top: 220, left: 86, right: 86, direction: 'rtl', textAlign: 'center', fontFamily: 'Alex'}}>
          <div style={{fontSize: 42, fontWeight: 700, color: C.mintSoft, marginBottom: 10}}>
            {t < sDrop ? 'الرصيد اللي يشوفه في البنك' : 'الصافي الحقيقي بعد الأقساط'}
          </div>
          <div
            dir="ltr"
            style={{
              fontSize: 168,
              fontWeight: 900,
              lineHeight: 1.04,
              color: t < sHit ? C.lime : C.cream,
              textShadow: '0 12px 32px #000a',
            }}
          >
            {shown.toLocaleString('en')}
          </div>
          <div style={{fontSize: 52, fontWeight: 700, color: '#fff', marginTop: 4}}>ريال سعودي</div>

          {/* شريط انكماش الراتب الحي */}
          <div
            style={{
              marginTop: 52,
              width: '100%',
              height: 54,
              borderRadius: 999,
              background: '#ffffff1c',
              border: `3px solid ${C.mintSoft}`,
              overflow: 'hidden',
              display: 'flex',
              boxShadow: '0 20px 48px #0008',
            }}
          >
            <div style={{width: `${pctLock}%`, background: 'linear-gradient(90deg,#ff5c52,#c9241f)'}} />
            <div style={{width: `${pctLeft}%`, background: 'linear-gradient(90deg,#7ae3b6,#12633f)'}} />
          </div>

          <div style={{marginTop: 50, display: 'flex', flexDirection: 'column', gap: 22, alignItems: 'center'}}>
            {t >= sDrop ? (
              <div
                style={{
                  width: 820,
                  padding: '20px 36px',
                  borderRadius: 24,
                  background: C.redSoft,
                  border: `4px solid ${C.red}`,
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                  opacity: p1,
                  transform: `translateY(${(1 - p1) * 38}px)`,
                }}
              >
                <span style={{fontSize: 42, fontWeight: 900, color: '#7a120e', whiteSpace: 'nowrap'}}>دفعة الإيجار</span>
                <span style={{fontSize: 44, fontWeight: 900, color: C.red, whiteSpace: 'nowrap'}}>
                  <bdi dir="ltr">−3,500</bdi> ر.س
                </span>
              </div>
            ) : null}
            {t >= sHit ? (
              <div
                style={{
                  width: 820,
                  padding: '20px 36px',
                  borderRadius: 24,
                  background: C.redSoft,
                  border: `4px solid ${C.red}`,
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                  opacity: p2,
                  transform: `translateY(${(1 - p2) * 38}px)`,
                }}
              >
                <span style={{fontSize: 40, fontWeight: 900, color: '#7a120e', whiteSpace: 'nowrap'}}>قسط السيارة والباص</span>
                <span style={{fontSize: 44, fontWeight: 900, color: C.red, whiteSpace: 'nowrap'}}>
                  <bdi dir="ltr">−3,650</bdi> ر.س
                </span>
              </div>
            ) : null}
          </div>
        </div>
        {t >= sTight ? <Stamp text="ضاق الشهر قبل لا يبدأ!" y={1225} s={sTight} size={64} rot={-3} /> : null}
      </EmeraldBg>
    </BaseDark>
  );
};

// ── ٦. الإحصائية الموثّقة: البنك المركزي السعودي (ساما 2025) ─────────────────
export const Waste = ({at}) => {
  const t = useT();
  const sNum = at('أربعمية');
  const sRule = at('والنظام');
  const num = Math.round(lerp(t, sNum, sNum + 1.25, 120, 476, Easing.out(Easing.cubic)));
  const gaugeP = lerp(t, sRule, sRule + 1.1, 0, 33.3, Easing.out(Easing.cubic));
  const circ = 2 * Math.PI * 190;

  return (
    <BaseDark>
      {t < sRule ? (
        <>
          <MediaShot file="r_fahdrd.jpg" isVideo={false} z0={1.06} z1={1.22} dur={5} dim={0.45} />
          <Dim o={0.52} />
          <Dust seed={21} color={C.lime} />
          <Strip y={230} s={at('القروض')} size={58} bg={C.mintSoft} lines={[['القروض الاستهلاكية'], ['في المملكة']]} />
          <Big y={460} s={sNum} size={280} color={C.lime}>
            {num}
          </Big>
          <Big y={790} s={at('مليار')} size={104} color="#fff">
            مليار ريال!
          </Big>
          <Src>المصدر: البنك المركزي السعودي (ساما)، 2025</Src>
        </>
      ) : (
        <EmeraldBg>
          <Dust seed={22} color={C.mint} />
          <div style={{position: 'absolute', top: 280, left: 0, width: 1080, display: 'grid', placeItems: 'center'}}>
            <svg width="460" height="460" viewBox="0 0 460 460">
              <circle cx="230" cy="230" r="190" fill="none" stroke="#ffffff22" strokeWidth="32" />
              <circle
                cx="230"
                cy="230"
                r="190"
                fill="none"
                stroke={C.lime}
                strokeWidth="32"
                strokeLinecap="round"
                strokeDasharray={circ}
                strokeDashoffset={circ * (1 - gaugeP / 100)}
                transform="rotate(-90 230 230)"
                style={{filter: 'drop-shadow(0 0 22px #dbe78b99)'}}
              />
            </svg>
            <div style={{position: 'absolute', textAlign: 'center', fontFamily: 'Alex', direction: 'ltr'}}>
              <div style={{fontSize: 94, fontWeight: 900, color: C.lime}}>{gaugeP.toFixed(1)}%</div>
              <div style={{fontSize: 40, fontWeight: 800, color: '#fff'}}>ثلث الراتب</div>
            </div>
          </div>
          <Tag text="الحد النظامي للأقساط الشهرية" y={950} s={sRule + 0.15} size={48} />
          <Big y={1085} s={at('قبل')} size={70} color="#fff">
            قبل لا تصرف ريال واحد!
          </Big>
          <Src>المصدر: مبادئ التمويل المسؤول — ساما</Src>
        </EmeraldBg>
      )}
    </BaseDark>
  );
};

// ── ٧. دخول زادو ─────────────────────────────────────────────────────────────
export const Reveal = ({at}) => {
  const z = at('زادو');
  return (
    <BaseDark>
      <SceneCuts id="reveal" />
      <Flash s={z} d={0.28} />
      <Big y={210} s={z + 0.05} size={235} color={C.lime}>
        زادو!
      </Big>
    </BaseDark>
  );
};

// ── ٨. عرض شاشات تطبيق زاد الحقيقية داخل موبايل 3D ببرواز أخضر/ذهبي ─────────
const PW = 636;
const PK = PW / 1080;
const PH = 2400 * PK;

const Phone3D = ({img, img2, x2 = 99, s = 0, ry = [-14, 8], rx = 5, k = [0.86, 1.04], fy = [-50, 30], a = 0, b = 3, children, top = 250}) => {
  const t = useT();
  const p = lerp(t, s, s + 0.65, 0, 1, Easing.out(Easing.cubic));
  const q = lerp(t, a, b, 0, 1, Easing.bezier(0.45, 0, 0.2, 1));
  const z = k[0] + (k[1] - k[0]) * q;
  const Y = fy[0] + (fy[1] - fy[0]) * q;
  const rotY = ry[0] + (ry[1] - ry[0]) * lerp(t, s, s + 8, 0, 1, Easing.out(Easing.quad));
  return (
    <AbsoluteFill style={{perspective: 2200}}>
      <div
        style={{
          position: 'absolute',
          left: 540 - PW / 2,
          top: top + (1 - p) * 460,
          width: PW,
          height: PH,
          opacity: p,
          transformStyle: 'preserve-3d',
          transform: `translateY(${Y}px) scale(${z}) rotateY(${rotY}deg) rotateX(${rx}deg)`,
        }}
      >
        <div
          style={{
            position: 'absolute',
            inset: -15,
            borderRadius: 84,
            background: 'linear-gradient(125deg,#dbe78b,#1b6b49 35%,#7ae3b6 60%,#0c3b2a)',
            boxShadow: '0 70px 140px #000d, 0 0 90px #7ae3b633',
          }}
        />
        <div style={{position: 'absolute', inset: -7, borderRadius: 77, background: '#071c15'}} />
        <div style={{position: 'absolute', inset: 0, borderRadius: 70, overflow: 'hidden'}}>
          <Img src={staticFile(`app/${img}.png`)} style={{width: PW, height: PH}} />
          {img2 ? (
            <Img
              src={staticFile(`app/${img2}.png`)}
              style={{position: 'absolute', left: 0, top: 0, width: PW, height: PH, opacity: lerp(t, x2, x2 + 0.35, 0, 1)}}
            />
          ) : null}
          {children}
        </div>
      </div>
    </AbsoluteFill>
  );
};

const Ring = ({box, s, out = 99, c = '#c94a38'}) => {
  const t = useT();
  if (t < s || t >= out) return null;
  const [a, b, d, e] = box.map((v) => v * PK);
  const p = lerp(t, s, s + 0.28, 0, 1, Easing.out(Easing.cubic));
  return (
    <div
      style={{
        position: 'absolute',
        left: a - 10,
        top: b - 8,
        width: d - a + 20,
        height: e - b + 16,
        borderRadius: 22,
        border: `5px solid ${c}`,
        opacity: p,
        transform: `scale(${1.26 - 0.26 * p})`,
        boxShadow: `0 0 0 6px ${c}33, 0 0 36px ${c}99`,
      }}
    />
  );
};

export const Features = ({at}) => {
  const t = useT();
  const sHold = at('وأول');
  const sNet = at('المتاح');
  const sRem = at('ويذكّرك');
  const cEnd = cutOf('features', '4h2')?.s ?? sRem + 0.6;

  return (
    <BaseDark>
      {t < cEnd ? (
        <EmeraldBg>
          <Dust seed={5} color={C.lime} />
          <Phone3D
            img="obl_list"
            img2="obl_budget"
            x2={sHold}
            s={0}
            top={260}
            a={sHold - 0.2}
            b={sHold + 0.8}
            k={[0.85, 1.04]}
            fy={[-60, 40]}
          >
            <Ring box={[44, 340, 1036, 540]} s={at('التزاماتك')} out={at('وكل')} c="#d98a1c" />
            <Ring box={[44, 675, 1036, 1290]} s={at('وكل')} out={sHold} c="#c94a38" />
            <Ring box={[44, 340, 1036, 825]} s={sHold + 0.25} out={sRem} c="#12633f" />
          </Phone3D>
          <AbsoluteFill style={{background: 'linear-gradient(#0000 62%,#071c15e8 72%,#071c15 78%)'}} />
          {t < sHold ? <Tag text="التزاماتك كلها بعدّاد أيامها" y={1225} s={at('مكان')} size={60} /> : null}
          {t >= sHold && t < sRem ? <Tag text="محجوز 7,150 · المتاح 10,850 ر.س" y={1225} s={sNet} bg={C.lime} c={C.ink} size={56} /> : null}
          {t >= sRem ? (
            <>
              <AbsoluteFill style={{background: '#071c1599', opacity: lerp(t, sRem, sRem + 0.25, 0, 1)}} />
              <Notif
                y={600}
                s={sRem + 0.05}
                tone="zad"
                icon={<Logo w={76} />}
                app="زاد · تذكير"
                title="التزامان بعد 3 أيام!"
                body="دفعة الإيجار وقسط السيارة (6,350 ر.س) محجوزان جاهزان."
              />
            </>
          ) : null}
          <Src>شاشة من التطبيق، والأرقام للتوضيح</Src>
        </EmeraldBg>
      ) : null}
      <SceneCuts id="features" />
      {t >= cEnd ? (
        <Strip y={220} s={cEnd} size={78} bg={C.lime} lines={[['يذكّرك قبل الموعد!']]} />
      ) : null}
    </BaseDark>
  );
};

// ── ٩. الجملة الفارقة (الرياض ليلاً) ─────────────────────────────────────────
export const Family = ({at}) => (
  <BaseDark>
    <SceneCuts id="family" />
    <Dim o={0.34} />
    <Big y={930} s={at('ما')} size={84}>
      الراتب ما يضيع في آخر الشهر
    </Big>
    <Strip y={1100} s={at('تحجز')} size={76} bg={C.lime} lines={[['يضيع لما ما تحجز من أوله']]} />
    <Src>برج المملكة، الرياض · تصوير حقيقي</Src>
  </BaseDark>
);

// ── ١٠. الحل والختام — مطابق تماماً لهوية وروزة وسلوجن الحلقة الأولى ────────
export const Cta = ({at}) => {
  const t = useT();
  const endCut = cutOf('cta', '4j2')?.s ?? at('زاد');
  const z = at('زاد');
  const h = at('حمّله');
  const q = at('أي');
  return (
    <AbsoluteFill style={{background: C.em}}>
      <SceneCuts id="cta" />
      {t < endCut ? (
        <>
          <Tag text="عرف الصافي من أول يوم" y={1225} s={at('الصافي')} size={66} />
          <Act />
        </>
      ) : (
        <>
          <div style={{position: 'absolute', left: 540 - 520, top: 330 - 520, rotate: `${t * 10}deg`}}>
            <Rosette r={520} n={14} c="#dbe78b38" turn={t * 0.5} />
          </div>
          <div
            style={{
              position: 'absolute',
              left: 540,
              top: 270,
              transform: `translate(-50%,-50%) scale(${pop(t, endCut)})`,
              display: 'flex',
              alignItems: 'center',
              gap: 22,
              direction: 'rtl',
            }}
          >
            <div style={{width: 210, height: 210, borderRadius: 54, background: C.cream, display: 'grid', placeItems: 'center', boxShadow: '0 22px 54px #0007'}}>
              <Logo w={182} />
            </div>
            <div style={txt(230, 900, C.cream)}>زاد</div>
          </div>
          {t < h ? (
            <div style={{position: 'absolute', top: 452, width: 1080, opacity: lerp(t, z + 0.25, z + 0.6, 0, 1), ...txt(64, 700, C.lime)}}>
              تدبير ذكي لبيت هادئ
            </div>
          ) : null}
          {t >= h && t < q ? <Strip y={465} s={h} size={78} lines={[['حمّله من Google Play']]} /> : null}
          {t >= q ? (
            <Strip
              y={430}
              s={q}
              size={72}
              bg={C.cream}
              lines={[
                ['أي قسط يطير ', {t: 'راتبك؟', c: C.red}],
                ['اكتبوها في التعليقات'],
              ]}
            />
          ) : null}
        </>
      )}
    </AbsoluteFill>
  );
};

// ── ١١. السلوجن الثابت + خيوط البيت الرقمي + تشويقة الحلقة ٥ (السلفة المنسية) ─
export const Outro = ({at}) => {
  const t = useT();
  const nextCut = cutOf('outro', '4k2')?.s ?? at('والحلقة');
  return (
    <BaseDark>
      <SceneCuts id="outro" />
      {t < nextCut ? (
        <>
          <HouseThreads s={0.1} />
          <Big s={at('بيت')} y={270} size={156}>
            بيت واحد
          </Big>
          <Strip y={480} s={at('على')} size={88} bg={C.lime} lines={[['على نفس الصفحة']]} />
          <Act />
        </>
      ) : (
        <>
          <Strip y={185} s={at('والحلقة')} size={80} bg={C.lime} lines={[['الحلقة الجاية']]} />
          {t < at('ومحد') ? (
            <Tag text="سلفة من ست شهور..." y={1225} s={at('سلفة')} size={68} />
          ) : (
            <Stamp text="مين عليه لمين؟" y={1225} s={at('ومحد')} size={86} rot={-5} />
          )}
          <Act />
        </>
      )}
    </BaseDark>
  );
};
