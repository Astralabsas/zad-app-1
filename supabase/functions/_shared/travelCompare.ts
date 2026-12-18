// 7.4: Travel, Stays & Local Transport Price Comparison (behind `ZAD_TRAVEL_COMPARE`, default OFF).
//
// Compares structured flight, hotel, and local transport options by all-in total cost and
// family constraints, ranking the cheapest valid options first with explicit affiliate
// disclosure links and strict ZERO auto-booking without explicit user approval.

import { isSheinUrl } from "./commissionLinks.ts";

export type Env = (name: string) => string | undefined;
const denoEnv: Env = (n) => Deno.env.get(n);

export const TRAVEL_COMPARE_FLAG = "ZAD_TRAVEL_COMPARE";

/** Flag is OFF by default; enabled only when explicitly set to "1" or "true". */
export function travelCompareEnabled(env: Env = denoEnv): boolean {
  const raw = (env(TRAVEL_COMPARE_FLAG) ?? "").trim().toLowerCase();
  return raw === "1" || raw === "true";
}

export type TravelCategory = "flight" | "hotel" | "local_transport";
export type TravelLanguage = "ar" | "en" | "tr";

export interface FamilyTravelConstraints {
  adults: number;
  children?: number;
  infants?: number;
  nights?: number;
  maxTotalCost?: number | null;
  maxStops?: number | null;
  requireChildSeat?: boolean;
  requireFamilyFriendly?: boolean;
  requireFreeCancellation?: boolean;
  currency?: string;
  language?: string | null;
  /** Untrusted/ignored auto-book flag: Zad ALWAYS forbids auto-booking without explicit approval. */
  autoBook?: boolean;
}

export interface TravelOptionInput {
  id: string;
  category: TravelCategory;
  provider: string;
  title: string;
  currency?: string;
  /** Unit price: per-traveler fare (flight), per-night room rate (hotel), or base fare (transport). */
  basePrice: number;
  /** Additional taxes/fees (per traveler for flight, total stay for hotel, total trip for transport). */
  taxesAndFees?: number;
  /** Baggage / seat / child-seat extra fees. */
  extraFees?: number;
  /** Optional infant fare per infant (flights). */
  infantFare?: number;
  /** Pricing basis override ("per_person" | "per_night_per_room" | "flat_trip"). */
  priceBasis?: "per_person" | "per_night_per_room" | "flat_trip";
  /** Capacity per unit (e.g., max guests per room or seats per vehicle). */
  maxCapacity?: number;
  stops?: number;
  durationMinutes?: number;
  rating?: number;
  freeCancellation?: boolean;
  familyFriendly?: boolean;
  childSeatAvailable?: boolean;
  bookingUrl?: string | null;
  isAffiliate?: boolean;
  affiliatePartner?: string | null;
}

export interface RankedTravelOption {
  rank: number;
  id: string;
  category: TravelCategory;
  provider: string;
  title: string;
  currency: string;
  totalCost: number;
  costBreakdown: {
    baseSubtotal: number;
    taxesAndFees: number;
    extraFees: number;
    unitsBooked: number;
  };
  stops: number | null;
  durationMinutes: number | null;
  rating: number | null;
  freeCancellation: boolean;
  familyFriendly: boolean;
  bookingUrl: string | null;
  isAffiliate: boolean;
  affiliateDisclosure: string | null;
  /** Invariant: Zad NEVER auto-books any travel option. */
  autoBookAllowed: false;
  requiresExplicitApproval: true;
}

export interface FilteredTravelOption {
  id: string;
  category: TravelCategory;
  reason: string;
}

