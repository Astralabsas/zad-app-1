// سلسلة الدوا: بعد إشعارات E10 بيفتح مهمة واحدة للمسؤول الواحد (zad_medicine_task_open) ومعاها أقرب صيدليات من نفس كود E10
// (الكاش وgoogleNearby اللي في index.ts، متبعتين هنا كدالة)، وبيبعت إشعار بوت للمسؤول بس (مش لصاحب الدوا القاصر).
// الكتابة كلها في RPC السيرفر (مفيش جدول بيتكتب من هنا غير app_notifications زي E10). التبعيات متبعتة عشان التست من غير شبكة.
import {
  civilDateIn,
  medicineTaskDedupeKey,
  medicineTaskMessage,
  planMedicineTasks,
  TASK_PUSH_TITLE,
  type TaskCandidate,
} from "../_shared/or/medicineTask.ts";
import { type NearPharmacy, pickNearestPharmacies, type PlaceLike } from "../_shared/or/pharmacyShortage.ts";
import { localHourIn, quietWindowOf } from "../zad-brain/shared.ts";

export interface TaskRow {
  item_id: string;
  item_name: string;
  remaining_quantity: number | null;
  daily_dose_count: number | null;
  units_per_dose: number | null;
  family_id: string;
  responsible_user: string;
  self_managed: boolean;
  person: string | null;
  tz: string;
  sleep_bed: string | null;
  sleep_wake: string | null;
  sent_today: number;
  lat: number | null;
  lon: number | null;
}

export interface TaskDeps {
  nowMs: number;
  nearby: (lat: number, lon: number) => Promise<PlaceLike[]>;
  open: (itemId: string, meta: Record<string, unknown>, message: string) => Promise<{ ok: boolean; duplicate?: boolean; reason?: string }>;
  push: (userId: string, title: string, message: string, dedupeKey: string) => Promise<void>;
}

export async function runMedicineTasks(rows: readonly TaskRow[], d: TaskDeps): Promise<Record<string, number>> {
  const stats: Record<string, number> = { task_opened: 0 };
  const byItem = new Map<string, TaskRow>();
  const cands: TaskCandidate[] = rows.map((r) => {
    byItem.set(r.item_id, r);
    return {
      item_id: r.item_id, item_name: r.item_name, remaining_quantity: r.remaining_quantity, daily_dose_count: r.daily_dose_count,
      units_per_dose: r.units_per_dose, responsible_user: r.responsible_user, self_managed: r.self_managed, person: r.person,
      sent_today: Number(r.sent_today) || 0, tz: r.tz, localHour: localHourIn(r.tz, d.nowMs),
      quiet: quietWindowOf(r.sleep_bed, r.sleep_wake), today: civilDateIn(r.tz, d.nowMs),
    };
  });
  for (const line of planMedicineTasks(cands)) {
    const row = byItem.get(line.candidate.item_id)!;
    try {
      let nearest: NearPharmacy[] = [];
      const lat = Number(row.lat), lon = Number(row.lon);
      if (row.lat !== null && row.lon !== null && Number.isFinite(lat) && Number.isFinite(lon)) {
        nearest = pickNearestPharmacies(await d.nearby(lat, lon), lat, lon, 2);
      }
      const message = medicineTaskMessage(line, nearest);
      const r = await d.open(row.item_id, {
        days_left: line.daysLeft, suggested_qty: line.suggestedQty, pharmacies: nearest.map((p) => ({ name: p.name, meters: p.meters })),
      }, message);
      if (!r.ok || r.duplicate) {
        const k = r.duplicate ? "task_duplicate" : `task_${r.reason ?? "refused"}`;
        stats[k] = (stats[k] ?? 0) + 1;
        continue;
      }
      stats.task_opened++;
      // إشعار واحد للمسؤول. اللي بيدير دوا لنفسه (self_managed) E10 بيبلّغه أصلاً، فمفيش تنبيه تاني ليه.
      if (!row.self_managed) {
        await d.push(row.responsible_user, TASK_PUSH_TITLE, message, medicineTaskDedupeKey(row.item_id, line.candidate.today));
      }
    } catch (e) {
      stats.task_failed = (stats.task_failed ?? 0) + 1;
      console.error("[pharmacy-shortage] medicine task failed:", (e as Error).message);
    }
  }
  return stats;
}
