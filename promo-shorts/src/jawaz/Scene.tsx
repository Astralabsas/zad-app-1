// «الجواز»: المجلس بالليل. البيانات في story.ts والمحرك في ../sa/engine.
import React from 'react';
import type {Cue} from '../3d/Soundtrack';
import {FPS, makeScene, type Shot} from '../sa/engine';
import {FAMILY_CAST} from '../sa/family';
import {beads, passport} from '../sa/handheld';
import {JawazCard} from './Cards';
import {JawazFront, NightMajlis} from './Sets';
import {line, LINES, SECONDS, story} from './story';

const cues: Cue[] = [
  ...LINES.map((l): Cue => [`voice/sa/jawaz/${l.id}.mp3`, l.start, 1]),
  ['audio/rustle.mp3', line('j02').start - 0.1, 0.8],
  ['audio/signature.mp3', line('j05').start - 0.3, 0.6],
  ['audio/tap.mp3', line('j07').start - 0.1, 0.9],
  ['audio/signature.mp3', line('j11').end + 0.2, 0.7],
];

export const JawazScene = makeScene({
  story,
  cast: FAMILY_CAST,
  holds: {
    passport: {pose: 'palm', draw: (g, fo, frame) => passport(g, fo.handR, false, frame)},
    passportFlip: {pose: 'palm', draw: (g, fo, frame) => passport(g, fo.handR, Math.floor(frame / 18) % 2 === 0, frame)},
    beads: {pose: 'palm', draw: (g, fo, frame) => beads(g, fo.handR, frame)},
  },
  Set: () => <NightMajlis />,
  Front: JawazFront,
  tint: () => 'rgba(30,45,110,0.10)',
  light: () => ({hemi: ['#ffe6bf', '#5a3f38', 1.15], dir: ['#ffd29a', 1.7]}),
  Card: JawazCard,
  wordsTop: (_: Shot) => 230,
  cues,
  lastLine: 'j11',
  vignette: 0.48,
});
export {FPS, SECONDS};
