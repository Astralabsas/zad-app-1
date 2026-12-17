// cleanOutput.ts — strips raw Markdown markers from plain-text Telegram messages
// when no `parse_mode` is set, so users never see literal `**`, `__`, `~~`,
// backticks, `# ` headings, or `[label](url)` syntax.

/**
 * Strips raw Markdown formatting while preserving URLs, emojis, currency/numbers,
 * and arithmetic expressions such as `2 * 3`.
 */
export function stripRawMarkdown(text: string): string {
  if (!text) return text;

  let out = text
    // Unwrap fenced code blocks while preserving inner content.
    .replace(/```[^\n`]*\n([\s\S]*?)```/g, "$1")
    .replace(/```([\s\S]*?)```/g, "$1");

  // Convert Markdown links before URL protection so both label and URL stay clean.
  out = out.replace(
    /\[([^\]\n]+)\]\((https?:\/\/[^)\s\n]+)\)/g,
    (_m, rawLabel: string, url: string) => {
      const label = rawLabel.trim();
      if (!label || label === url || label.includes(url)) return url;
      return `${label} (${url})`;
    },
  );

  // Stash bare URLs so markers inside query strings or paths (__ / ** / ~) are untouched.
  const urls: string[] = [];
  out = out.replace(/https?:\/\/[^\s)\]<>\u0000]+/g, (url) => {
    const token = `\u0000ZURL${urls.length}\u0000`;
    urls.push(url);
    return token;
  });

  // Inline code: `code` -> code
  out = out.replace(/`([^`\n]+)`/g, "$1");

  // Bold: **text** -> text (non-greedy within a line)
  out = out.replace(/\*\*([^\n]+?)\*\*/g, "$1");

  // Underline: __text__ -> text (avoid word-internal underscores)
  out = out.replace(/(?<![A-Za-z0-9_])__([^\n]+?)__(?![A-Za-z0-9_])/g, "$1");

  // Strikethrough: ~~text~~ -> text
  out = out.replace(/~~([^\n]+?)~~/g, "$1");

  // Single-star italics: *text* -> text (preserve `2 * 3` and `* item` bullets)
  out = out.replace(/(?<![\w*])\*([^\s*\n](?:[^\n*]*[^\s*\n])?)\*(?![\w*])/g, "$1");

  // Leading Markdown headings: ### Title -> Title
  out = out.replace(/^[ \t]*#{1,6}[ \t]+/gm, "");

  // Stray unpaired ** markers
  out = out.replace(/\*\*/g, "");

  // Restore stashed URLs
  out = out.replace(/\u0000ZURL(\d+)\u0000/g, (_m, idx: string) => urls[Number(idx)] ?? "");

  return out;
}
