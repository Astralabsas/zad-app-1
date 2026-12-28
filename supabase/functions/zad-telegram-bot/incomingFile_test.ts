import { assertEquals } from "jsr:@std/assert@1";
import {
  MAX_IMAGE_FILE_BYTES,
  PDF_IN_APP,
  SEND_AS_PHOTO,
  UNREADABLE_KIND,
  pictureOf,
  unsupportedKindReply,
} from "./incomingFile.ts";

Deno.test("pictureOf: photo returns largest size as image/jpeg", () => {
  assertEquals(
    pictureOf({ photo: [{ file_id: "small" }, { file_id: "med" }, { file_id: "large" }] }),
    { fileId: "large", mime: "image/jpeg" },
  );
});

Deno.test("pictureOf: png, webp, and jpg documents within 10 MB are accepted", () => {
  assertEquals(
    pictureOf({ document: { file_id: "p1", mime_type: "image/png", file_size: 2048 } }),
    { fileId: "p1", mime: "image/png" },
  );
  assertEquals(
    pictureOf({ document: { file_id: "w1", mime_type: "image/webp" } }),
    { fileId: "w1", mime: "image/webp" },
  );
  assertEquals(
    pictureOf({ document: { file_id: "j1", mime_type: "image/jpeg", file_size: MAX_IMAGE_FILE_BYTES } }),
    { fileId: "j1", mime: "image/jpeg" },
  );
});

Deno.test("pictureOf: jpg file over 10 MB, pdf, and missing file return null", () => {
  assertEquals(
    pictureOf({ document: { file_id: "big", mime_type: "image/jpeg", file_size: MAX_IMAGE_FILE_BYTES + 1 } }),
    null,
  );
  assertEquals(
    pictureOf({ document: { file_id: "pdf1", mime_type: "application/pdf", file_size: 5000 } }),
    null,
  );
  assertEquals(pictureOf({}), null);
  assertEquals(pictureOf(null), null);
});

Deno.test("unsupportedKindReply: pdf gets PDF_IN_APP", () => {
  assertEquals(
    unsupportedKindReply({ document: { file_id: "pdf1", mime_type: "application/pdf" } }),
    PDF_IN_APP,
  );
  assertEquals(
    unsupportedKindReply({ document: { file_id: "pdf2", file_name: "bank_statement.PDF" } }),
    PDF_IN_APP,
  );
});

Deno.test("unsupportedKindReply: other documents, video, video_note, audio, contact get UNREADABLE_KIND", () => {
  assertEquals(
    unsupportedKindReply({ document: { file_id: "z1", mime_type: "application/zip" } }),
    UNREADABLE_KIND,
  );
  // A picture he can still send the usual way.
  assertEquals(
    unsupportedKindReply({ document: { file_id: "big", mime_type: "image/jpeg", file_size: MAX_IMAGE_FILE_BYTES + 1 } }),
    SEND_AS_PHOTO,
  );
  assertEquals(unsupportedKindReply({ document: { file_id: "h1", mime_type: "image/heic" } }), SEND_AS_PHOTO);
  assertEquals(unsupportedKindReply({ video: { file_id: "v1" } }), UNREADABLE_KIND);
  assertEquals(unsupportedKindReply({ video_note: { file_id: "vn1" } }), UNREADABLE_KIND);
  assertEquals(unsupportedKindReply({ audio: { file_id: "a1" } }), UNREADABLE_KIND);
  assertEquals(unsupportedKindReply({ contact: { phone_number: "010" } }), UNREADABLE_KIND);
});

Deno.test("unsupportedKindReply: stickers, animations, and valid pictures stay silent", () => {
  assertEquals(unsupportedKindReply({ sticker: { file_id: "s1" } }), null);
  assertEquals(unsupportedKindReply({ animation: { file_id: "an1" } }), null);
  // Telegram sets both animation and document on GIFs; must stay silent.
  assertEquals(
    unsupportedKindReply({ animation: { file_id: "an2" }, document: { file_id: "an2", mime_type: "video/mp4" } }),
    null,
  );
  assertEquals(unsupportedKindReply({ photo: [{ file_id: "ph1" }] }), null);
  assertEquals(
    unsupportedKindReply({ document: { file_id: "p1", mime_type: "image/png", file_size: 1024 } }),
    null,
  );
  assertEquals(unsupportedKindReply({}), null);
});
