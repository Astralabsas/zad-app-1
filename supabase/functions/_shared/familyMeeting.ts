export type Chore = {
  title: string;
  owner: string | null;
  due: string | null;
  doneAt: string | null;
};

export type MeetingCard = {
  done: { owner: string; count: number }[];
  late: { title: string; owner: string }[];
  nextWeek: { owner: string; titles: string[] }[];
  headline: string;
};

function addDays(dateStr: string, days: number): string {
  const d = new Date(dateStr + "T00:00:00Z");
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

function toArabicIndic(num: number): string {
  const digits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return num.toString().replace(/\d/g, (d) => digits[parseInt(d, 10)]);
}

export function familyMeeting(chores: Chore[], today: string): MeetingCard {
  if (chores.length === 0) {
    return {
      done: [],
      late: [],
      nextWeek: [],
      headline: "أسبوع هادئ، لا مهام.",
    };
  }

  const weekStart = addDays(today, -6);
  const weekEnd = today;
  const nextWeekEnd = addDays(today, 7);

  const getDate = (s: string | null) => (s ? s.slice(0, 10) : null);

  // 1. Done: doneAt within [weekStart, weekEnd]
  const doneMap = new Map<string, number>();
  let totalDoneCount = 0;

  for (const chore of chores) {
    if (chore.doneAt) {
      const doneDate = getDate(chore.doneAt)!;
      if (doneDate >= weekStart && doneDate <= weekEnd) {
        const owner = chore.owner ?? "البيت";
        doneMap.set(owner, (doneMap.get(owner) ?? 0) + 1);
        totalDoneCount++;
      }
    }
  }

  const done = Array.from(doneMap.entries())
    .map(([owner, count]) => ({ owner, count }))
    .sort((a, b) => {
      if (b.count !== a.count) return b.count - a.count;
      return a.owner < b.owner ? -1 : a.owner > b.owner ? 1 : 0;
    });

  // 2. Late: not done and due < today
  const lateChores: { title: string; owner: string; due: string }[] = [];

  for (const chore of chores) {
    if (!chore.doneAt && chore.due) {
      const dueDate = getDate(chore.due)!;
      if (dueDate < today) {
        lateChores.push({
          title: chore.title,
          owner: chore.owner ?? "البيت",
          due: dueDate,
        });
      }
    }
  }

  const totalLateCount = lateChores.length;

  lateChores.sort((a, b) => (a.due < b.due ? -1 : a.due > b.due ? 1 : 0));

  const late = lateChores.slice(0, 5).map(({ title, owner }) => ({ title, owner }));

  // 3. NextWeek: not done and today <= due <= today+7
  const nextWeekChores: { title: string; owner: string; due: string }[] = [];

  for (const chore of chores) {
    if (!chore.doneAt && chore.due) {
      const dueDate = getDate(chore.due)!;
      if (dueDate >= today && dueDate <= nextWeekEnd) {
        nextWeekChores.push({
          title: chore.title,
          owner: chore.owner ?? "البيت",
          due: dueDate,
        });
      }
    }
  }

  nextWeekChores.sort((a, b) => (a.due < b.due ? -1 : a.due > b.due ? 1 : 0));

  const nextWeekMap = new Map<string, string[]>();
  for (const chore of nextWeekChores) {
    if (!nextWeekMap.has(chore.owner)) {
      nextWeekMap.set(chore.owner, []);
    }
    nextWeekMap.get(chore.owner)!.push(chore.title);
  }

  const nextWeek = Array.from(nextWeekMap.entries())
    .map(([owner, titles]) => ({ owner, titles }))
    .sort((a, b) => (a.owner < b.owner ? -1 : a.owner > b.owner ? 1 : 0));

  // 4. Headline
  const doneStr = toArabicIndic(totalDoneCount);
  const lateStr = toArabicIndic(totalLateCount);
  const headline = `أُنجز ${doneStr} من المهام${totalLateCount > 0 ? `، و${lateStr} متأخرة` : ""}.`;

  return {
    done,
    late,
    nextWeek,
    headline,
  };
}
