import React from 'react';
import {ThreeCanvas} from '@remotion/three';
import {AbsoluteFill, Audio, Sequence, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {Camera} from './Camera';
import {Captions} from './Captions';
import {Dad} from './Dad';
import {EndCard} from './EndCard';
import {Sparks} from './effects';
import {useCairo} from './HookScene';
import {LONG_LINES, LONG_VOICE, LONG_WARP, SCENES, type Actor, type Person, type Scene} from './long';
import {Ball} from './lowpoly';
import {blink, clamp, ease, pop, wobble} from './math';
import {PEOPLE, ZADOS} from './poselib';
import {Sara} from './Sara';
import {Screen, useScreens} from './Screen';
import {mouthOf, type Who} from './script';
import {Car, Evening, KidRoom, Living, Market} from './Sets';
import {Soundtrack, type Cue} from './Soundtrack';
import {poseAt} from './track';
import {useZadoSprites, Zado} from './Zado';

const END = 87.4;
const OFFSET: Record<Person, number> = {dad: 0.7, sara: 1.1, kid: 1.6, lulu: 0.2, teta: 1.9};

const CUES: Cue[] = [
  ...SCENES.slice(1).map((s): Cue => ['sfx/whoosh.wav', s.from - 0.15, 0.45]),
  ...SCENES.map((s): Cue => ['sfx/pop.wav', Math.max(s.zado.from, s.from + 0.1), 0.45]),
  ['audio/signature.mp3', 9, 0.55],
  ['audio/signature.mp3', END + 0.2, 0.7],
];

const Body = ({actor, scene, t}: {actor: Actor; scene: Scene; t: number}) => {
  const pose = poseAt(actor.track, PEOPLE, t);
  const talking = mouthOf(LONG_LINES, LONG_VOICE, actor.who as Who, t);
  const p = {...pose, mouthOpen: Math.max(pose.mouthOpen, talking), smile: talking > 0 ? 0 : pose.smile, headNod: pose.headNod + talking * 0.05, blink: pose.eyeWide > 0.5 ? 1 : blink(t, OFFSET[actor.who])};
  const out = !!scene.outdoor;
  switch (actor.who) {
    case 'dad':
      return <Dad pose={p} thobe ghutra={out} />;
    case 'kid':
      return <Dad pose={p} thobe hair="#241710" />;
    case 'sara':
      return out ? <Sara pose={p} hijab="#1d1b22" dress="#23212a" front="#4a3f55" /> : <Sara pose={p} />;
    case 'teta':
      return <Sara pose={p} hijab="#e9e4da" dress="#4f6b4a" glasses />;
    case 'lulu':
      return (
        <group>
          <Sara pose={p} hijab="#3a2318" dress="#e0a030" front="#fff3d6" />
          {[-0.62, 0.62].map((x) => <Ball key={x} r={0.3} color="#3a2318" position={[x, 3.2, -0.1]} />)}
        </group>
      );
  }
};

export const Long = () => {
  const frame = useCurrentFrame();
  const {fps, width, height} = useVideoConfig();
  const fontReady = useCairo();
  const zadoReady = useZadoSprites();
  const screens = useScreens(['11_money.png'], 'assets/app-sa', false);
  // t = زمن المشهد الأصلي، والفيديو نفسه أقصر منه
  const t = LONG_WARP.source(frame / fps);
  const scene = SCENES.find((s) => t < s.to) ?? SCENES[SCENES.length - 1];
  const {light, zado} = scene;
  const z = poseAt(zado.track, ZADOS, t);
  const zadoTalk = mouthOf(LONG_LINES, LONG_VOICE, 'zado', t);
  // المغرب: زادو قاعد معاهم من أول المشهد، وفي الباقي بينزل من فوق
  const landed = scene.set === 'evening';
  const fall = landed ? 1 : clamp((t - zado.from) / 0.5);
  const showing = scene.screen && t >= scene.screen.from && t < scene.screen.to ? scene.screen : undefined;
  const titleIn = ease(t, scene.from, scene.from + 0.3) * (1 - ease(t, scene.from + 2.2, scene.from + 2.6));

  return (
    <AbsoluteFill style={{background: light.background}}>
      {screens && zadoReady && (
        <ThreeCanvas width={width} height={height} shadows camera={{fov: 38, position: [0, 3, 8]}}>
          <color attach="background" args={[light.background]} />
          <Camera t={t} keys={scene.camera} />
          <hemisphereLight args={[light.sky, light.ground, light.fill]} />
          <directionalLight position={[2.5, 5, 4.5]} color={light.sun} intensity={light.sunPower} castShadow shadow-mapSize={[2048, 2048]} shadow-bias={-0.0004} shadow-camera-left={-4} shadow-camera-right={4} shadow-camera-top={5} shadow-camera-bottom={-2} />
          <directionalLight position={[-3.5, 3.5, -1.2]} color={light.rim} intensity={light.rimPower} />
          {scene.set === 'living' && <Living />}
          {scene.set === 'car' && <Car t={t} />}
          {scene.set === 'market' && <Market />}
          {scene.set === 'kid' && <KidRoom />}
          {scene.set === 'evening' && <Evening />}
          {scene.actors.map((a) => (
            <group key={a.who} position={a.position} rotation={[0, a.yaw ?? 0, 0]} scale={a.scale ?? 1}>
              <Body actor={a} scene={scene} t={t} />
            </group>
          ))}
          {t >= zado.from && (
            <group position={[zado.position[0], zado.position[1] + (1 - fall * fall) * 2.6, zado.position[2]]} rotation={[0, -0.3, 0]} scale={zado.scale ?? 0.6}>
              <Zado
                pose={{
                  ...z,
                  mouth: Math.max(zadoTalk, z.mouth * (zadoTalk ? 0 : 1)),
                  squash: z.squash + (landed ? 0 : wobble(t, zado.from + 0.5, 17, 6) * -0.3) + Math.sin(t * 4) * 0.012,
                  blink: blink(t),
                }}
              />
            </group>
          )}
          {!landed && <Sparks t={t} start={zado.from + 0.5} at={[zado.position[0], 1.25, 0.7]} />}
          {showing && <Screen texture={screens[showing.file]} position={[-0.15, 1.87, 1.25]} rotationY={0.1} scale={0.78 * pop(t, showing.from)} />}
        </ThreeCanvas>
      )}
      {fontReady && t < END && <Captions lines={LONG_LINES.map((l) => (LONG_VOICE[l.id] ? {...l, end: l.start + LONG_VOICE[l.id].length / 60} : l))} t={t} />}
      {fontReady && titleIn > 0 && (
        <div dir="rtl" style={{position: 'absolute', top: 100, left: 0, right: 0, display: 'flex', justifyContent: 'center', opacity: titleIn}}>
          <span style={{fontFamily: 'Cairo', fontWeight: 900, fontSize: 46, color: '#14573f', background: '#fdfaf3', borderRadius: 30, padding: '4px 38px'}}>{scene.title}</span>
        </div>
      )}
      {showing && (
        <div dir="rtl" style={{position: 'absolute', top: 150, right: 60, fontFamily: 'Cairo', fontWeight: 800, fontSize: 30, color: '#fff', background: '#0009', borderRadius: 20, padding: '2px 22px'}}>أرقام للتوضيح</div>
      )}
      {fontReady && <EndCard t={t} dialect="sa" at={END + 1.2} bottom={1330} visible={ease(t, END + 1, END + 1.3)} />}
      {LONG_LINES.filter((l) => LONG_VOICE[l.id]).map((l) => (
        <Sequence key={l.id} from={Math.round(LONG_WARP.output(l.start) * fps)}>
          <Audio src={staticFile(`voice/sa/long-3d/${l.id}.mp3`)} />
        </Sequence>
      ))}
      <Soundtrack cues={CUES.map(([f, at, v]): Cue => [f, LONG_WARP.output(at), v])} lines={LONG_LINES.map((l) => ({...l, start: LONG_WARP.output(l.start), end: LONG_WARP.output(l.end)}))} />
    </AbsoluteFill>
  );
};
