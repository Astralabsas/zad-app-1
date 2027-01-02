import {registerRoot} from 'remotion';
import * as N from './film';
import VO from './vo.json';
import {makeEpisode} from '../series';

registerRoot(makeEpisode({
  id: 's5',
  VO,
  warm: ['zad', 0],
  tail: {hook: 0.3, who: 0.45, stat: 0.5, gran: 0.5, zad: 0.6, cta: 2},
  SCENES: {hook: N.Hook, who: N.Who, stat: N.Stat, gran: N.Gran, zad: N.Zad, cta: N.Cta},
  SFX: [
    ['boom', 'hook', 0, 0, 0.8],
    ['stamp', 'hook', 'بتسعة', 0, 0.9],
    ['pop', 'hook', 'وين', 0, 0.5],
    ['pop', 'who', 'جوال', 0, 0.5],
    ['pop', 'who', 'وسماعة', 0, 0.5],
    ['pop', 'who', 'وعطر', 0, 0.5],
    ['pop', 'who', 'وكرسي', 0, 0.5],
    ['coin', 'stat', 'ويطلعون', 0, 0.7],
    ['stamp', 'stat', 'ثلاثمية', 0, 0.9],
    ['pop', 'gran', 'القسط', 0, 0.5],
    ['stamp', 'gran', 'ما', 0, 0.9],
    ['pop', 'zad', 'تكتب', 0, 0.5],
    ['chime', 'zad', 'وتشوف', 0, 0.55],
    ['logo', 'cta', 0, 0, 0.8],
  ],
}));
