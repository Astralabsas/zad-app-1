import {registerRoot} from 'remotion';
import * as N from './film';
import VO from './vo.json';
import {makeEpisode} from '../series';

registerRoot(makeEpisode({
  id: 'ep7',
  VO,
  tail: {hook: 0.35, twist: 0.8, waste: 0.6, reveal: 0.6, features: 0.5, cta: 0.6, outro: 0.8},
  SCENES: {hook: N.Hook, who: N.Who, twist: N.Twist, waste: N.Waste, reveal: N.Reveal, features: N.Features, cta: N.Cta, outro: N.Outro},
  SFX: [
    ['boom', 'hook', 0, 0, 0.8],
    ['pop', 'hook', 'حبتين', 0, 0.5],
    ['stamp', 'hook', 'بثمانية', 0, 0.9],
    ['boom', 'who', 'عرض', 0, 0.6],
    ['pop', 'who', 'ست', 0, 0.5],
    ['pop', 'twist', 'وحسبها', 0, 0.5],
    ['coin', 'twist', 'بثمانية', 0, 0.7],
    ['stamp', 'twist', 'بأربعة', 0, 0.9],
    ['pop', 'waste', 'ستة', 0, 0.5],
    ['stamp', 'waste', 'كلمة', 0, 0.85],
    ['shutter', 'waste', 'والجدة', 0, 0.5],
    ['stamp', 'waste', 'يحسبك', 0, 0.9],
    ['switch', 'reveal', 0, 0, 0.7],
    ['logo', 'reveal', 'زادو', 0, 0.9],
    ['pop', 'features', 'أسعار', 0, 0.5],
    ['chime', 'features', 'فتعرف', 0, 0.55],
    ['chime', 'cta', 0, 0, 0.7],
    ['pop', 'cta', 'أغرب', 0, 0.5],
    ['boom', 'outro', 'كل', 0, 0.6],
    ['stamp', 'outro', 'راس', 0, 0.85],
  ],
}));
