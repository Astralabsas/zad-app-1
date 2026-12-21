export function askOwnerText(fromAlias: string, domainLabel: string, question: string): string {
  const alias = fromAlias.trim() || "حد من العيلة";
  let q = question.trim();
  if (q.length > 140) {
    q = q.substring(0, 140) + "…";
  }
  return `${alias} سأل عن ${domainLabel}: «${q}». أرد عليه باللي أعرفه؟`;
}

export function relayAnswerText(toAlias: string, answer: string): string {
  const alias = toAlias.trim() || "حد من العيلة";
  return `عقل ${alias} رد: ${answer.trim()}`;
}

export function declinedText(toAlias: string): string {
  const alias = toAlias.trim() || "حد من العيلة";
  return `${alias} مش عايز يشارك ده دلوقتي.`;
}
