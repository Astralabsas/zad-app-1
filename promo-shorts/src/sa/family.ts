// نفس لبس العيلة في «المكيّف» عشان يبانوا هما هما في كل الحلقات؛ فهد جديد.
import type {Outfit} from '../diorama/toon';
import {SKIN} from './engine';

type Actor = {o: Outfit; scale: number; seed: number};
const THOBE = {boots: '#7a5233', belt: null, jarikPlain: true, skin: SKIN};

export const FAMILY_CAST: Record<'dad' | 'mom' | 'teta' | 'lulu' | 'fahd', Actor> = {
  dad: {o: {...THOBE, jacket: '#f3efe6', pants: '#d9d3c6', jarik: '#f3efe6', hat: 'shemagh', cap: '#f3efe6', moustache: '#2b1d16', build: 'stout'}, scale: 1, seed: 2},
  mom: {o: {jacket: '#8a3d5c', pants: '#3a2430', boots: '#3a2430', dress: '#8a3d5c', hat: 'hijab', cap: '#5b2742', skin: SKIN}, scale: 0.96, seed: 6},
  teta: {o: {jacket: '#3f6b57', pants: '#2f3a34', boots: '#3a2a20', dress: '#3f6b57', hat: 'hijab', cap: '#e8e0d0', glasses: true, skin: SKIN, build: 'stout'}, scale: 0.92, seed: 4},
  lulu: {o: {jacket: '#f0b429', pants: '#8a5a1e', boots: '#c0453a', dress: '#f0b429', hat: 'hair', hair: '#2b1d16', hairdo: 'bun', skin: SKIN, build: 'kid'}, scale: 1.02, seed: 9},
  fahd: {o: {jacket: '#2f5f8a', pants: '#2f3a52', boots: '#3a2a20', hat: 'hair', hair: '#2b1d16', skin: SKIN}, scale: 0.98, seed: 7},
};
