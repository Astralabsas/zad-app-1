import type { DetectedCollision, TaskAssignment } from "../familyOrOptimizer.ts";

export function clock(min: number): string {
  const m = ((min % 1440) + 1440) % 1440;
  const h24 = Math.floor(m / 60);
  const mm = m % 60;
  const period = h24 < 12 ? "ص" : "م";
  let h12 = h24 % 12;
  if (h12 === 0) h12 = 12;
  const mmStr = mm < 10 ? "0" + mm : String(mm);
  return `${h12}:${mmStr} ${period}`;
}

export function familyDayText(
  collisions: readonly Pick<DetectedCollision, "detailAr">[],
  plan: readonly Pick<
    TaskAssignment,
    "taskTitle" | "action" | "assignedStartMin" | "driverName"
  >[],
  count: number,
  /** Lines of the plan that are not an appointment: who brings what the home needs. */
  errands: readonly string[] = [],
): string {
  const ask = "ده اقتراح بس: اسأل العميل الأول، ومتغيّرش أي ميعاد من غير موافقته.";
  if (collisions.length === 0) {
    const head = count === 0
      ? "مفيش مواعيد ولا مشاوير مسجّلة في اليوم ده."
      : `مفيش تعارض في اليوم ده (${count} مواعيد ومشاوير).`;
    return errands.length ? [head, "اقتراح زاد:", ...errands.map((e) => "- " + e), ask].join("\n") : head;
  }

  const lines: string[] = [];
  lines.push("فيه تعارض في اليوم ده:");
  for (const c of collisions.slice(0, 4)) {
    lines.push("- " + c.detailAr);
  }

  const changed = plan
    .filter((p) => p.action !== "keep")
    .sort((a, b) => {
      if (a.assignedStartMin !== b.assignedStartMin) {
        return a.assignedStartMin - b.assignedStartMin;
      }
      return a.taskTitle < b.taskTitle ? -1 : a.taskTitle > b.taskTitle ? 1 : 0;
    });

  if (changed.length > 0 || errands.length > 0) {
    lines.push("اقتراح زاد:");
    for (const p of changed) {
      if (p.action === "shift") {
        let line = `- «${p.taskTitle}» يتنقل لـ${clock(p.assignedStartMin)}`;
        if (p.driverName !== null) {
          line += ` مع ${p.driverName}`;
        }
        lines.push(line);
      } else if (p.action === "delegate_transport") {
        lines.push(`- «${p.taskTitle}» في ميعاده بتوصيلة خارجية`);
      } else if (p.action === "defer") {
        lines.push(`- «${p.taskTitle}» يتأجل ليوم تاني`);
      }
    }
    lines.push(...errands.map((e) => "- " + e), ask);
  } else {
    lines.push("مالقيتش ترتيب أحسن. اسأل العميل يحب يغيّر أنهي واحد.");
  }

  return lines.join("\n");
}
