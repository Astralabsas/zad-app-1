export type Place = { city: string; country: string };
export type CityState = {
  status: "home" | "domestic_trip" | "abroad" | "unknown";
  changed: boolean;
  line: string | null;
};

export function normalizeCity(city: string): string {
  let c = String(city ?? "")
    .trim()
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670]/g, "")
    .replace(/[أإآ]/g, "ا")
    .replace(/ة/g, "ه")
    .replace(/ى/g, "ي")
    .replace(/\s+/g, " ");
  if (c.startsWith("ال")) {
    c = c.slice(2);
  }
  return c.trim();
}

function normalizeCountry(country: string): string {
  return String(country ?? "").trim().toLowerCase();
}

/**
 * 4.19: Classifies the user's current city context relative to home without storing GPS coordinates.
 * Emits a gentle Arabic prompt only when transitioning between states.
 */
export function cityContext(
  home: Place | null,
  now: Place | null,
  previous: CityState["status"] | null,
): CityState {
  let status: CityState["status"];

  const homeCity = home ? normalizeCity(home.city) : "";
  const nowCity = now ? normalizeCity(now.city) : "";
  const homeCountry = home ? normalizeCountry(home.country) : "";
  const nowCountry = now ? normalizeCountry(now.country) : "";

  if (!home || !now || !homeCity || !nowCity || !homeCountry || !nowCountry) {
    status = "unknown";
  } else if (homeCity === nowCity && homeCountry === nowCountry) {
    status = "home";
  } else if (homeCountry === nowCountry) {
    status = "domestic_trip";
  } else {
    status = "abroad";
  }

  const changed = previous !== null && previous !== status;

  let line: string | null = null;
  if (changed) {
    const displayCity = now ? String(now.city ?? "").trim() : "";
    if (status === "home") {
      line = "حمد لله على السلامة.";
    } else if (status === "domestic_trip" && displayCity) {
      line = `أهلاً بيك في ${displayCity}. أظبط لك مواعيد الصلاة والمشاوير على المدينة دي؟`;
    } else if (status === "abroad" && displayCity) {
      line = `أهلاً بيك في ${displayCity}. تحب أجهز لك شنطة الأدوية والفرق في الوقت؟`;
    }
  }

  return { status, changed, line };
}
