// مفتاح التكرار للخصم (zad_charge_once، 20261206200000): نفس الطلب = نفس المفتاح = خصم واحد.
// البصمة جزء من المفتاح دايماً، عشان معرف واحد من العميل مايتعادش لطلبات مختلفة ببلاش.

export async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

/** المسح والصوت: المحتوى نفسه (الصورة/الملف/التسجيل) هو المفتاح، فيشتغل مع أي نسخة تطبيق. */
export async function scanRequestKey(action: string, payload: unknown): Promise<string> {
  return `${action}:${await sha256Hex(JSON.stringify(payload ?? null))}`;
}

const CLIENT_ID = /^[A-Za-z0-9_:-]{8,80}$/;

/** الشات: معرف الرسالة من التطبيق أو تليجرام (ثابت مع الإعادة) + بصمة نصها. من غير معرف صالح مفيش مفتاح (السلوك القديم). */
export async function chatRequestKey(requestId: unknown, message: string): Promise<string | null> {
  if (typeof requestId !== "string" || !CLIENT_ID.test(requestId)) return null;
  return `chat:${requestId}:${await sha256Hex(message)}`;
}
