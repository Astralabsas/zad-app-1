export type Occasion = "eid" | "ramadan" | "birthday" | "school_start";
export interface Holder { userId: string; domains: string[]; minor: boolean }
export interface PrepTask { title: string; domain: string; daysBefore: number; ownerId: string | null; why: string }

const domainAr: Record<string, string> = {
  shopping: "المشتريات",
  money: "الفلوس",
  schedule: "المواعيد",
};

interface Template { title: string; domain: string; daysBefore: number }

const templates: Record<Occasion, Template[]> = {
  eid: [
    { title: "لبس العيد", domain: "shopping", daysBefore: 10 },
    { title: "حلويات وكحك", domain: "shopping", daysBefore: 3 },
    { title: "العيدية", domain: "money", daysBefore: 2 },
  ],
  ramadan: [
    { title: "تموين رمضان", domain: "shopping", daysBefore: 7 },
    { title: "ميزانية الشهر", domain: "money", daysBefore: 5 },
  ],
  birthday: [
    { title: "الهدية", domain: "shopping", daysBefore: 5 },
    { title: "التورتة", domain: "shopping", daysBefore: 1 },
  ],
  school_start: [
    { title: "الأدوات والكتب", domain: "shopping", daysBefore: 14 },
    { title: "مصاريف المدرسة", domain: "money", daysBefore: 10 },
    { title: "مواعيد المواصلات", domain: "schedule", daysBefore: 7 },
  ],
};

export function occasionPlan(kind: Occasion, holders: readonly Holder[]): PrepTask[] {
  const tpls = templates[kind];
  return tpls.map((t) => {
    const owner = holders.find((h) => !h.minor && h.domains.includes(t.domain));
    if (owner) {
      return {
        title: t.title,
        domain: t.domain,
        daysBefore: t.daysBefore,
        ownerId: owner.userId,
        why: "ماسك " + domainAr[t.domain],
      };
    }
    return {
      title: t.title,
      domain: t.domain,
      daysBefore: t.daysBefore,
      ownerId: null,
      why: "محتاج حد يمسكه",
    };
  });
}