export interface TravelCompareResult {
  enabled: boolean;
  currency: string;
  language: TravelLanguage;
  totalTravelers: number;
  options: RankedTravelOption[];
  byCategory: Record<TravelCategory, RankedTravelOption[]>;
  cheapestItinerary: {
    flight: RankedTravelOption | null;
    hotel: RankedTravelOption | null;
    local_transport: RankedTravelOption | null;
    combinedTotalCost: number;
    currency: string;
    autoBookAllowed: false;
    requiresExplicitApproval: true;
  };
  filteredOut: FilteredTravelOption[];
  autoBookRejected: boolean;
  disclosure: string;
}

const TRAVEL_DISCLOSURES: Readonly<Record<TravelLanguage, string>> = Object.freeze({
  ar: "إفصاح الشفافية: بعض روابط الحجز روابط تابعة (أفلييت) قد يحصل زاد منها على عمولة دون تكلفة إضافية عليك. لا يتم أي حجز تلقائياً أبداً بدون موافقتك الصريحة.",
  en: "Affiliate & booking disclosure: Some booking links are affiliate links from which Zad may earn a commission at no extra cost to you. Zad never auto-books without your explicit approval.",
  tr: "İş birliği ve rezervasyon bildirimi: Bazı rezervasyon bağlantıları ek maliyet olmaksızın komisyon kazanabileceğimiz iş birliği bağlantılarıdır. Zad açık onayınız olmadan asla otomatik rezervasyon yapmaz.",
});

const LINK_DISCLOSURES: Readonly<Record<TravelLanguage, string>> = Object.freeze({
  ar: "رابط شريك (أفلييت) — الحجز يتم بموافقتك فقط",
  en: "Affiliate link — booking requires your explicit approval",
  tr: "İş birliği bağlantısı — rezervasyon yalnızca açık onayınızla yapılır",
});

export function normalizeTravelLanguage(lang?: string | null): TravelLanguage {
  const raw = String(lang ?? "").trim().toLowerCase();
  if (raw.startsWith("en")) return "en";
  if (raw.startsWith("tr")) return "tr";
  return "ar";
}

export function travelDisclosure(lang?: string | null): string {
  return TRAVEL_DISCLOSURES[normalizeTravelLanguage(lang)];
}

const toMinor = (v: number): number => Math.round(v * 100);
const fromMinor = (m: number): number => Math.round(m) / 100;

function safeMoney(v: unknown): number {
  const n = Number(v);
  return Number.isFinite(n) && n >= 0 ? n : 0;
}

function safeClean(raw: unknown, maxLen = 120): string {
  return String(raw ?? "").replace(/[\r\n\t]+/g, " ").trim().slice(0, maxLen);
}

/** Validates an external travel booking link (HTTPS only, no credentials/ports, no unapproved SHEIN). */
export function sanitizeBookingUrl(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const trimmed = raw.trim();
  if (!trimmed || trimmed.length > 1024 || /\s/.test(trimmed)) return null;
  if (isSheinUrl(trimmed)) return null;
  try {
    const u = new URL(trimmed);
    if (u.protocol !== "https:" || u.username || u.password || u.port) return null;
    return u.toString();
  } catch {
    return null;
  }
}

