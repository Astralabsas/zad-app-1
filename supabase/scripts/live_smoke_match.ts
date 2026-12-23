// Pure: does a chat reply state this amount? Arabic or Latin digits, with or without thousands separators.
export function mentionsAmount(reply: string, amount: number): boolean {
  const latin = reply
    .replace(/[٠-٩۰-۹]/g, (d) => String((d.charCodeAt(0) - (d <= "٩" ? 0x660 : 0x6f0))))
    .replace(/٫/g, ".")
    .replace(/(\d)[,٬\s\u00A0\u202F](?=\d{3}(?!\d))/g, "$1");
  return (latin.match(/\d+(\.\d+)?/g) ?? []).some((n) => Math.abs(Number(n) - amount) < 0.01);
}
