// كلام الهوك وتوقيت كل كلمة (ثواني). نفس الحركة للنسختين، الكلام بس بيتغيّر.
import raw from './hook.lines.json';
import voiceData from './voice.hook.json';

export type Dialect = 'eg' | 'sa';
export type Who = 'dad' | 'zado' | 'sara' | 'kid' | 'lulu' | 'teta';
export type Line = {id: string; who: Who; start: number; end: number; words: string[]; hot: number};
export type Row = {id: string; who: string; start: number; end: number; text: string; hot: number};
/** بيتملي من scripts/voices.py: فتحة البُق لكل 1/60 ثانية من الصوت الحقيقي */
export type Voice = Partial<Record<Dialect, Record<string, number[]>>>;

export const toLines = (rows: Row[]): Line[] => rows.map((r) => ({id: r.id, who: r.who as Who, start: r.start, end: r.end, words: r.text.split(' '), hot: r.hot}));

/** فتحة البُق: من الصوت لو موجود، وإلا بتوقيت تقريبي */
export const mouthOf = (lines: Line[], voice: Record<string, number[]> | undefined, who: Who, t: number) => {
  for (const l of lines) {
    if (l.who !== who || t < l.start) continue;
    const envelope = voice?.[l.id];
    if (envelope) {
      const i = Math.floor((t - l.start) * 60);
      if (i < envelope.length) return envelope[i];
    } else if (t < l.end - 0.12) {
      return 0.15 + Math.abs(Math.sin(t * 19)) * 0.75;
    }
  }
  return 0;
};

export const VOICE = voiceData as Voice;
export const LINES: Record<Dialect, Line[]> = {eg: toLines(raw.eg), sa: toLines(raw.sa)};

export const CARD = {
  eg: {title: 'من اللي في مخزنك', body: 'بيض + طماطم = شكشوكة'},
  sa: {title: 'من الموجود في مخزونك', body: 'بيض + طماطم = شكشوكة'},
};

export const HOOK_FPS = 60;
export const HOOK_FRAMES = 5 * HOOK_FPS;

export const talk = (dialect: Dialect, who: Who, t: number) => mouthOf(LINES[dialect], VOICE[dialect], who, t);
