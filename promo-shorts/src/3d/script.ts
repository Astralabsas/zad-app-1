// كلام الهوك وتوقيت كل كلمة (ثواني). نفس الحركة للنسختين، الكلام بس بيتغيّر.
export type Dialect = 'eg' | 'sa';
export type Line = {who: 'dad' | 'zado'; start: number; end: number; words: string[]; hot: number};

const line = (who: Line['who'], start: number, end: number, text: string, hot: number): Line => ({who, start, end, words: text.split(' '), hot});

export const LINES: Record<Dialect, Line[]> = {
  eg: [
    line('dad', 0.1, 1.25, 'الفلوس راحت فين؟!', 0),
    line('dad', 1.35, 2.45, 'والتلاجة فاضية!', 1),
    line('zado', 3.05, 3.75, 'فاضية إيه؟!', 0),
    line('zado', 3.8, 4.95, 'عندك بيض وطماطم!', 3),
  ],
  sa: [
    line('dad', 0.1, 1.25, 'الفلوس فين راحت؟!', 0),
    line('dad', 1.35, 2.45, 'والتلاجة فاضية!', 1),
    line('zado', 3.05, 3.75, 'إيش فاضية؟!', 1),
    line('zado', 3.8, 4.95, 'عندك بيض وطماطم!', 3),
  ],
};

export const CARD = {
  eg: {title: 'من اللي في مخزنك', body: 'بيض + طماطم = شكشوكة'},
  sa: {title: 'من الموجود في مخزونك', body: 'بيض + طماطم = شكشوكة'},
};

export const HOOK_FPS = 60;
export const HOOK_FRAMES = 5 * HOOK_FPS;

/** فتحة البُق: بتتحرك طول ما المتكلم بيقول */
export const talk = (dialect: Dialect, who: Line['who'], t: number) =>
  LINES[dialect].some((l) => l.who === who && t >= l.start && t < l.end - 0.12) ? 0.15 + Math.abs(Math.sin(t * 19)) * 0.75 : 0;
