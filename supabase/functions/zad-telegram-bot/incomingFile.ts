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
