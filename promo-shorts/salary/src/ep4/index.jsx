import React from 'react';
import {AbsoluteFill, registerRoot, Composition} from 'remotion';
import {episode} from '../episode';
import * as N from './film';
import {Frame3, Bug4, Sweep} from './kit4';
import VO from './vo.json';
import EDIT from './edit.json';

const SFX = [
  ['chime', 'hook', .25, 0, .35],
  ['pop', 'hook', 'ألفين', 0, .5],
  ['pop', 'hook', 'ألفين', 0, .5, .45],
  ['collision', 'hook', 'ضربة', 0, .85],
  ['collision', 'hook', 'قسطين', 0, .9, .38],
  ['deep', 'hook', 'وراتب', 0, .8],
  ['deep', 'sting', .08, 0, .9],
  ['logo', 'sting', .32, 0, .85],
  ['whoosh', 'who', 'قسط', 0, .35],
  ['stamp', 'who', 'ألف', 0, .55],
  ['whoosh', 'who', 'يوم', 0, .4],
  ['stamp', 'who', 'تسعمية', 0, .75],
  ['pop', 'twist', 'ما', 0, .45],
  ['pop', 'twist', 'يعني', 0, .4],
  ['deep', 'twist', 'المشكلة', 0, .65],
  ['chime', 'twist', 'حجزته', 0, .5],
  ['coin', 'more', 'عشرة', 0, .45],
  ['whoosh', 'more', 'اشترى', 0, .35],
  ...Array.from({length: 7}, (_, n) => ['calflip', 'more', 'لين', 0, .38, n * .16]),
  ['collision', 'more', 'وارتطم', 0, .95, .32],
  ['deep', 'father', 'ما', 0, .6],
  ['boom', 'father', 'محجوز', 0, .8],
  ['whoosh', 'waste', 'القروض', 0, .4],
  ['deep', 'waste', 'أربعمية', 0, .75],
  ['stamp', 'waste', 'وثلث', 0, .65],
  ['switch', 'reveal', .05, 0, .4],
  ['logo', 'reveal', 'زادو', 0, .95],
  ['whoosh', 'features', 0, 0, .35],
  ['pop', 'features', 'السيارة', 0, .5],
  ['pop', 'features', 'المكيف', 0, .5],
  ['chime', 'features', 'بموعده', 0, .65, .1],
  ['switch', 'features', 'وزاد', 0, .55],
  ['logo', 'features', 'المتاح', 0, .55],
  ['chime', 'family', 'البيت', 0, .5],
  ['chime', 'cta', 'مرتاح', 0, .55],
  ['logo', 'cta', 'زاد', 0, .65],
  ['pop', 'cta', 'حمّله', 0, .45],
  ['pop', 'cta', 'واكتب', 0, .5],
  ['logo', 'outro', 'بيت', 0, .8, -.08],
  ['whoosh', 'outro', 'والحلقة', 0, .35],
  ['stamp', 'outro', 'سلفة', 0, .65],
  ['deep', 'outro', 'ومين', 0, .8],
];

const E = episode({
  VO,
  EDIT,
  voice: 'v_ep4',
  Sting: N.Sting,
  sting: 2.4,
  SFX,
  turn: ['reveal', 'زادو'],
  music: ['m4_case', 'm4_warm', .2],
  Frame: Frame3,
  TopBug: Bug4,
  capOn: '#fff',
  capOff: '#f3dcae99',
  Trans: Sweep,
  scenes: {
    hook: N.Hook,
    who: N.Who,
    twist: N.Twist,
    more: N.More,
    waste: N.Waste,
    father: N.Father,
    reveal: N.Reveal,
    features: N.Features,
    family: N.Family,
    cta: N.Cta,
    outro: N.Outro,
  },
  TEARS: [['who'], ['more'], ['waste'], ['features'], ['cta'], ['outro']],
  noBug: (by) => [by.cta.from + EDIT.cuts.cta.find(x => x.id === '4j2').s, by.outro.from],
  capTop: () => false,
  capHide: (l, u) =>
    (l.id === 'hook' && u >= l.at('طيب') - .05) ||
    l.id === 'father' ||
    l.id === 'family',
  overlay: (
    <AbsoluteFill style={{background: 'linear-gradient(#0000 66%,#05091500 71%,#050915b0 78%,#050915cc 88%,#050915)'}} />
  ),
});

registerRoot(() => (
  <Composition id="ep4" component={E.Video} width={1080} height={1920} fps={30} durationInFrames={E.TOTAL} />
));
