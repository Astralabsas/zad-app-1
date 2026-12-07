// كلام الهوك وتوقيت كل كلمة (ثواني). نفس الحركة للنسختين، الكلام بس بيتغيّر.
import raw from './hook.lines.json';
import voiceData from './voice.json';

export type Dialect = 'eg' | 'sa';
export type Line = {id: string; who: 'dad' | 'zado'; start: number; end: number; words: string[]; hot: number};
/** بيتملي من scripts/voices_hook.py: فتحة البُق لكل فريم من الصوت الحقيقي */
export const VOICE = voiceData as Partial<Record<Dialect, Record<string, number[]>>>;

const toLines = (rows: typeof raw.eg): Line[] => rows.map((r) => ({id: r.id, who: r.who as Line['who'], start: r.start, end: r.end, words: r.text.split(' '), hot: r.hot}));

export const LINES: Record<Dialect, Line[]> = {eg: toLines(raw.eg), sa: toLines(raw.sa)};

export const CARD = {
  eg: {title: 'من اللي في مخزنك', body: 'بيض + طماطم = شكشوكة'},
  sa: {title: 'من الموجود في مخزونك', body: 'بيض + طماطم = شكشوكة'},
};

export const HOOK_FPS = 60;
export const HOOK_FRAMES = 5 * HOOK_FPS;

/** فتحة البُق: من الصوت لو موجود، وإلا بتوقيت تقريبي */
export const talk = (dialect: Dialect, who: Line['who'], t: number) => {
  for (const l of LINES[dialect]) {
    if (l.who !== who || t < l.start) continue;
    const envelope = VOICE[dialect]?.[l.id];
    if (envelope) {
      const i = Math.floor((t - l.start) * HOOK_FPS);
      if (i < envelope.length) return envelope[i];
    } else if (t < l.end - 0.12) {
      return 0.15 + Math.abs(Math.sin(t * 19)) * 0.75;
    }
  }
  return 0;
};
