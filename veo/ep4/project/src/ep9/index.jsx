import {registerRoot} from 'remotion';
import * as N from './film';
import VO from './vo.json';
import {makeEpisode} from '../series';

registerRoot(makeEpisode({
  id: 'ep9',
  VO,
  tail: {hook: 0.35, who: 0.5, twist: 0.7, waste: 0.6, reveal: 0.6, features: 0.5, cta: 0.8, outro: 0.8},
  SCENES: {hook: N.Hook, who: N.Who, twist: N.Twist, waste: N.Waste, reveal: N.Reveal, features: N.Features, cta: N.Cta, outro: N.Outro},
  SFX: [
    ['boom', 'hook', 0, 0, 0.8],
    ['stamp', 'hook', 'تسع', 0, 0.9],
    ['pop', 'who', 0, 0, 0.5],
    ['pop', 'who', 'يطلّع', 0, 0.5],
    ['stamp', 'who', 'تذكّره', 0, 0.9],
    ['pop', 'twist', 'قولي', 0, 0.5],
    ['shutter', 'twist', 'قالت', 0, 0.5],
    ['stamp', 'twist', 'هذي', 0, 0.9],
    ['pop', 'waste', 'الغسيل', 0, 0.5],
    ['pop', 'waste', 'والحليب', 0, 0.5],
    ['pop', 'waste', 'وشنطة', 0, 0.5],
    ['stamp', 'waste', 'راس', 0, 0.85],
    ['shutter', 'waste', 'والجدة', 0, 0.5],
    ['stamp', 'waste', 'ما', 0, 0.9],
    ['switch', 'reveal', 0, 0, 0.7],
    ['logo', 'reveal', 'زادو', 0, 0.9],
    ['pop', 'features', 'تكتبون', 0, 0.5],
    ['chime', 'features', 'على', 0, 0.55],
    ['chime', 'cta', 0, 0, 0.7],
    ['boom', 'outro', 'سيارة', 0, 0.6],
    ['stamp', 'outro', 'نص', 0, 0.85],
  ],
}));
