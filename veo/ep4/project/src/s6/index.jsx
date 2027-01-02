import {registerRoot} from 'remotion';
import * as N from './film';
import VO from './vo.json';
import {makeEpisode} from '../series';

registerRoot(makeEpisode({
  id: 's6',
  VO,
  warm: ['zad', 0],
  tail: {hook: 0.35, one: 0.5, two: 0.5, three: 0.6, zad: 0.6, cta: 2},
  SCENES: {hook: N.Hook, one: N.One, two: N.Two, three: N.Three, zad: N.Zad, cta: N.Cta},
  SFX: [
    ['boom', 'hook', 0, 0, 0.8],
    ['pop', 'one', 'بس', 0, 0.5],
    ['stamp', 'one', 'والحليب', 0, 0.9],
    ['pop', 'two', 'مرة', 0, 0.5],
    ['stamp', 'two', 'والبيض', 0, 0.9],
    ['pop', 'three', 'المرة', 0, 0.5],
    ['stamp', 'three', 'فتح', 0, 0.9],
    ['pop', 'zad', 'قائمة', 0, 0.5],
    ['chime', 'zad', 'والكل', 0, 0.55],
    ['logo', 'cta', 0, 0, 0.8],
  ],
}));
