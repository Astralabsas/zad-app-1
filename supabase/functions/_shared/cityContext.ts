export type Place = { city: string; country: string };
export type CityState = { status: "home" | "domestic_trip" | "abroad" | "unknown"; changed: boolean; line: string | null };

function normalizeCity(city: string): string {
  let c = city.trim().toLowerCase();
  if (c.startsWith("ال")) {
    c = c.slice(2);
  }
  return c;
}

function normalizeCountry(country: string): string {
  return country.trim().toLowerCase();
}

export function cityContext(
  home: Place | null,
  now: Place | null,
  previous: CityState["status"] | null
): CityState {
  let status: CityState["status"];

  if (home === null || now === null) {
    status = "unknown";
  } else {
    const homeCity = normalizeCity(home.city);
    const nowCity = normalizeCity(now.city);
    const homeCountry = normalizeCountry(home.country);
    const nowCountry = normalizeCountry(now.country);

    if (homeCity === nowCity && homeCountry === nowCountry) {
      status = "home";
    } else if (homeCountry === nowCountry) {
      status = "domestic_trip";
    } else {
      status = "abroad";
    }
  }

  const changed = previous !== null && previous !== status;

  let line: string | null = null;
  if (changed) {
    if (status === "home") {
      line = "حمد لله على السلامة.";
    } else if (status === "domestic_trip") {
      line = `أهلاً بيك في ${now!.city}. أظبط لك مواعيد الصلاة والمشاوير على المدينة دي؟`;
    } else if (status === "abroad") {
      line = `أهلاً بيك في ${now!.city}. تحب أجهز لك شنطة الأدوية والفرق في الوقت؟`;
    }
    // unknown remains null
  }

  return { status, changed, line };
}
