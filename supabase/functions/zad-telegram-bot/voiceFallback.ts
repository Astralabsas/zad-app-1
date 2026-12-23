// voiceFallback.ts — فويس تليجرام على سلسلة المزوّدين الواحدة (_shared/voiceChain.ts، خطة ١.١٦/١.١٧):
// Gemini ثم Azure، والمزود اللي كوتته خلصت بينام لحد ما تتجدد. لو الكل وقع النص هو اللي وصل.

import { type AzureSpeechConfig, requestAzureVoice } from "../_shared/azureVoice.ts";
import type { BudgetGuardResult } from "../_shared/budgetGuard.ts";
import { groqSaudiPcm } from "../_shared/groqVoice.ts";
import { type ChainStep, runVoiceChain, type VoiceBudgetGuard, type VoiceChainStore, worstStatus } from "../_shared/voiceChain.ts";
import { countryCode, voiceNameFor, type VoiceEmotion, type ZadVoiceGender } from "../_shared/zadVoice.ts";
import { cutSpokenTail, TELEGRAM_TAIL_CHECK } from "../_shared/ttsTail.ts";
import { synthesizeAlertPcm } from "./voiceAlert.ts";

export type VoiceVia = "gemini" | "azure" | "groq" | "none" | "not_entitled";

/** PCM 24kHz خام — نفس فورمات Gemini، فـpcmToMp3 بيشتغل على الاتنين من غير تعديل. */
export async function synthesizeVoiceWithFallback(
  text: string,
  geminiKeys: string[],
  azure: AzureSpeechConfig | null,
  fetcher: typeof fetch = fetch,
  style: { emotion?: VoiceEmotion; country?: string | null; voice?: ZadVoiceGender } = {},
  store: VoiceChainStore | null = null,
  groqKey: string | readonly string[] = "",
  budgetGuard: VoiceBudgetGuard | null = null,
): Promise<{ pcm: Uint8Array | null; via: VoiceVia }> {
  const steps: ChainStep<Uint8Array>[] = [];
  if (geminiKeys.length) {
    steps.push({
      id: "gemini_paid",
      run: async () => {
        const statuses: number[] = [];
        const pcm = await synthesizeAlertPcm(text, geminiKeys, fetcher, style, statuses);
        return pcm ? { ok: true, value: pcm } : { ok: false, status: worstStatus(statuses) };
      },
    });
  }
  const groqKeys = [groqKey].flat().filter(Boolean);
  if (groqKeys.length) {
    // Orpheus is generative too, so it can talk past the text: same listening check as Gemini.
    // Azure reads exactly its SSML, so it has no tail to cut.
    const groq: ChainStep<Uint8Array> = {
      id: "groq_saudi",
      run: async () => {
        let res = await groqSaudiPcm(text, style.voice ?? "female", groqKeys[0], fetcher);
        for (const key of groqKeys.slice(1)) {
          if (res.ok || ![401, 403, 429].includes(res.status ?? 0)) break;
          res = await groqSaudiPcm(text, style.voice ?? "female", key, fetcher);
        }
        if (!res.ok) return res;
        return { ok: true, value: await cutSpokenTail(new Uint8Array(res.value), text, undefined, fetcher, undefined, TELEGRAM_TAIL_CHECK) };
      },
    };
    countryCode(style.country) === "SA" ? steps.unshift(groq) : steps.push(groq);
  }
  if (azure) {
    steps.push({
      id: "azure",
      run: async () => {
        const res = await requestAzureVoice(
          { text, voiceId: voiceNameFor(style.voice ?? "female"), country: style.country },
          azure,
          fetcher,
        );
        if (!res.ok) {
          console.error(`[voiceAlert] Azure fallback failed: ${res.status}`);
          await res.body?.cancel();
          return { ok: false, status: res.status, retryAfterSec: Number(res.headers.get("Retry-After")) || undefined };
        }
        const pcm = new Uint8Array(await res.arrayBuffer());
        return pcm.byteLength > 0 ? { ok: true, value: pcm } : { ok: false, status: null };
      },
    });
  }
  // عميل مجاني من غير رصيد إعلان: منع مقصود مش عطل، فمايوصلش للمالك كتحذير. سقف الميزانية لسه بيتحسب عطل.
  let needsAd = false;
  const guard = budgetGuard && { ...budgetGuard, onDenied: (id: string, r: BudgetGuardResult) => { needsAd = r.reason === "rewarded_ad_required"; budgetGuard.onDenied?.(id, r); } };
  const hit = await runVoiceChain(steps, store, Date.now, guard);
  if (!hit && needsAd && steps.length === 1) return { pcm: null, via: "not_entitled" };
  return hit ? { pcm: hit.value, via: hit.id === "azure" ? "azure" : hit.id === "groq_saudi" ? "groq" : "gemini" } : { pcm: null, via: "none" };
}
