import type { TripPurpose } from "./tripPurpose.ts";

export function tripPurposeLine(purpose: TripPurpose, city: string): string | null {
  const trimmedCity = city.trim();
  if (!trimmedCity) return null;
  if (purpose === "home" || purpose === "unknown") return null;

  switch (purpose) {
    case "pilgrimage_hajj":
      return `أهلاً بيك في ${trimmedCity}. لو جاي تحج، أمشي معاك في المناسك خطوة بخطوة؟`;
    case "pilgrimage_umrah":
      return `أهلاً بيك في ${trimmedCity}. لو جاي عمرة، أمشي معاك في المناسك خطوة بخطوة؟`;
    case "worship_visit":
      return `أهلاً بيك في ${trimmedCity}. أجيب لك مواعيد الصلاة وأماكن الزيارة؟`;
    case "leisure":
      return `أهلاً بيك في ${trimmedCity}. لو جاي فسحة، أقترح لك أماكن أكل وخروج؟`;
    default:
      return null;
  }
}