function computeOptionCost(
  opt: TravelOptionInput,
  adults: number,
  children: number,
  infants: number,
  nights: number,
): {
  baseSubtotal: number;
  taxesAndFees: number;
  extraFees: number;
  totalCost: number;
  unitsBooked: number;
} {
  const payingTravelers = adults + children;
  const totalTravelers = adults + children + infants;
  const base = safeMoney(opt.basePrice);
  const taxes = safeMoney(opt.taxesAndFees);
  const extras = safeMoney(opt.extraFees);
  const infantFare = safeMoney(opt.infantFare);

  if (opt.category === "flight") {
    if (opt.priceBasis === "flat_trip") {
      const baseM = toMinor(base);
      const taxM = toMinor(taxes);
      const extraM = toMinor(extras);
      return {
        baseSubtotal: fromMinor(baseM),
        taxesAndFees: fromMinor(taxM),
        extraFees: fromMinor(extraM),
        totalCost: fromMinor(baseM + taxM + extraM),
        unitsBooked: totalTravelers,
      };
    }
    const baseM = toMinor(base) * payingTravelers + toMinor(infantFare) * infants;
    const taxM = toMinor(taxes) * payingTravelers;
    const extraM = toMinor(extras) * payingTravelers;
    return {
      baseSubtotal: fromMinor(baseM),
      taxesAndFees: fromMinor(taxM),
      extraFees: fromMinor(extraM),
      totalCost: fromMinor(baseM + taxM + extraM),
      unitsBooked: totalTravelers,
    };
  }

  if (opt.category === "hotel") {
    const cap = opt.maxCapacity && opt.maxCapacity > 0 ? Math.floor(opt.maxCapacity) : Math.max(2, totalTravelers);
    const rooms = Math.max(1, Math.ceil(totalTravelers / cap));
    if (opt.priceBasis === "flat_trip") {
      const baseM = toMinor(base);
      const taxM = toMinor(taxes);
      const extraM = toMinor(extras);
      return {
        baseSubtotal: fromMinor(baseM),
        taxesAndFees: fromMinor(taxM),
        extraFees: fromMinor(extraM),
        totalCost: fromMinor(baseM + taxM + extraM),
        unitsBooked: rooms,
      };
    }
    const stayNights = Math.max(1, nights);
    const baseM = toMinor(base) * stayNights * rooms;
    const taxM = toMinor(taxes) * rooms;
    const extraM = toMinor(extras) * rooms;
    return {
      baseSubtotal: fromMinor(baseM),
      taxesAndFees: fromMinor(taxM),
      extraFees: fromMinor(extraM),
      totalCost: fromMinor(baseM + taxM + extraM),
      unitsBooked: rooms,
    };
  }

  // local_transport
  if (opt.priceBasis === "per_person") {
    const baseM = toMinor(base) * payingTravelers;
    const taxM = toMinor(taxes) * payingTravelers;
    const extraM = toMinor(extras);
    return {
      baseSubtotal: fromMinor(baseM),
      taxesAndFees: fromMinor(taxM),
      extraFees: fromMinor(extraM),
      totalCost: fromMinor(baseM + taxM + extraM),
      unitsBooked: payingTravelers,
    };
  }

  const seats = opt.maxCapacity && opt.maxCapacity > 0 ? Math.floor(opt.maxCapacity) : totalTravelers;
  const vehicles = Math.max(1, Math.ceil(totalTravelers / seats));
  const baseM = toMinor(base) * vehicles;
  const taxM = toMinor(taxes) * vehicles;
  const extraM = toMinor(extras) * vehicles;
  return {
    baseSubtotal: fromMinor(baseM),
    taxesAndFees: fromMinor(taxM),
    extraFees: fromMinor(extraM),
    totalCost: fromMinor(baseM + taxM + extraM),
    unitsBooked: vehicles,
  };
}

/**
 * Compares structured flight/hotel/local transport options by all-in total cost and family
 * constraints, returning cheapest ranked options with explicit affiliate disclosure and
 * strict zero auto-booking guarantees. Respects `ZAD_TRAVEL_COMPARE` (default OFF).
 */
