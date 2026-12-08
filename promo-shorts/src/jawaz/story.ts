// «الجواز»: التوقيت واللقطات. الرسم في Scene.tsx.
import rows from './lines.json';
import voiceData from './voice.json';
import {buildStory, type Act, type React_, type Shot} from '../sa/engine';

export const FAMILY = {teta: [-0.8, -0.65, 1], mom: [-0.3, -1.0, 1], dad: [0.32, -0.95, -1], lulu: [0.8, -0.55, -1]} as const;
const PARENTS = {mom: [-0.6, -0.75, 1], dad: [0.6, -0.7, -1]} as const;
const fam = () => ({...FAMILY}) as any;
const par = () => ({...PARENTS}) as any;

const ACT: Act = {
  j01: ['overwhelmed', 'up'],
  j02: ['nervous', 'palm'],
  j03: ['content', 'palm'],
  j04: ['deadpan', 'palm', {dad: 'sheepish'}],
  j05: ['grin', 'rest', {mom: 'awe', dad: 'shock', lulu: 'delighted'}],
  j06: ['sheepish', 'chin'],
  j07: ['grin', 'rest', {mom: 'content', dad: 'awe'}],
  j08: ['smile', 'rest', {mom: 'smile', dad: 'nervous'}],
  j09: ['smug', 'point', {dad: 'nervous'}],
  j10: ['smug', 'palm'],
  j11: ['grin', 'rest', {teta: 'delighted', mom: 'smile', dad: 'sheepish', lulu: 'delighted'}],
};

export const story = buildStory({
  rows,
  voice: voiceData as Record<string, number[]>,
  pause: {j03: 0.35, j06: 0.3, j10: 1.5, j11: 3.0},
  tail: 3.0,
  act: ACT,
  shots: ({cut}): Shot[] => [
    {from: 0, set: 'night', cast: {mom: [0, -0.8, 0]}, cam: [0, -0.8, 4.4, 1.3], hold: {mom: 'passport'}},
    {from: cut('j02'), set: 'night', cast: {dad: [0, -0.7, 0]}, cam: [0, -0.7, 4.3, 1.3], hold: {dad: 'passportFlip'}},
    {from: cut('j03'), set: 'night', cast: {teta: [0, -0.75, 0]}, cam: [0, -0.75, 4.4, 1.15], hold: {teta: 'beads'}},
    {from: cut('j04'), set: 'night', cast: {lulu: [0, -0.6, 0]}, cam: [0, -0.6, 4.4, 0.98], hold: {lulu: 'passport'}},
    {from: cut('j05'), set: 'night', cast: fam(), zado: [0, 0.5, 0.58, 0.2], cam: [0, -0.4, 7.4, 0.95], flags: {table: true}},
    {from: cut('j06'), set: 'night', cast: {dad: [0, -0.7, 0]}, cam: [0, -0.7, 4.2, 1.28]},
    {from: cut('j07'), set: 'night', cast: par(), zado: [0, 0.55, 0.58, 0.09], cam: [0, -0.4, 6.9, 0.72], card: 'docs'},
    {from: cut('j09'), set: 'night', cast: {mom: [-0.46, -0.8, 1], dad: [0.52, -0.8, -1]}, cam: [0, -0.8, 5.8, 1.2]},
    {from: cut('j10'), set: 'night', cast: {teta: [0, -0.75, 0]}, cam: [0, -0.75, 3.9, 1.24], hold: {teta: 'beads'}},
    {from: cut('j10', true), set: 'night', cast: fam(), cam: [0, -0.8, 8, 1.15], flags: {coffee: true}},
    {from: cut('j11'), set: 'night', cast: fam(), zado: [0, 0.6, 0.62], cam: [0, -0.4, 8, 0.95], flags: {coffee: true}},
    {from: cut('j11') + 3.2, set: 'night', cast: fam(), zado: [0, 0.6, 0.62], cam: [0, -0.4, 8.4, 0.78], card: 'end', flags: {coffee: true}},
  ],
  react: ({cut}): React_[] => [
    [0.1, 'dad', 'tired', 0],
    [0.1, 'mom', 'overwhelmed', 0],
    [cut('j10', true), 'teta', 'laugh', 0.4],
    [cut('j10', true), 'mom', 'laugh', 0.4],
    [cut('j10', true), 'dad', 'laugh', 0],
    [cut('j10', true), 'lulu', 'laugh', -0.4],
  ],
});
export const {LINES, SECONDS, line} = story;
