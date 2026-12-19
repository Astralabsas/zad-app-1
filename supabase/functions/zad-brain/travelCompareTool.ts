import {
  compareTravelOptions,
  travelCompareEnabled,
  type Env,
  type TravelCategory,
  type TravelOptionInput,
} from "../_shared/travelCompare.ts";

export function execCompareTravel(input: Record<string, unknown>, env?: Env): string {
  if (!travelCompareEnabled(env)) {
    return "مرفوض: مقارنة السفر مش متاحة دلوقتي.";
  }

  if (!input || typeof input !== "object" || !Array.isArray(input.options)) {
    return "مرفوض: محتاج عرضين على الأقل بأسعارهم.";
  }

  const rawOptions = input.options;
  if (rawOptions.length > 10) return "مرفوض: ١٠ عروض بالكتير في المرة.";
  if (rawOptions.length < 2) {
    return "مرفوض: محتاج عرضين على الأقل بأسعارهم.";
  }

  const validCategories = new Set<string>(["flight", "hotel", "local_transport"]);

  for (let i = 0; i < rawOptions.length; i++) {
    const n = i + 1;
    const opt = rawOptions[i];
    if (!opt || typeof opt !== "object") {
      return `مرفوض: العرض رقم ${n} ناقصه السعر أو الشركة أو النوع.`;
    }
    const o = opt as Record<string, unknown>;

    if (typeof o.category !== "string" || !validCategories.has(o.category)) {
      return `مرفوض: العرض رقم ${n} ناقصه السعر أو الشركة أو النوع.`;
    }

    if (typeof o.provider !== "string" || o.provider.trim() === "") {
      return `مرفوض: العرض رقم ${n} ناقصه السعر أو الشركة أو النوع.`;
    }

    if (typeof o.base_price !== "number" || !Number.isFinite(o.base_price) || o.base_price <= 0) {
      return `مرفوض: العرض رقم ${n} ناقصه السعر أو الشركة أو النوع.`;
    }

    if (o.taxes_and_fees !== undefined && o.taxes_and_fees !== null) {
      if (typeof o.taxes_and_fees !== "number" || !Number.isFinite(o.taxes_and_fees) || o.taxes_and_fees < 0) {
        return `مرفوض: العرض رقم ${n} ناقصه السعر أو الشركة أو النوع.`;
      }
    }

    if (o.extra_fees !== undefined && o.extra_fees !== null) {
      if (typeof o.extra_fees !== "number" || !Number.isFinite(o.extra_fees) || o.extra_fees < 0) {
        return `مرفوض: العرض رقم ${n} ناقصه السعر أو الشركة أو النوع.`;
      }
    }
  }

  const resolvedCurrencies: string[] = [];
  for (let i = 0; i < rawOptions.length; i++) {
    const o = rawOptions[i] as Record<string, unknown>;
    let c: string | null = null;
    if (typeof o.currency === "string" && o.currency.trim() !== "") {
      c = o.currency.trim();
    } else if (typeof input.currency === "string" && input.currency.trim() !== "") {
      c = input.currency.trim();
    }
    if (!c) {
      return "مرفوض: قولي العملة الأول.";
    }
    resolvedCurrencies.push(c);
  }

  const upperCurrencies = resolvedCurrencies.map((c) => c.toUpperCase());
  const uniqueCurrencies = new Set(upperCurrencies);
  if (uniqueCurrencies.size > 1) {
    return "مرفوض: العروض بعملات مختلفة. حوّلها لعملة واحدة الأول.";
  }
  const currency = upperCurrencies[0];

  const hasHotel = rawOptions.some((o) => (o as Record<string, unknown>).category === "hotel");
  if (hasHotel) {
    const nightsVal = input.nights;
    if (typeof nightsVal !== "number" || !Number.isInteger(nightsVal) || nightsVal < 1) {
      return "مرفوض: كام ليلة في الفندق؟";
    }
  }

  const adults = typeof input.adults === "number" && Number.isInteger(input.adults) && input.adults >= 1
    ? input.adults
    : 1;
  const children = typeof input.children === "number" && Number.isInteger(input.children) && input.children >= 0
    ? input.children
    : undefined;
  const infants = typeof input.infants === "number" && Number.isInteger(input.infants) && input.infants >= 0
    ? input.infants
    : undefined;
  const nights = typeof input.nights === "number" && Number.isInteger(input.nights) && input.nights >= 1
    ? input.nights
    : undefined;

  const formattedOptions: TravelOptionInput[] = rawOptions.map((opt, i) => {
    const o = opt as Record<string, unknown>;
    const providerStr = (o.provider as string).trim();
    const titleStr = typeof o.title === "string" && o.title.trim() !== "" ? o.title.trim() : providerStr;

    return {
      id: String(i + 1),
      category: o.category as TravelCategory,
      provider: providerStr,
      title: titleStr,
      currency,
      basePrice: o.base_price as number,
      taxesAndFees: typeof o.taxes_and_fees === "number" ? o.taxes_and_fees : undefined,
      extraFees: typeof o.extra_fees === "number" ? o.extra_fees : undefined,
      stops: typeof o.stops === "number" && Number.isFinite(o.stops) ? o.stops : undefined,
      freeCancellation: Boolean(o.free_cancellation),
      bookingUrl: typeof o.booking_url === "string" ? o.booking_url : null,
    };
  });

  const result = compareTravelOptions(
    formattedOptions,
    { adults, children, infants, nights, currency, language: "ar" },
    { flagEnabled: true },
  );

  const lines: string[] = [];
  const categoryOrder: TravelCategory[] = ["flight", "hotel", "local_transport"];
  const categoryHeadings: Record<TravelCategory, string> = {
    flight: "طيران:",
    hotel: "فنادق:",
    local_transport: "مواصلات:",
  };

  for (const cat of categoryOrder) {
    const optsInCat = result.byCategory[cat];
    if (!optsInCat || optsInCat.length === 0) continue;

    lines.push(categoryHeadings[cat]);
    for (let idx = 0; idx < optsInCat.length; idx++) {
      const opt = optsInCat[idx];
      const rank = idx + 1;
      const nameStr = opt.title !== opt.provider ? `${opt.provider} (${opt.title})` : opt.provider;
      const stopsStr = opt.stops && opt.stops > 0 ? ` (${opt.stops} توقف)` : "";
      const cancelStr = opt.freeCancellation ? " — إلغاء مجاني" : "";
      lines.push(`${rank}. ${nameStr} — ${opt.totalCost} ${currency} إجمالي${stopsStr}${cancelStr}`);
    }

    if (optsInCat.length >= 2) {
      const minCost = optsInCat[0].totalCost;
      const maxCost = optsInCat[optsInCat.length - 1].totalCost;
      const diff = Math.round((maxCost - minCost) * 100) / 100;
      lines.push(`الفرق بين الأرخص والأغلى: ${diff} ${currency}`);
    }
  }

  for (const item of result.filteredOut) {
    lines.push(`اتشال العرض رقم ${item.id}: ${item.reason}`);
  }

  if (result.options.some((o) => o.isAffiliate)) {
    lines.push(result.disclosure);
  }

  lines.push("الأسعار من اللي انت بعته، وزاد مابيحجزش لوحده.");

  return lines.join("\n");
}
