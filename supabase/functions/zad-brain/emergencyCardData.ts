// emergencyCardData.ts — كارت الطوارئ للموبايل (٢.٨): حساسية وأمراض مزمنة وأدوية وأرقام طوارئ، لكل شخص.
// الشخص = العميل نفسه، والناس اللي بيتولّى أمرهم (for_person في صيدليته)، وأفراد العيلة اللي وافقوا على
// مشاركة «الأدوية» (zad_family_share_granted(viewer, owner, 'medicines')) — غير كده مايظهروش. كله اللي الفرد قاله
// بنفسه: مفيش تشخيص ولا جرعة مقترحة. نقي + بورت عشان التست.

import { AMBULANCE_NUMBERS } from "./emergency.ts";
import { normalizeForPerson } from "./shared.ts";
import { type FamilyScope, loadFamilyScope } from "../_shared/familyScope.ts";

export interface EmergencyPerson {
  person: string;
  is_me: boolean;
  conditions: Array<{ condition: string; note: string | null }>;
  medicines: Array<{ name: string; dosage: string | null; dose_times: string | null }>;
  phones: Array<{ label: "emergency" | "doctor"; number: string }>;
}
export interface EmergencyCardData {
  generated_at: string;
  ambulance: string | null;
  people: EmergencyPerson[];
}

export interface EmergencyPort {
  country(): Promise<string | null>;
  /** أفراد العيلة (غير العميل) اللي ليهم حساب. */
  members(): Promise<Array<{ user_id: string; alias: string | null }>>;
  shareGranted(ownerId: string): Promise<boolean>;
  medicines(userIds: string[]): Promise<Array<{ user_id: string; name: string; dosage: string | null; dose_times: string | null; for_person: string | null }>>;
  health(userIds: string[]): Promise<Array<{ user_id: string; condition: string; note: string | null }>>;
  glucose(userIds: string[]): Promise<Array<{ user_id: string; emergency_phone: string | null; doctor_phone: string | null }>>;
}

export async function emergencyCardData(port: EmergencyPort, viewerId: string, now = Date.now()): Promise<EmergencyCardData> {
  const members = await port.members();
  const granted: Array<{ user_id: string; alias: string | null }> = [];
  for (const m of members) if (m.user_id !== viewerId && await port.shareGranted(m.user_id)) granted.push(m);
  const ids = [viewerId, ...granted.map((g) => g.user_id)];
  const [country, meds, health, glucose] = await Promise.all([
    port.country(), port.medicines(ids), port.health(ids), port.glucose(ids),
  ]);
  const code = String(country ?? "").trim().toUpperCase();
  const phonesOf = (uid: string): EmergencyPerson["phones"] => {
    const g = glucose.find((x) => x.user_id === uid);
    const out: EmergencyPerson["phones"] = [];
    if (g?.emergency_phone?.trim()) out.push({ label: "emergency", number: g.emergency_phone.trim() });
    if (g?.doctor_phone?.trim()) out.push({ label: "doctor", number: g.doctor_phone.trim() });
    return out;
  };
  const medsOf = (uid: string, forPerson: string | null) =>
    meds.filter((m) => m.user_id === uid && (normalizeForPerson(m.for_person) ?? null) === forPerson)
      .map((m) => ({ name: m.name, dosage: m.dosage, dose_times: m.dose_times }));
  const people: EmergencyPerson[] = [{
    person: "أنا", is_me: true,
    conditions: health.filter((h) => h.user_id === viewerId).map((h) => ({ condition: h.condition, note: h.note })),
    medicines: medsOf(viewerId, null), phones: phonesOf(viewerId),
  }];
  const dependants = [...new Set(meds.filter((m) => m.user_id === viewerId).map((m) => normalizeForPerson(m.for_person)).filter((p): p is string => !!p))];
  for (const p of dependants) people.push({ person: p, is_me: false, conditions: [], medicines: medsOf(viewerId, p), phones: [] });
  for (const g of granted) {
    people.push({
      person: (g.alias ?? "").trim() || "فرد من العيلة", is_me: false,
      conditions: health.filter((h) => h.user_id === g.user_id).map((h) => ({ condition: h.condition, note: h.note })),
      medicines: medsOf(g.user_id, null), phones: phonesOf(g.user_id),
    });
  }
  return { generated_at: new Date(now).toISOString(), ambulance: AMBULANCE_NUMBERS[code] ?? null, people };
}

// deno-lint-ignore no-explicit-any
export function supabaseEmergencyPort(sb: any, viewerId: string): EmergencyPort {
  const rows = async <T>(q: PromiseLike<{ data: unknown; error: unknown }>): Promise<T[]> => {
    const { data, error } = await q;
    if (error) throw new Error(String((error as { message?: string }).message ?? error));
    return (data ?? []) as T[];
  };
  let scope: Promise<FamilyScope> | undefined; // بوابة القراية الواحدة: تحميلة واحدة للطلب
  return {
    async country() {
      const { data } = await sb.from("zad_users").select("country").eq("id", viewerId).maybeSingle();
      return (data as { country?: string | null } | null)?.country ?? null;
    },
    async members() {
      const { data: me } = await sb.from("family_members").select("family_id").eq("user_id", viewerId).eq("is_home", true).maybeSingle();
      const fid = (me as { family_id?: string } | null)?.family_id;
      if (!fid) return [];
      return (await rows<{ user_id: string | null; alias: string | null }>(sb.from("family_members").select("user_id,alias").eq("family_id", fid)))
        .filter((m): m is { user_id: string; alias: string | null } => !!m.user_id && m.user_id !== viewerId);
    },
    async shareGranted(ownerId) {
      scope ??= loadFamilyScope(sb, viewerId);
      return (await scope).grants(ownerId, "medicines");
    },
    medicines: (ids) => rows(sb.from("zad_pharmacy_items").select("user_id,name,dosage,dose_times,for_person").in("user_id", ids)),
    health: (ids) => rows(sb.from("zad_health_context").select("user_id,condition,note").in("user_id", ids)),
    glucose: (ids) => rows(sb.from("zad_glucose_settings").select("user_id,emergency_phone,doctor_phone").in("user_id", ids)),
  };
}
