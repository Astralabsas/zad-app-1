// البوت بيتكلم مع العميل في الشات الخاص بس (قرار المالك): id الشات الخاص في تليجرام موجب، والجروب
// والسوبرجروب والقناة سالب. شات الأدمن (ZAD_ADMIN_CHAT_ID) ممكن يكون جروب، وعمره ما بيتعامل كشات عميل.
export function isPrivateChatId(chatId: unknown): boolean {
  return Number(chatId) > 0;
}

/** `ZAD_ADMIN_CHAT_ID` — the secret chat (a group or channel the bot is in, or the owner's own) that
 * system health alerts go to, never a customer's chat (2026-10-10: «العقل ساكت» reached the owner's
 * own customer chat because alerts went to each admin's Telegram binding). A group's id is
 * negative. Anything that is not a whole number = no admin chat. */
export function adminChatId(raw: string | undefined | null): number | null {
  const trimmed = (raw ?? "").trim();
  if (!/^-?\d{1,20}$/.test(trimmed)) return null;
  const id = Number(trimmed);
  return Number.isSafeInteger(id) && id !== 0 ? id : null;
}

/** شات ينفع يتبعت له كلام عميل أو يتربط بحساب: خاص، ومش شات الأدمن. */
export function isCustomerChatId(chatId: unknown, adminRaw = Deno.env.get("ZAD_ADMIN_CHAT_ID")): boolean {
  return isPrivateChatId(chatId) && Number(chatId) !== adminChatId(adminRaw);
}
