// 2.6: Driver & Transport Coordination (`zad_household_staff` + `zad_trips`).
//
// Privacy & safety invariants:
// - Staff rows live in `zad_household_staff`, NOT `family_members`, so drivers never inherit
//   money, health, memory, or family chat access.
// - Only household admins/parents (`admin`, `head`, `owner`, `parent`) may assign trips;
//   minors/children and non-admin members are strictly refused.
// - Trip records and responses expose ONLY trip logistics (`title`, `place`, `at`, `status`).

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { isMinorAccount } from "../_shared/minor.ts";
import { recordAction, type AuditScope } from "./audit.ts";
import type { RunContext } from "./validators.ts";

export interface DriverStaffRow {
  id: string;
  family_id: string;
  user_id: string | null;
  kind: string;
  label: string | null;
  created_at?: string;
}

export interface TripRow {
  id: string;
  family_id: string;
  staff_id: string;
  title: string;
  place: string | null;
  at: string | null;
  status: string;
  created_at?: string;
}

interface CallerMemberRow {
  id?: string | null;
  family_id: string | null;
  user_id: string | null;
  role: string | null;
  member_kind?: string | null;
  birth_year?: number | null;
}

const ADMIN_ROLES = new Set(["admin", "head", "owner", "parent"]);

/**
 * Resolves active claimed drivers (`kind = 'driver'` and `user_id != null`) for a family.
 */
export async function findActiveDrivers(
  sb: SupabaseClient,
  familyId: string,
): Promise<DriverStaffRow[]> {
  if (!familyId) return [];
  const { data, error } = await sb.from("zad_household_staff")
    .select("id,family_id,user_id,kind,label,created_at")
    .eq("family_id", familyId)
    .eq("kind", "driver")
    .not("user_id", "is", null)
    .order("created_at", { ascending: true })
    .limit(20);
  if (error || !data) return [];
  return (data as DriverStaffRow[]).filter((d) =>
    d.family_id === familyId && d.kind === "driver" && typeof d.user_id === "string" && d.user_id.length > 0
  );
}

function isCallerMinor(member: CallerMemberRow | null, nowYear: number): boolean {
  if (!member) return false;
  const role = String(member.role ?? "").trim().toLowerCase();
  const kind = String(member.member_kind ?? "").trim().toLowerCase();
  if (role === "child" || kind === "child" || kind === "teen") return true;
  if (typeof member.birth_year === "number" && Number.isFinite(member.birth_year)) {
    return nowYear - member.birth_year < 18;
  }
  return false;
}

/**
 * Assigns a pending trip in `zad_trips` to an active claimed driver in the caller's household.
 * Enforces admin/parent-only access and blocks minors/non-admins.
 */
