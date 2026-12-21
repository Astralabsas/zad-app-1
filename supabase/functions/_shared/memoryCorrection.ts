export type MemoryFix =
  | { action: "forget"; about: string }
  | { action: "correct"; about: string; now: string }
  | { action: "share"; about: string }
  | { action: "private"; about: string };

const normalize = (s: string) => s.replace(/[أإآ]/g, "ا");

function clean(s: string): string {
  let t = s.trim();
  while (t.length > 0 && /[.،!؟?]/.test(t[t.length - 1])) {
    t = t.slice(0, -1).trim();
  }
  return t;
}

export function parseMemoryCorrection(text: string): MemoryFix | null {
  text = clean(text.replace(/\s+/g, " "));
  if (!text) return null;

  const n = normalize(text);

  // forget: starts with "انسى" or "انسي" or "امسح" then optional "ان "
  if (n.startsWith("انسى") || n.startsWith("انسي") || n.startsWith("امسح")) {
    let aboutPart = text.slice(4).trim();
    if (/^ان( |$)/.test(normalize(aboutPart))) aboutPart = aboutPart.slice(2).trim();
    const about = clean(aboutPart);
    return about ? { action: "forget", about } : null;
  }

  // correct: contains "مش صح" and then "الصح"
  if (n.includes("مش صح")) {
    const sahIdx = n.indexOf("الصح");
    const startIdx = n.indexOf("مش صح") + 5;
    if (sahIdx !== -1) {
      let aboutPart = text.slice(startIdx, sahIdx).trim();
      let nowPart = text.slice(sahIdx + 4).trim();

      // Strip separators: "،" "," or " و"
      if (aboutPart.endsWith("،") || aboutPart.endsWith(",")) {
        aboutPart = aboutPart.slice(0, -1).trim();
      } else if (aboutPart.endsWith(" و")) {
        aboutPart = aboutPart.slice(0, -2).trim();
      }

      if (normalize(aboutPart).startsWith("ان ")) aboutPart = aboutPart.slice(3).trim();
      if (normalize(nowPart).startsWith("ان ")) nowPart = nowPart.slice(3).trim();

      const about = clean(aboutPart);
      const now = clean(nowPart);
      return about && now ? { action: "correct", about, now } : null;
    } else {
      // fallback to forget
      let aboutPart = text.slice(startIdx).trim();
      if (normalize(aboutPart).startsWith("ان ")) aboutPart = aboutPart.slice(3).trim();
      const about = clean(aboutPart);
      return about ? { action: "forget", about } : null;
    }
  }

  // share: starts with "شارك" ... "مع العيلة" or "مع البيت"
  if (n.startsWith("شارك")) {
    let aboutPart = "";
    if (n.startsWith("شارك مع العيلة") || n.startsWith("شارك مع البيت")) {
      const len = (n.startsWith("شارك مع العيلة") ? "شارك مع العيلة" : "شارك مع البيت").length;
      aboutPart = text.slice(len).trim();
    } else if (n.endsWith("مع العيلة") || n.endsWith("مع البيت")) {
      const len = (n.endsWith("مع العيلة") ? "مع العيلة" : "مع البيت").length;
      aboutPart = text.slice(5, text.length - len).trim();
    }

    if (aboutPart) {
      if (normalize(aboutPart).startsWith("ان ")) aboutPart = aboutPart.slice(3).trim();
      const about = clean(aboutPart);
      if (about) return { action: "share", about };
    }
  }

  // private: "خلي X ليا بس" or "خلي X سر"
  if (n.startsWith("خلي") || n.startsWith("خلّي")) {
    let aboutPart = "";
    const startLen = text.startsWith("خلّي") ? 4 : 3;
    if (n.endsWith("ليا بس")) {
      aboutPart = text.slice(startLen, text.length - 6).trim();
    } else if (n.endsWith("سر")) {
      aboutPart = text.slice(startLen, text.length - 2).trim();
    }

    if (aboutPart) {
      if (normalize(aboutPart).startsWith("ان ")) aboutPart = aboutPart.slice(3).trim();
      const about = clean(aboutPart);
      if (about) return { action: "private", about };
    }
  }

  return null;
}
