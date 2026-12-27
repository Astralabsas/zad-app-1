export type Place = { city: string; country: string }; // country = ISO-2, e.g. "EG", "SA"

export type CityState = {
  status: "home" | "domestic_trip" | "abroad" | "unknown";
  changed: boolean;
  line: string | null;
};

function normalize(str: string): string {
  // trim, lowercase, remove leading Arabic definite article "ال"
  const trimmed = str.trim().toLowerCase();
  if (trimmed.startsWith("ال")) {
    return trimmed.slice(2);
  }
  return trimmed;
}

/**
 * Determines the city context.
 *
 * @param home The user's home place (or null)
 * @param now The current place (or null)
 * @param previous The previous status (or null)
 * @returns CityState describing the situation
 */
export function cityContext(
  home: Place | null,
  now: Place | null,
  previous: CityState["status"] | null,
): CityState {
  // unknown if any place missing
  if (!home || !now) {
    const status: CityState["status"] = "unknown";
    const changed = previous !== null && previous !== status;
    return { status, changed, line: null };
  }

  const homeCity = normalize(home.city);
  const nowCity = normalize(now.city);
  const homeCountry = home.country.trim().toUpperCase();
  const nowCountry = now.country.trim().toUpperCase();

  let status: CityState["status"];
  if (homeCountry === nowCountry) {
    if (homeCity === nowCity) {
      status = "home";
    } else {
      status = "domestic_trip";
    }
  } else {
    status = "abroad";
  }

  const changed = previous !== null && previous !== status;

  let line: string | null = null;
  if (changed) {
    switch (status) {
      case "home":
        line = "حمد لله على السلامة.";
        break;
      case "domestic_trip":
        line = `أهلاً بيك في ${now.city}. أظبط لك مواعيد الصلاة والمشاوير على المدينة دي؟`;
        break;
      case "abroad":
        line = `أهلاً بيك في ${now.city}. تحب أجهز لك شنطة الأدوية والفرق في الوقت؟`;
        break;
    }
  }

  return { status, changed, line };
}
