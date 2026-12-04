// receiptBankMatch.ts — صورة فاتورة في تليجرام تتربط بإشعار البنك بتاعها (P2.10b، E22).
//
// القرار بقى في السيرفر: الـRPC zad_receipt_bank_candidates_service (نفس قاعدة التطبيق، لحد ٣ أيام قبلها، ±٢٪، تحويل
// وسحب كاش وفاتورة كاش داخلين) بيرجّع المرشحين، والبوت بس بيحوّلهم لسؤال زراير. مفيش قاعدة مطابقة هنا (كانت
// منسوخة من bank_twin.dart وماكانتش بتشوف التحويل ولا الفاتورة الكاش). الدوال هنا نقية عشان تتختبر من غير بوت.

export interface BankMatch {
  kind: "transaction" | "proposal";
  id: string;
  amount: number;
  merchant: string;
  at: Date;
  /** expense | transfer | income... زي ما السيرفر قالها (للاقتراح: txn_kind بتاعه). */
  txnKind: string;
  /** link | treat_as_withdrawal | separate: اقتراح السيرفر. */
  suggested: "link" | "treat_as_withdrawal" | "separate";
}

/** رد الـRPC (مصفوفة JSON) ← مرشحين مرتبين زي ما السيرفر رتّبهم. أي صف مش مفهوم بيتشال. */
export function parseBankCandidates(data: unknown): BankMatch[] {
  if (!Array.isArray(data)) return [];
  const out: BankMatch[] = [];
  for (const raw of data) {
    if (!raw || typeof raw !== "object") continue;
    const r = raw as Record<string, unknown>;
    const kind = r.kind === "proposal" ? "proposal" : r.kind === "transaction" ? "transaction" : null;
    const amount = Number(r.amount);
    const at = new Date(String(r.at));
    if (!kind || typeof r.id !== "string" || !Number.isFinite(amount) || Number.isNaN(at.getTime())) continue;
    const suggested = r.suggested === "treat_as_withdrawal" || r.suggested === "separate" ? r.suggested : "link";
    out.push({ kind, id: r.id, amount, merchant: String(r.merchant ?? ""), at, txnKind: String(r.txn_kind ?? "expense"), suggested });
  }
  return out;
}

/**
 * المرشح اللي البوت يسأل عليه: أول واحد السيرفر اقترح فيه «اربط». البوت مافيهوش سؤال «دفعتها كاش»، فسحب الكاش
 * (treat_as_withdrawal) معناه إن الفاتورة عملية لوحدها ومايتربطش بيه.
 */
export function pickLinkCandidate(candidates: BankMatch[]): BankMatch | null {
  return candidates.find((c) => c.suggested === "link") ?? null;
}

/** uuid (٣٦ حرف) ← ٢٢ حرف base64url، عشان callback_data ياخد اتنين uuid تحت حد تليجرام (٦٤ بايت). */
export function packUuid(uuid: string): string {
  const hex = uuid.replace(/-/g, "");
  const bytes = Uint8Array.from(hex.match(/../g)!.map((h) => parseInt(h, 16)));
  return btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export function unpackUuid(packed: string): string | null {
  if (!/^[A-Za-z0-9_-]{22}$/.test(packed)) return null;
  const bin = atob(packed.replace(/-/g, "+").replace(/_/g, "/") + "==");
  const hex = Array.from(bin, (c) => c.charCodeAt(0).toString(16).padStart(2, "0")).join("");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

/** "pk:<pending>:<p|t><target>" = اربطها بإشعار/عملية، "ps:<pending>" = سجّلها لوحدها. */
export function linkKeyboard(pendingId: string, match: BankMatch) {
  return [[
    { text: "اربطها (من غير خصم تاني)", callback_data: `pk:${packUuid(pendingId)}:${match.kind === "proposal" ? "p" : "t"}${packUuid(match.id)}` },
    { text: "سجّلها لوحدها", callback_data: `ps:${pendingId}` },
  ], [{ text: "لأ", callback_data: `c:${pendingId}` }]];
}

export function parseLinkCallback(data: string): { pendingId: string; targetKind: "proposal" | "transaction"; targetId: string } | null {
  const m = /^pk:([A-Za-z0-9_-]{22}):([pt])([A-Za-z0-9_-]{22})$/.exec(data);
  if (!m) return null;
  const pendingId = unpackUuid(m[1]);
  const targetId = unpackUuid(m[3]);
  if (!pendingId || !targetId) return null;
  return { pendingId, targetKind: m[2] === "p" ? "proposal" : "transaction", targetId };
}

export function parseSeparateCallback(data: string): string | null {
  const m = /^ps:([0-9a-fA-F-]{36})$/.exec(data);
  return m ? m[1] : null;
}

export function linkQuestion(match: BankMatch, amountText: string, now: Date = new Date()): string {
  // خصم أقدم من يوم (السيرفر بيدوّر لحد ٣ أيام): السؤال بيقول يوم كام.
  const day = now.getTime() - match.at.getTime() > 86_400_000 ? ` يوم ${match.at.getUTCDate()}/${match.at.getUTCMonth() + 1}` : "";
  return `لقيت إشعار فيزا${day} بـ ${amountText} من ${match.merchant}. أربط الفاتورة بيه من غير خصم تاني؟`;
}
