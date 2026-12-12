// إيصال وبعده منحة، لمكافأة اتأكد توقيعها (index.ts). transaction_id فريد من AdMob لكل
// مكافأة، والإدراج المشروط هو حارس التكرار: نفس الـcallback بيتبعت أكتر من مرة عن قصد لو
// ردّنا اتأخر.

import type { RewardKind } from "./verify.ts";

export interface Reward {
  txId: string;
  userId: string;
  /** النوع اللي خلص؛ null = السلّم القديم. */
  kind: RewardKind | null;
  adUnit: string | null;
  rewardAmount: number | null;
}

export async function redeemReward(
  // deno-lint-ignore no-explicit-any
  sb: any,
  r: Reward,
): Promise<{ status: number; body: string }> {
  const { error: dupErr } = await sb.from("zad_ad_ssv_receipts").insert({
    transaction_id: r.txId, user_id: r.userId, ad_unit: r.adUnit, reward_amount: r.rewardAmount,
  });
  if (dupErr) {
    // 23505 = unique_violation ⇒ اتمنحت قبل كده. رد 200 عشان AdMob ما تعيدش.
    if ((dupErr as { code?: string }).code === "23505") return { status: 200, body: "duplicate" };
    console.error("ssv receipt insert failed:", dupErr);
    return { status: 500, body: "receipt failed" };
  }

  // p_kind بيتبعت بس لو فيه نوع، فالنداء القديم زي ما هو.
  const { data, error } = await sb.rpc(
    "zad_ad_reward_grant",
    r.kind ? { p_user: r.userId, p_kind: r.kind } : { p_user: r.userId },
  );
  if (error) {
    // الإيصال اتكتب قبل المنح؛ لو فضل، إعادة AdMob هتترفض «duplicate» والعميل يخسر مكافأة
    // اتفرج عليها. نشيله عشان الإعادة تمنح. (فشل الشيل نفسه بيتسجل — ساعتها بس بتضيع.)
    console.error("zad_ad_reward_grant failed, releasing the receipt so AdMob's retry grants:", error);
    const { error: relErr } = await sb.from("zad_ad_ssv_receipts").delete().eq("transaction_id", r.txId);
    if (relErr) console.error("ssv receipt release failed — this reward is lost:", r.txId, relErr);
    return { status: 500, body: "grant failed" };
  }
  const grant = data as { granted?: boolean; reason?: string } | null;
  if (grant?.granted === false && grant.reason === "too_fast") {
    console.log("admob-ssv skipped (already granted recently):", r.txId);
    return { status: 200, body: "duplicate" };
  }
  console.log("admob-ssv granted:", r.txId, JSON.stringify(data));
  return { status: 200, body: "ok" };
}
