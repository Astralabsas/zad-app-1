// «أكلتي يا جدة؟»: التوقيت واللقطات. الرسم في Scene.tsx.
import rows from './lines.json';
import voiceData from './voice.json';
import {buildStory, type Act, type React_, type Shot} from '../sa/engine';

const ACT: Act = {
  g01: ['unbothered', 'palm'],
  g02: ['delighted', 'up'],
  g03: ['pout', 'palm', {lulu: 'puzzled'}],
  g04: ['smile', 'rest', {teta: 'puzzled'}],
  g05: ['sheepish', 'palm'],
  g06: ['shock', 'point', {teta: 'cringe'}],
  g07: ['smile', 'rest', {teta: 'unamused'}],
  g08: ['puzzled', 'ear'],
  g09: ['determined', 'ear'],
  g10: ['content', 'palm'],
  g11: ['smile', 'rest', {teta: 'content'}],
  g12: ['delighted', 'palm'],
  g13: ['shock', 'up', {teta: 'smug'}],
  g14: ['grin', 'rest', {teta: 'delighted', lulu: 'delighted', dad: 'grin'}],
};

const END = () => ({teta: [-0.42, -0.75, 1], lulu: [0.06, -1.1, 0], dad: [0.5, -0.75, -1]}) as Shot['cast'];

export const story = buildStory({
  rows,
  voice: voiceData as Record<string, number[]>,
  pause: {g01: 1.4, g03: 0.5, g05: 0.3, g06: 0.4, g07: 2.4, g09: 0.5, g10: 1.2, g12: 0.4, g13: 1.4},
  tail: 3.0,
  act: ACT,
  shots: ({line, cut}): Shot[] => {
    const eat = (line('g10').start + line('g10').end) / 2;
    const flat = cut('g07', true);
    return [
      {from: 0, set: 'room', cast: {teta: [0, -0.75, 0]}, cam: [0, -0.7, 4.8, 1.1], hold: {teta: 'pen'}, flags: {food: 'full'}},
      {from: cut('g01', true), set: 'room', cast: {teta: [0.28, -0.75, -1]}, cam: [0, -0.8, 6.3, 1.1], hold: {teta: 'beads'}, flags: {food: 'full'}},
      {from: cut('g02'), set: 'room', cast: {lulu: [0, -0.6, 0]}, cam: [0, -0.6, 4.4, 0.98], enter: 'lulu'},
      {from: cut('g03'), set: 'room', cast: {teta: [0.28, -0.75, -1]}, cam: [0, -0.8, 6.0, 1.1], hold: {teta: 'beads'}, flags: {food: 'full'}},
      {from: cut('g04'), set: 'room', cast: {teta: [-0.34, -0.8, 1]}, zado: [0.36, -0.3, 0.55, 0.64], cam: [0, -0.6, 5.6, 1.08], flags: {food: 'full'}},
      {from: cut('g05'), set: 'room', cast: {teta: [0, -0.75, 0]}, cam: [0, -0.75, 4.0, 1.2], flags: {food: 'full'}},
      {from: cut('g06'), set: 'room', cast: {teta: [-0.42, -0.85, 1], lulu: [0.46, -0.65, -1]}, cam: [0, -0.7, 5.8, 1.0], flags: {food: 'full'}},
      {from: cut('g07'), set: 'room', cast: {teta: [-0.34, -0.8, 1]}, zado: [0.36, -0.3, 0.55, 0.64], cam: [0, -0.6, 5.6, 1.08], flags: {food: 'full'}},
      {from: flat, set: 'flat', cast: {fahd: [0, -0.75, 0]}, cam: [0, -0.7, 5.6, 1.15], card: 'alert', flags: {ring: true}},
      {from: cut('g08'), set: 'flat', cast: {fahd: [0, -0.75, 0]}, cam: [0, -0.7, 4.9, 1.2], hold: {fahd: 'phone'}, card: undefined},
      {from: cut('g09'), set: 'flat', cast: {fahd: [0, -0.75, 0]}, cam: [0, -0.75, 4.0, 1.3], hold: {fahd: 'phone'}},
      {from: cut('g10'), set: 'room', cast: {teta: [0, -0.75, 0]}, cam: [0, -0.7, 4.6, 1.15], hold: {teta: 'phone'}, flags: {food: 'full'}},
      {from: eat, set: 'room', cast: {teta: [0, -0.75, 0]}, cam: [0, -0.7, 4.6, 1.1], hold: {teta: 'spoon'}, flags: {food: 'half'}},
      {from: cut('g11'), set: 'room', cast: {teta: [-0.5, -0.75, 1]}, zado: [0.2, 0.55, 0.6], cam: [0, -0.4, 6.9, 0.72], card: 'sugar', flags: {food: 'half'}},
      {from: cut('g12'), set: 'room', cast: {teta: [-0.34, -0.8, 1]}, zado: [0.36, -0.3, 0.55, 0.64], cam: [0, -0.6, 5.3, 1.1], flags: {food: 'half'}},
      {from: cut('g13'), set: 'door', cast: {dad: [0, -0.8, 0]}, cam: [0, -0.8, 4.8, 1.3], enter: 'dad'},
      {from: cut('g13', true), set: 'door', cast: END(), cam: [0, -0.8, 7.8, 1.1], flags: {food: 'half'}},
      {from: cut('g14'), set: 'door', cast: END(), zado: [0, 0.5, 0.6], cam: [0, -0.4, 8, 0.95], flags: {food: 'half'}},
      {from: cut('g14', true), set: 'door', cast: END(), zado: [0, 0.5, 0.6], cam: [0, -0.4, 8.4, 0.78], card: 'end', flags: {food: 'half'}},
    ];
  },
  react: ({line, cut}): React_[] => [
    [0.1, 'teta', 'content', 0],
    [line('g01').end + 0.15, 'teta', 'content', -0.9],
    [cut('g07', true), 'fahd', 'thinking', 0],
    [(line('g10').start + line('g10').end) / 2, 'teta', 'relief', 0],
    [cut('g13', true), 'teta', 'laugh', 0.4],
    [cut('g13', true), 'lulu', 'laugh', 0],
    [cut('g13', true), 'dad', 'sheepish', -0.5],
  ],
});
export const {LINES, SECONDS, line} = story;
