// تذكير العربية (car_reminder، مايجريشن 20261204120000). الماسح بيكتب المهمة، والمنفّذ بيعدّيها على نفس حراس أي
// مبادرة (كتم، ساعات هادية، مسافة، سقف). الرسالة بتتكتب وقت الإرسال من zad_car_state من غير موديل: كل تاريخ وكل
// كيلو فيها من اللي العميل كتبه، وتنبيه الكيلومتر بيقول إنه محسوب من آخر قراءة هو سجلها.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { proactiveTurn } from "../_shared/conversationLog.ts";
import { wordFor } from "../_shared/notifyWording.ts";

export interface CarTaskState {
  id: string;
  task: string;
  due_date: string | null;
  date_state: string | null;
  due_km: number | null;
  km_left: number | null;
  km_state: string | null;
}

export interface CarState {
  id: string;
  name: string;
  odometer_km: number | null;
  odometer_date: string | null;
  tasks: CarTaskState[];
}

const LABELS: Record<string, string> = {
  oil: "زيت المحرك",
  tyres: "الكاوتش",
  battery: "البطارية",
  insurance: "التأمين",
  licence: "الرخصة",
};

const clean = (s: string) => s.replace(/[\u0000-\u001f\u007f«»]/g, " ").replace(/\s+/g, " ").trim().slice(0, 40);
const due = (s: string | null) => s === "soon" || s === "overdue";

/** سطر لكل مستحق. فاضي = مفيش حاجة تتقال (العميل حدّث البيانات في النص). */
export function carReminderLines(cars: CarState[]): string[] {
  const lines: string[] = [];
  for (const car of cars) {
    for (const t of car.tasks) {
      const what = `${LABELS[t.task] ?? t.task} - «${clean(car.name)}»`;
      if (due(t.date_state) && t.due_date) {
        const renewal = t.task === "insurance" || t.task === "licence";
        const verb = renewal
          ? (t.date_state === "overdue" ? "انتهى يوم" : "بينتهي يوم")
          : (t.date_state === "overdue" ? "فات ميعاده يوم" : "ميعاده يوم");
        lines.push(`• ${what}: ${verb} ${t.due_date}.`);
      }
      if (due(t.km_state) && t.due_km != null && t.km_left != null && car.odometer_km != null) {
        const read = `آخر قراءة عداد سجلتها ${car.odometer_km} كم${car.odometer_date ? ` (يوم ${car.odometer_date})` : ""}`;
        const left = t.km_state === "overdue" ? `عدّى ميعاده (${t.due_km} كم)` : `فاضل ${t.km_left} كم على ${t.due_km} كم`;
        lines.push(`• ${what}: ${left}، حسب ${read}.`);
      }
    }
  }
  return lines;
}

export interface CarReminderDeps {
  pushDevice: (userId: string, title: string, text: string, data: Record<string, string>) => Promise<unknown>;
  pushTelegram: (userId: string, title: string, text: string, taskId: string) => Promise<unknown>;
}

export async function deliverCarReminder(
  sb: SupabaseClient,
  task: { id: string; user_id: string },
  deps: CarReminderDeps,
): Promise<"sent" | "skipped"> {
  const finish = (status: "done" | "cancelled", result: string) =>
    sb.from("agent_tasks").update({ status, result, updated_at: new Date().toISOString() }).eq("id", task.id);

  const { data, error } = await sb.rpc("zad_car_state", { p_uid: task.user_id });
  if (error) throw new Error(`zad_car_state: ${error.message}`);
  const cars = ((data as { cars?: CarState[] } | null)?.cars) ?? [];
  const lines = carReminderLines(cars);
  if (lines.length === 0) {
    await finish("cancelled", "no longer relevant");
    return "skipped";
  }
  const title = "زاد بيفكّرك بالعربية";
  const body = `${lines.join("\n")}\n\nلو اتعمل أو العداد اتغير، حدّثه في «الصيانة».`;
  const carNames = cars.map((c) => clean(c.name)).filter(Boolean);
  const said = await wordFor(sb, task.user_id, title, body, carNames);

  await finish("done", said.message);
  const [note, turn] = await Promise.all([
    sb.from("app_notifications").insert({ user_id: task.user_id, title: said.title, message: said.message }),
    sb.from("zad_chat_turns").insert({ user_id: task.user_id, role: "assistant", text: proactiveTurn(said.title, said.message) }),
  ]);
  if (note.error) console.error(`[car_reminder] app_notifications failed for task ${task.id}:`, note.error.message);
  if (turn.error) console.error(`[car_reminder] zad_chat_turns failed for task ${task.id}:`, turn.error.message);
  const [device, telegram] = await Promise.all([
    deps.pushDevice(task.user_id, said.title, said.message.slice(0, 180), { route: "home" }),
    deps.pushTelegram(task.user_id, said.title, said.message, task.id),
  ]);
  console.log(`[car_reminder] task ${task.id} → device: ${device}, telegram: ${telegram}`);
  return "sent";
}
