// مين شايف البرومبت القصير (ZAD_ONDEMAND_PROMPT): الفلاج على الإنتاج، أو لفة تقييم طلبته (eval_run بـ variant=short).
// الطلب التاني ماشي مع اللفة بس (AsyncLocalStorage، زي الحارة)، فطلب العملاء اللي جنبه في نفس الوقت مايتأثرش.
import { AsyncLocalStorage } from "node:async_hooks";

const short = new AsyncLocalStorage<boolean>();

export const onDemandPrompt = (): boolean => short.getStore() === true || Deno.env.get("ZAD_ONDEMAND_PROMPT") === "1";

/** كل اللي جوه [fn] بيشوف البرومبت القصير. بيتنادى من eval_run بس. */
export const inShortPrompt = <T>(fn: () => T): T => short.run(true, fn);

/** مفتاح صف الليلة القصيرة في zad_eval_nights: نفس اليوم قبل ١٠٠ سنة. */
// zad_eval_verdict وقناة المالك بيعدّوا أي صف بتاريخ قريب كليلة تقييم (وnote مش فاضي = ليلة مش خضرا)،
// فالقياس القصير مابياخدش تاريخ اليوم.
export const shortNightDay = (today: string): string => `${Number(today.slice(0, 4)) - 100}${today.slice(4)}`;
