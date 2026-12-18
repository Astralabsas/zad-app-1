import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  compareTravelOptions,
  sanitizeBookingUrl,
  TRAVEL_COMPARE_FLAG,
  travelCompareEnabled,
  type TravelOptionInput,
} from "./travelCompare.ts";

const envOf = (map: Record<string, string>) => (name: string) => map[name];

const SAMPLE_OPTIONS: TravelOptionInput[] = [
  {
    id: "flt-cheap-direct",
    category: "flight",
    provider: "flynas",
    title: "RUH -> JED Direct",
    basePrice: 220,
    taxesAndFees: 45,
    extraFees: 35, // baggage
    infantFare: 80,
    stops: 0,
    durationMinutes: 105,
    freeCancellation: false,
    bookingUrl: "https://www.flynas.com/en/book?aff=zad",
    isAffiliate: true,
  },
  {
    id: "flt-2stops",
    category: "flight",
    provider: "OtherAir",
    title: "RUH -> DMM -> MED -> JED",
    basePrice: 150,
    taxesAndFees: 30,
    stops: 2,
    durationMinutes: 380,
    bookingUrl: "https://otherair.example.com/flight",
    isAffiliate: false,
  },
  {
    id: "flt-expensive",
    category: "flight",
    provider: "Saudia",
    title: "RUH -> JED Flex",
    basePrice: 410,
    taxesAndFees: 50,
    infantFare: 90,
    stops: 0,
    durationMinutes: 100,
    freeCancellation: true,
    bookingUrl: "https://www.saudia.com/book",
    isAffiliate: false,
  },
  {
    id: "htl-family",
    category: "hotel",
    provider: "Booking Partner",
    title: "Jeddah Family Suites",
    basePrice: 320, // per night per room
    taxesAndFees: 90,
    maxCapacity: 5, // fits whole family in 1 room
    rating: 4.5,
    freeCancellation: true,
    familyFriendly: true,
    bookingUrl: "https://www.booking.com/hotel/sa/jeddah-family.html?aid=zad",
    isAffiliate: true,
  },
  {
    id: "htl-adults-only",
    category: "hotel",
    provider: "Boutique",
    title: "Adults Only Loft",
    basePrice: 200,
    maxCapacity: 2,
    familyFriendly: false,
    bookingUrl: "https://boutique.example.com/loft",
    isAffiliate: false,
  },
  {
    id: "trn-van-childseat",
    category: "local_transport",
    provider: "Careem",
    title: "Family Van + Child Seat",
    basePrice: 140,
    extraFees: 20,
    priceBasis: "flat_trip",
    maxCapacity: 6,
    childSeatAvailable: true,
    bookingUrl: "https://www.careem.com/ride?ref=zad",
    isAffiliate: true,
  },
  {
    id: "trn-sedan-no-seat",
    category: "local_transport",
    provider: "Taxi",
    title: "Compact Sedan",
    basePrice: 80,
    priceBasis: "flat_trip",
    maxCapacity: 3,
    childSeatAvailable: false,
    bookingUrl: "https://taxi.example.com/book",
    isAffiliate: false,
  },
];

Deno.test("travelCompare: ZAD_TRAVEL_COMPARE flag is OFF by default", () => {
  assertEquals(travelCompareEnabled(envOf({})), false);
  assertEquals(travelCompareEnabled(envOf({ [TRAVEL_COMPARE_FLAG]: "1" })), true);
  assertEquals(travelCompareEnabled(envOf({ [TRAVEL_COMPARE_FLAG]: "true" })), true);
});

Deno.test("travelCompare: flag OFF returns empty comparison and preserves zero auto-booking disclosure", () => {
  const res = compareTravelOptions(
    SAMPLE_OPTIONS,
    { adults: 2, children: 2, nights: 3, language: "ar" },
    { env: envOf({}) },
  );
  assertEquals(res.enabled, false);
  assertEquals(res.options.length, 0);
  assertEquals(res.cheapestItinerary.autoBookAllowed, false);
  assertEquals(res.cheapestItinerary.requiresExplicitApproval, true);
  assertStringIncludes(res.disclosure, "موافقتك");
});

Deno.test("travelCompare: filters by family constraints, computes all-in costs, ranks cheapest, and forbids auto-booking", () => {
  const res = compareTravelOptions(
    SAMPLE_OPTIONS,
    {
      adults: 2,
      children: 1,
      infants: 1,
      nights: 3,
      maxStops: 1,
      requireFamilyFriendly: true,
      requireChildSeat: true,
      currency: "SAR",
      language: "en",
      autoBook: true, // must be rejected!
    },
    { env: envOf({ [TRAVEL_COMPARE_FLAG]: "1" }) },
  );

  assertEquals(res.enabled, true);
  assertEquals(res.totalTravelers, 4);
  assertEquals(res.autoBookRejected, true);

  // Filtered out: flt-2stops (too_many_stops), htl-adults-only (not_family_friendly), trn-sedan-no-seat (child_seat_unavailable)
  assertEquals(res.filteredOut.length, 3);

  // Cheapest flight: (220 + 45 + 35) * 3 paying + 80 * 1 infant = 980 SAR
  assertEquals(res.byCategory.flight.length, 2);
  assertEquals(res.byCategory.flight[0].id, "flt-cheap-direct");
  assertEquals(res.byCategory.flight[0].totalCost, 980);
  assertEquals(res.byCategory.flight[0].isAffiliate, true);
  assertEquals(res.byCategory.flight[0].autoBookAllowed, false);
  assertEquals(res.byCategory.flight[0].requiresExplicitApproval, true);
  assertStringIncludes(res.byCategory.flight[0].affiliateDisclosure ?? "", "Affiliate link");

  // Cheapest hotel: 320 * 3 nights * 1 room + 90 taxes = 1050 SAR
  assertEquals(res.byCategory.hotel.length, 1);
  assertEquals(res.byCategory.hotel[0].totalCost, 1050);

  // Cheapest local transport: 140 + 20 = 160 SAR
  assertEquals(res.byCategory.local_transport.length, 1);
  assertEquals(res.byCategory.local_transport[0].totalCost, 160);

  // Combined cheapest itinerary: 980 + 1050 + 160 = 2190 SAR
  assertEquals(res.cheapestItinerary.combinedTotalCost, 2190);
  assertEquals(res.cheapestItinerary.autoBookAllowed, false);
  assertEquals(res.cheapestItinerary.requiresExplicitApproval, true);
});

Deno.test("travelCompare: enforces maxTotalCost budget ceiling and sanitizes booking URLs", () => {
  assertEquals(sanitizeBookingUrl("javascript:alert(1)"), null);
  assertEquals(sanitizeBookingUrl("http://insecure.example.com"), null);
  assertEquals(sanitizeBookingUrl("https://www.shein.com/trip"), null);
  assertEquals(sanitizeBookingUrl("https://www.booking.com/hotel/sa/x"), "https://www.booking.com/hotel/sa/x");

  const res = compareTravelOptions(
    SAMPLE_OPTIONS,
    {
      adults: 2,
      nights: 3,
      maxTotalCost: 1000,
      currency: "SAR",
    },
    { env: envOf({ [TRAVEL_COMPARE_FLAG]: "1" }) },
  );

  // htl-family (1050 SAR) exceeds maxTotalCost=1000 and must be filtered out; htl-adults-only (600 SAR) fits
  assertEquals(res.byCategory.hotel.map((h) => h.id), ["htl-adults-only"]);
  assertEquals(
    res.filteredOut.some((f) => f.id === "htl-family" && f.reason === "over_budget"),
    true,
  );
});