export async function assignDriverTrip(
  sb: SupabaseClient,
  userId: string,
  input: Record<string, unknown>,
  ctx?: RunContext,
  scope?: AuditScope,
  now = new Date(),
): Promise<string> {
  const title = String(input?.title ?? "").trim();
  if (title.length < 1 || title.length > 120) {
    return "مرفوض: عنوان المشوار (title) لازم يكون من ١ لـ١٢٠ حرف.";
  }

  const rawPlace = input?.place != null ? String(input.place).trim() : "";
  if (rawPlace.length > 200) {
    return "مرفوض: المكان (place) أطول من ٢٠٠ حرف.";
  }
  const place = rawPlace || null;

  let atIso: string | null = null;
  if (input?.at !== undefined && input?.at !== null && String(input.at).trim() !== "") {
    const parsed = Date.parse(String(input.at).trim());
    if (!Number.isFinite(parsed)) {
      return "مرفوض: وقت المشوار (at) لازم يكون بصيغة ISO 8601 صحيحة.";
    }
    atIso = new Date(parsed).toISOString();
  }

  const { data: meRaw, error: meErr } = await sb.from("family_members")
    .select("id,family_id,user_id,role,member_kind,birth_year")
    .eq("user_id", userId)
    .eq("is_home", true)
    .maybeSingle();
  if (meErr) {
    return `مرفوض: مقدرتش أتحقق من صلاحية العيلة: ${meErr.message}`;
  }
  const me = meRaw as CallerMemberRow | null;
  if (!me?.family_id) {
    return "مرفوض: توجيه السائق متاح لأدمن/ولي أمر العيلة فقط.";
  }

  if (isCallerMinor(me, now.getUTCFullYear()) || await isMinorAccount(sb, userId, me.role)) {
    return "مرفوض: ده حساب طفل/قاصر — توجيه السائق متاح لولي الأمر/المسؤول فقط.";
  }

  const role = String(me.role ?? "").trim().toLowerCase();
  if (!ADMIN_ROLES.has(role)) {
    return "مرفوض: توجيه السائق متاح لولي الأمر/الأدمن (admin/head/parent) فقط.";
  }

  const drivers = await findActiveDrivers(sb, me.family_id);
  if (drivers.length === 0) {
    return "مرفوض: مفيش سائق مفعّل مربوط بالعيلة دلوقتي — لازم السائق يفعّل كود الدعوة الأول.";
  }

  const wantedId = typeof input?.staff_id === "string" ? input.staff_id.trim() : "";
  const wantedLabel = typeof input?.driver_label === "string" ? input.driver_label.trim().toLowerCase() : "";

  let driver: DriverStaffRow | undefined;
  if (wantedId) {
    driver = drivers.find((d) => d.id === wantedId);
    if (!driver) {
      return "مرفوض: السائق المطلوب مش موجود أو مش مفعّل في العيلة دي.";
    }
  } else if (wantedLabel) {
    const matches = drivers.filter((d) => (d.label ?? "").trim().toLowerCase() === wantedLabel);
    if (matches.length === 0) {
      return "مرفوض: مفيش سائق مفعّل بالاسم ده في العيلة.";
    }
    if (matches.length > 1) {
      return "مرفوض: فيه أكتر من سائق بنفس الاسم — حدد معرّف السائق (staff_id).";
    }
    driver = matches[0];
  } else if (drivers.length === 1) {
    driver = drivers[0];
  } else {
    const labels = drivers.map((d) => d.label || d.id).join("، ");
    return `مرفوض: فيه أكتر من سائق مفعّل (${labels}) — حدد السائق المطلوب.`;
  }

  const { data: created, error: insErr } = await sb.from("zad_trips")
    .insert({
      family_id: me.family_id,
      staff_id: driver.id,
      title,
      place,
      at: atIso,
      status: "pending",
    })
    .select("id,family_id,staff_id,title,place,at,status,created_at")
    .single();
  if (insErr || !created) {
    return `مرفوض: مقدرتش أسجّل مشوار السائق: ${insErr?.message ?? "unknown"}`;
  }

  const row = created as TripRow;
  if (ctx) {
    ctx.mutationCount++;
    ctx.mutations.push({
      tool: "assign_driver_trip",
      old: null,
      new: { trip_id: row.id, staff_id: row.staff_id, title: row.title, status: row.status },
    });
  }
  if (scope) {
    await recordAction(sb, userId, scope, {
      tool: "assign_driver_trip",
      input: { title: row.title, place: row.place, at: row.at, staff_id: row.staff_id },
      table: "zad_trips",
      targetId: row.id,
      previous: null,
      next: {
        id: row.id,
        family_id: row.family_id,
        staff_id: row.staff_id,
        title: row.title,
        place: row.place,
        at: row.at,
        status: row.status,
      },
      summary: `تعيين مشوار للسائق: ${row.title}`,
    });
  }

  return JSON.stringify({
    ok: true,
    trip_id: row.id,
    staff_id: row.staff_id,
    driver_label: driver.label ?? "السائق",
    title: row.title,
    place: row.place ?? null,
    at: row.at ?? null,
    status: row.status,
  });
}
