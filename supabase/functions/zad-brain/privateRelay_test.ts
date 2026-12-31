import { assertEquals } from "jsr:@std/assert@1";
import { intentToolHints, mayRelay, mayRemind } from "./specialists.ts";

const offered = (said: string) => mayRelay(said, "", "سارة، بابا، ماما") || mayRemind(said) || intentToolHints(said).includes("relay_to_partner");

Deno.test("telling Zad not to tell anyone is never an order to send", () => {
  for (const said of [
    "زاد خل الكلام بيني وبينك ولا تقول لأحد في البيت، باچر ما أقدر أودي يدتي المستوصف، عندي موعد خاص",
    "ما تقول لأحد إني بعت السيارة",
    "أوعى تقول لبابا إني صرفت ٥٠٠",
    "بلاش تقول لحد",
    "ماتقولش لماما إني اتأخرت",
    "لا تخبر سارة إني جاي",
    "ماتبلغش بابا بالموضوع",
    "I failed my exam, don't tell anyone at home",
    "I am late, don’t tell Dad",
    "kimseye söyleme, sınavdan kaldım",
  ]) assertEquals(offered(said), false, said);
});

Deno.test("an order to one person still goes out beside a forbidden one", () => {
  for (const said of [
    "ماتقولش لبابا، قول لماما بس إني هتأخر",
    "لا تقول لأحد السبب، بس قول لماما إني ما أقدر أوديها",
    "قول لماما إني هتأخر وماتقولهاش السبب",
    "ما تنساش تقول لماما إني جاي",
    "ابعت لسارة تجيب عيش",
    "Don't tell Dad, but tell Mom I will be late",
    "anneme söyle geç kalacağım",
  ]) assertEquals(offered(said), true, said);
});
