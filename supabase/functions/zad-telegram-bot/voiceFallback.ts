// voiceFallback.ts — فويس تليجرام: Gemini الأول، وAzure لو مسبح Gemini كله وقع (خطة ١.١٦).
// الفويس نوت كان بيضيع بصمت. دلوقتي: Azure لو متظبط، ولو الاتنين وقعوا النص هو اللي وصل خلاص.

import { type AzureSpeechConfig, requestAzureVoice } from "../_shared/azureVoice.ts";
import { voiceNameFor, type VoiceEmotion, type ZadVoiceGender } from "../_shared/zadVoice.ts";
import { synthesizeAlertPcm } from "./voiceAlert.ts";

export type VoiceVia = "gemini" | "azure" | "none";

/** PCM 24kHz خام — نفس فورمات Gemini، فـpcmToMp3 بيشتغل على الاتنين من غير تعديل. */
export async function synthesizeVoiceWithFallback(
  text: string,
  geminiKeys: string[],
  azure: AzureSpeechConfig | null,
  fetcher: typeof fetch = fetch,
  style: { emotion?: VoiceEmotion; country?: string | null; voice?: ZadVoiceGender } = {},
): Promise<{ pcm: Uint8Array | null; via: VoiceVia }> {
  const gemini = await synthesizeAlertPcm(text, geminiKeys, fetcher, style);
  if (gemini) return { pcm: gemini, via: "gemini" };
  if (!azure) return { pcm: null, via: "none" };
  try {
    const res = await requestAzureVoice(
      { text, voiceId: voiceNameFor(style.voice ?? "female"), country: style.country },
      azure,
      fetcher,
    );
    if (!res.ok) {
      console.error(`[voiceAlert] Azure fallback failed: ${res.status}`);
      await res.body?.cancel();
      return { pcm: null, via: "none" };
    }
    const pcm = new Uint8Array(await res.arrayBuffer());
    return pcm.byteLength > 0 ? { pcm, via: "azure" } : { pcm: null, via: "none" };
  } catch (e) {
    console.error(`[voiceAlert] Azure fallback threw: ${(e as Error)?.name}`);
    return { pcm: null, via: "none" };
  }
}
