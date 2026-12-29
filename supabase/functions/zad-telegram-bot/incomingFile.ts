export const MAX_IMAGE_FILE_BYTES = 10 * 1024 * 1024;
const IMAGE_MIMES = new Set(["image/jpeg", "image/png", "image/webp"]);

export const UNREADABLE_KIND = "النوع ده لسه مابعرفش أفتحه هنا. اكتبهولي، أو ابعته فويس أو صورة.";
export const PDF_IN_APP = "ملف الـPDF بقراه من التطبيق: لو كشف حساب، افتح «كشف الحساب» واضغط «اختيار الكشف». وهنا ابعته صورة وأنا أقراه.";

/** A picture sent as a file that is too big, or of a kind the reader does not take (HEIC). */
export const SEND_AS_PHOTO = "الصورة دي مابعرفش أفتحها كملف. ابعتها كصورة عادية وأنا أقراها.";

export const PLACE_SAVED = "عرفت مكانك التقريبي. اسألني: «أشتري إيه ومنين وإيه الأرخص؟»، أو قولّي أدوّرلك على إيه قريب منك.";
/** The database never keeps a child's place (zad_users_no_minor_location). */
export const PLACE_OF_CHILD = "مكانك مابيتحفظش لأن حسابك حساب طفل.";
export const PLACE_FAILED = "معلش، مقدرتش أحفظ مكانك. ابعته تاني كمان شوية.";

export interface IncomingPicture {
  fileId: string;
  mime: string;
}

export interface FileMessageLike {
  photo?: ReadonlyArray<{ file_id: string }>;
  document?: { file_id?: string; mime_type?: string | null; file_size?: number | null; file_name?: string | null } | null;
  video?: unknown;
  video_note?: unknown;
  audio?: unknown;
  contact?: unknown;
  sticker?: unknown;
  animation?: unknown;
}

export function pictureOf(message: FileMessageLike | undefined | null): IncomingPicture | null {
  if (!message || message.animation) return null;
  if (Array.isArray(message.photo) && message.photo.length > 0) {
    const last = message.photo[message.photo.length - 1];
    if (last?.file_id) return { fileId: last.file_id, mime: "image/jpeg" };
  }
  const doc = message.document;
  if (doc?.file_id && doc.mime_type) {
    const mime = doc.mime_type.toLowerCase();
    if (IMAGE_MIMES.has(mime) && (doc.file_size == null || doc.file_size <= MAX_IMAGE_FILE_BYTES)) {
      return { fileId: doc.file_id, mime };
    }
  }
  return null;
}

export function unsupportedKindReply(message: FileMessageLike | undefined | null): string | null {
  if (!message || message.sticker || message.animation) return null;
  if (pictureOf(message)) return null;
  if (message.document) {
    const mime = (message.document.mime_type ?? "").toLowerCase();
    if (mime.startsWith("image/")) return SEND_AS_PHOTO;
    const name = (message.document.file_name ?? "").toLowerCase();
    return mime === "application/pdf" || name.endsWith(".pdf") ? PDF_IN_APP : UNREADABLE_KIND;
  }
  if (message.video || message.video_note || message.audio || message.contact) {
    return UNREADABLE_KIND;
  }
  return null;
}

/** Downloads a Telegram file via getFile -> file CDN; returns null on any error or empty payload. */
export async function downloadTelegramFile(
  botToken: string,
  fileId: string,
  fetcher: typeof fetch = fetch,
): Promise<ArrayBuffer | null> {
  try {
    const infoRes = await fetcher(
      `https://api.telegram.org/bot${botToken}/getFile?file_id=${encodeURIComponent(fileId)}`,
    );
    if (!infoRes.ok) {
      console.error("downloadTelegramFile: getFile HTTP", infoRes.status);
      return null;
    }
    const info = await infoRes.json();
    const filePath = info?.result?.file_path;
    if (typeof filePath !== "string" || !filePath) {
      console.error("downloadTelegramFile: getFile returned no file_path", JSON.stringify(info));
      return null;
    }
    const fileRes = await fetcher(`https://api.telegram.org/file/bot${botToken}/${filePath}`);
    if (!fileRes.ok) {
      console.error("downloadTelegramFile: file download HTTP", fileRes.status);
      return null;
    }
    const buf = await fileRes.arrayBuffer();
    if (buf.byteLength === 0) {
      console.error("downloadTelegramFile: empty file body");
      return null;
    }
    return buf;
  } catch (e) {
    console.error("downloadTelegramFile failed:", e);
    return null;
  }
}

/** Extracts replied-to text or photo caption from a Telegram message. */
export function repliedTextOf(
  msg: { reply_to_message?: { text?: string | null; caption?: string | null } | null } | null | undefined,
): string | null {
  return msg?.reply_to_message?.text ?? msg?.reply_to_message?.caption ?? null;
}

/** Acknowledges a callback query without letting an expired query ("query is too old") abort the action. */
export async function ackCallback(ctx: { answerCallbackQuery: () => Promise<unknown> }): Promise<boolean> {
  try {
    await ctx.answerCallbackQuery();
    return true;
  } catch (e) {
    console.warn("answerCallbackQuery ignored:", e instanceof Error ? e.message : String(e));
    return false;
  }
}

// deno-lint-ignore no-explicit-any
type ClaimSb = { from: (table: string) => any };

/** Atomically transitions one pending row to confirmed; returns "already" when 0 rows matched. */
export async function claimPendingRow(
  sb: ClaimSb,
  table: string,
  id: string,
): Promise<"claimed" | "already" | "error"> {
  const { data, error } = await sb.from(table)
    .update({ status: "confirmed" })
    .eq("id", id)
    .eq("status", "pending")
    .select("id");
  if (error) return "error";
  return Array.isArray(data) && data.length > 0 ? "claimed" : "already";
}
