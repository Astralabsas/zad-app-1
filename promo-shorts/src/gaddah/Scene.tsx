// «أكلتي يا جدة؟»: البيانات في story.ts والمحرك في ../sa/engine.
import type {Cue} from '../3d/Soundtrack';
import {FPS, makeScene} from '../sa/engine';
import {FAMILY_CAST} from '../sa/family';
import {beads, insulinPen} from '../sa/handheld';
import {GaddahCard} from './Cards';
import {Front, SetView} from './Sets';
import {line, LINES, SECONDS, story} from './story';

const RING = line('g07').end + 0.2;

const cues: Cue[] = [
  ...LINES.map((l): Cue => [`voice/sa/gaddah/${l.id}.mp3`, l.start, 1]),
  ['audio/clink.mp3', line('g01').end + 0.05, 0.6],
  ['audio/signature.mp3', line('g04').start - 0.35, 0.6],
  ['audio/buzz.mp3', RING, 0.9],
  ['audio/buzz.mp3', RING + 1.0, 0.9],
  ['audio/clink.mp3', (line('g10').start + line('g10').end) / 2, 0.7],
  ['audio/clink.mp3', line('g10').end + 0.5, 0.7],
  ['audio/tap.mp3', line('g11').start - 0.1, 0.9],
  ['audio/signature.mp3', line('g14').end + 0.2, 0.7],
];

export const GaddahScene = makeScene({
  story,
  cast: FAMILY_CAST,
  holds: {
    pen: {pose: 'palm', draw: (g, fo) => insulinPen(g, fo.handR)},
    beads: {pose: 'palm', draw: (g, fo, frame) => beads(g, fo.handR, frame)},
    phone: {pose: 'ear', prop: 'phone'},
    spoon: {pose: 'palm', prop: 'spoon'},
  },
  Set: SetView,
  Front,
  tint: (shot) => (shot.set === 'flat' ? 'rgba(60,90,170,0.14)' : 'rgba(255,200,90,0.05)'),
  light: (shot) => (shot.set === 'flat' ? {hemi: ['#cdd9ff', '#4a3a40', 1.15], dir: ['#ffd9a8', 1.4]} : {hemi: ['#fffaf0', '#8a6a50', 1.4], dir: ['#fff0d0', 2.0]}),
  Card: GaddahCard,
  wordsTop: () => 230,
  cues,
  lastLine: 'g14',
});
export {FPS, SECONDS};