export function compareTravelOptions(
  rawOptions: readonly TravelOptionInput[],
  constraints: FamilyTravelConstraints,
  opts: { flagEnabled?: boolean; env?: Env } = {},
): TravelCompareResult {
  const enabled = opts.flagEnabled !== undefined
    ? Boolean(opts.flagEnabled)
    : travelCompareEnabled(opts.env ?? denoEnv);

  const lang = normalizeTravelLanguage(constraints.language);
  const currency = (constraints.currency ?? "SAR").trim().toUpperCase() || "SAR";
  const adults = Math.max(1, Math.floor(Number(constraints.adults) || 1));
  const children = Math.max(0, Math.floor(Number(constraints.children) || 0));
  const infants = Math.max(0, Math.floor(Number(constraints.infants) || 0));
  const nights = Math.max(1, Math.floor(Number(constraints.nights) || 1));
  const totalTravelers = adults + children + infants;
  const autoBookRejected = constraints.autoBook === true;

  const emptyByCategory: Record<TravelCategory, RankedTravelOption[]> = {
    flight: [],
    hotel: [],
    local_transport: [],
  };

  if (!enabled) {
    return {
      enabled: false,
      currency,
      language: lang,
      totalTravelers,
      options: [],
      byCategory: emptyByCategory,
      cheapestItinerary: {
        flight: null,
        hotel: null,
        local_transport: null,
        combinedTotalCost: 0,
        currency,
        autoBookAllowed: false,
        requiresExplicitApproval: true,
      },
      filteredOut: [],
      autoBookRejected,
      disclosure: TRAVEL_DISCLOSURES[lang],
    };
  }

  const maxTotalCost = constraints.maxTotalCost !== null && constraints.maxTotalCost !== undefined &&
      Number.isFinite(Number(constraints.maxTotalCost)) && Number(constraints.maxTotalCost) >= 0
    ? Number(constraints.maxTotalCost)
    : null;
  const maxStops = constraints.maxStops !== null && constraints.maxStops !== undefined &&
      Number.isFinite(Number(constraints.maxStops)) && Number(constraints.maxStops) >= 0
    ? Math.floor(Number(constraints.maxStops))
    : null;
  const requireChildSeat = constraints.requireChildSeat === true;
  const requireFamilyFriendly = constraints.requireFamilyFriendly === true;
  const requireFreeCancellation = constraints.requireFreeCancellation === true;

  const valid: Array<Omit<RankedTravelOption, "rank">> = [];
  const filteredOut: FilteredTravelOption[] = [];

  for (const opt of rawOptions) {
    const id = safeClean(opt?.id, 64);
    const title = safeClean(opt?.title, 120);
    const provider = safeClean(opt?.provider, 80);
    if (!id || !title || !provider) {
      filteredOut.push({ id: id || "unknown", category: opt?.category ?? "flight", reason: "invalid_option" });
      continue;
    }

    const optCurrency = (opt.currency ?? currency).trim().toUpperCase();
    if (optCurrency !== currency) {
      filteredOut.push({ id, category: opt.category, reason: "currency_mismatch" });
      continue;
    }

    if (!Number.isFinite(opt.basePrice) || opt.basePrice <= 0) {
      filteredOut.push({ id, category: opt.category, reason: "invalid_price" });
      continue;
    }

    if (opt.category === "flight" && maxStops !== null && typeof opt.stops === "number" && opt.stops > maxStops) {
      filteredOut.push({ id, category: opt.category, reason: "too_many_stops" });
      continue;
    }

    if (requireFreeCancellation && opt.freeCancellation !== true) {
      filteredOut.push({ id, category: opt.category, reason: "no_free_cancellation" });
      continue;
    }

    if (requireFamilyFriendly && opt.category === "hotel" && opt.familyFriendly === false) {
      filteredOut.push({ id, category: opt.category, reason: "not_family_friendly" });
      continue;
    }

    if (requireChildSeat && opt.category === "local_transport" && opt.childSeatAvailable !== true) {
      filteredOut.push({ id, category: opt.category, reason: "child_seat_unavailable" });
      continue;
    }

    if (
      opt.category === "local_transport" &&
      opt.priceBasis === "flat_trip" &&
      typeof opt.maxCapacity === "number" &&
      opt.maxCapacity > 0 &&
      opt.maxCapacity < totalTravelers
    ) {
      filteredOut.push({ id, category: opt.category, reason: "insufficient_vehicle_capacity" });
      continue;
    }

    const cost = computeOptionCost(opt, adults, children, infants, nights);
    if (maxTotalCost !== null && toMinor(cost.totalCost) > toMinor(maxTotalCost)) {
      filteredOut.push({ id, category: opt.category, reason: "over_budget" });
      continue;
    }

    const bookingUrl = sanitizeBookingUrl(opt.bookingUrl);
    const isAffiliate = opt.isAffiliate === true && bookingUrl !== null;

    valid.push({
      id,
      category: opt.category,
      provider,
      title,
      currency: optCurrency,
      totalCost: cost.totalCost,
      costBreakdown: {
        baseSubtotal: cost.baseSubtotal,
        taxesAndFees: cost.taxesAndFees,
        extraFees: cost.extraFees,
        unitsBooked: cost.unitsBooked,
      },
      stops: typeof opt.stops === "number" && Number.isFinite(opt.stops) ? Math.max(0, Math.floor(opt.stops)) : null,
      durationMinutes: typeof opt.durationMinutes === "number" && Number.isFinite(opt.durationMinutes) &&
          opt.durationMinutes > 0
        ? Math.round(opt.durationMinutes)
        : null,
      rating: typeof opt.rating === "number" && Number.isFinite(opt.rating)
        ? Math.min(5, Math.max(0, Math.round(opt.rating * 10) / 10))
        : null,
      freeCancellation: opt.freeCancellation === true,
      familyFriendly: opt.familyFriendly !== false,
      bookingUrl,
      isAffiliate,
      affiliateDisclosure: isAffiliate ? LINK_DISCLOSURES[lang] : null,
      autoBookAllowed: false,
      requiresExplicitApproval: true,
    });
  }

  const sortCheapest = (a: Omit<RankedTravelOption, "rank">, b: Omit<RankedTravelOption, "rank">) => {
    if (a.totalCost !== b.totalCost) return a.totalCost - b.totalCost;
    const aStops = a.stops ?? 99;
    const bStops = b.stops ?? 99;
    if (aStops !== bStops) return aStops - bStops;
    const aDur = a.durationMinutes ?? Number.MAX_SAFE_INTEGER;
    const bDur = b.durationMinutes ?? Number.MAX_SAFE_INTEGER;
    if (aDur !== bDur) return aDur - bDur;
    const aRat = a.rating ?? 0;
    const bRat = b.rating ?? 0;
    if (bRat !== aRat) return bRat - aRat;
    return a.id.localeCompare(b.id);
  };

  valid.sort(sortCheapest);
  const ranked: RankedTravelOption[] = valid.map((o, idx) => ({ ...o, rank: idx + 1 }));

  const byCategory: Record<TravelCategory, RankedTravelOption[]> = {
    flight: [],
    hotel: [],
    local_transport: [],
  };
  for (const cat of ["flight", "hotel", "local_transport"] as const) {
    byCategory[cat] = ranked
      .filter((o) => o.category === cat)
      .map((o, idx) => ({ ...o, rank: idx + 1 }));
  }

  const cheapestFlight = byCategory.flight[0] ?? null;
  const cheapestHotel = byCategory.hotel[0] ?? null;
  const cheapestTransport = byCategory.local_transport[0] ?? null;
  const combinedMinor =
    (cheapestFlight ? toMinor(cheapestFlight.totalCost) : 0) +
    (cheapestHotel ? toMinor(cheapestHotel.totalCost) : 0) +
    (cheapestTransport ? toMinor(cheapestTransport.totalCost) : 0);

  return {
    enabled: true,
    currency,
    language: lang,
    totalTravelers,
    options: ranked,
    byCategory,
    cheapestItinerary: {
      flight: cheapestFlight,
      hotel: cheapestHotel,
      local_transport: cheapestTransport,
      combinedTotalCost: fromMinor(combinedMinor),
      currency,
      autoBookAllowed: false,
      requiresExplicitApproval: true,
    },
    filteredOut,
    autoBookRejected,
    disclosure: TRAVEL_DISCLOSURES[lang],
  };
}
