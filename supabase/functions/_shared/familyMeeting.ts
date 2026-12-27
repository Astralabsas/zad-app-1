export type Chore = {
  title: string;
  owner: string | null;
  due: string | null;
  doneAt: string | null;
};

export type MeetingCard = {
  done: { owner: string; count: number }[]; // done within [weekStart, weekEnd], grouped by owner (null owner -> "البيت"), sorted count desc then owner asc
  late: { title: string; owner: string }[]; // not done and due < today, sorted by due asc, max 5
  nextWeek: { owner: string; titles: string[] }[]; // not done and today <= due <= today+7 days, grouped by owner, titles in due order, owners sorted asc
  headline: string; // Arabic, see rules
};

function addDays(dateStr: string, days: number): string {
  const [y, m, d] = dateStr.slice(0, 10).split("-").map(Number);
  const date = new Date(Date.UTC(y, m - 1, d + days));
  const yyyy = date.getUTCFullYear();
  const mm = String(date.getUTCMonth() + 1).padStart(2, "0");
  const dd = String(date.getUTCDate()).padStart(2, "0");
  return `${yyyy}-${mm}-${dd}`;
}

function toArabicIndic(num: number): string {
  const digits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(num).replace(/\d/g, (d) => digits[Number(d)]);
}

export function familyMeeting(chores: Chore[], today: string): MeetingCard {
  const todayFormatted = today.slice(0, 10);
  const weekStart = addDays(todayFormatted, -6);
  const weekEnd = todayFormatted;
  const nextWeekEnd = addDays(todayFormatted, 7);

  const doneMap = new Map<string, number>();
  let totalDoneCount = 0;

  const lateChores: { title: string; owner: string; due: string }[] = [];
  const nextWeekMap = new Map<string, { title: string; due: string }[]>();

  for (const chore of chores) {
    if (chore.doneAt) {
      const doneDate = chore.doneAt.slice(0, 10);
      if (doneDate >= weekStart && doneDate <= weekEnd) {
        totalDoneCount++;
        const owner = chore.owner ?? "البيت";
        doneMap.set(owner, (doneMap.get(owner) ?? 0) + 1);
      }
    } else if (chore.due) {
      const dueDate = chore.due.slice(0, 10);
      if (dueDate < todayFormatted) {
        lateChores.push({
          title: chore.title,
          owner: chore.owner ?? "البيت",
          due: dueDate,
        });
      } else if (dueDate >= todayFormatted && dueDate <= nextWeekEnd) {
        const owner = chore.owner ?? "البيت";
        if (!nextWeekMap.has(owner)) {
          nextWeekMap.set(owner, []);
        }
        nextWeekMap.get(owner)!.push({ title: chore.title, due: dueDate });
      }
    }
  }

  const done = Array.from(doneMap.entries())
    .map(([owner, count]) => ({ owner, count }))
    .sort((a, b) => b.count - a.count || a.owner.localeCompare(b.owner));

  const totalLateCount = lateChores.length;
  lateChores.sort((a, b) => a.due.localeCompare(b.due));
  const late = lateChores
    .slice(0, 5)
    .map(({ title, owner }) => ({ title, owner }));

  const nextWeek = Array.from(nextWeekMap.entries())
    .map(([owner, items]) => {
      items.sort((a, b) => a.due.localeCompare(b.due));
      return {
        owner,
        titles: items.map((item) => item.title),
      };
    })
    .sort((a, b) => a.owner.localeCompare(b.owner));

  let headline: string;
  if (chores.length === 0) {
    headline = "أسبوع هادي، مفيش مهام.";
  } else {
    const dStr = toArabicIndic(totalDoneCount);
    const lStr = toArabicIndic(totalLateCount);
    headline = `اتعمل ${dStr} حاجة${totalLateCount > 0 ? `، و${lStr} متأخرة` : ""}.`;
  }

  return {
    done,
    late,
    nextWeek,
    headline,
  };
}
