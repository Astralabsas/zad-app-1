// zad-trending-pages (بند ٥٢) — كرون أسبوعي: بيجمّع هاشتاجات رائجة عامة لمصر والسعودية من Apify (تيك توك + إنستجرام)
// ويكتبها في zad_trending_pages مع وسم فئة، والقارئ (zad-brain/chatDeals) هو اللي بيطابقها مع ذوق العميل.
// مفيش بيانات عميل هنا خالص. آمن: من غير مفتاح Apify أو من غير فلاج التشغيل = no-op بسبب في اللوج، ومابيرميش على فاضي.
// الفلاج ZAD_TRENDING_SCRAPE=1 لازم يتظبط صراحة (قرار ١٤/١١ كان «Apify القانوني بس»؛ تيك توك/إنستجرام بقرار المالك الأخير).
// الحارس: هيدر X-Trend-Cron-Secret (نفس سر zad-trend-surge). الاستدعاء اليدوي بـ{"dry_run":true} بيرجّع من غير كتابة.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { secretMatches } from "../_shared/cronSecret.ts";
import { apifyTokens, runApifyActor } from "../_shared/apifyPool.ts";
import { ACTORS, actorInput, aggregate, COUNTRIES, ITEM_LIMIT, type Source, type TrendingRow } from "./trending.ts";

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

export interface RunSummary {
  ok: boolean;
  skipped?: string;
  written: number;
  errors: string[];
}

export async function refresh(
  env: (n: string) => string | undefined,
  // deno-lint-ignore no-explicit-any
  sb: any,
  opts: { fetchFn?: typeof fetch; dryRun?: boolean; now?: Date } = {},
): Promise<RunSummary> {
  if (env("ZAD_TRENDING_SCRAPE") !== "1") {
    console.log("[zad-trending-pages] skipped: scrape_disabled (ZAD_TRENDING_SCRAPE != 1)");
    return { ok: true, skipped: "scrape_disabled", written: 0, errors: [] };
  }
  const tokens = apifyTokens(env);
  if (tokens.length === 0) {
    console.log("[zad-trending-pages] skipped: no_apify_keys");
    return { ok: true, skipped: "no_apify_keys", written: 0, errors: [] };
  }
  const now = opts.now ?? new Date();
  const errors: string[] = [];
  let written = 0;
  for (const country of COUNTRIES) {
    for (const source of ["tiktok", "instagram"] as Source[]) {
      const res = await runApifyActor(ACTORS[source], actorInput(source, country), tokens, { fetchFn: opts.fetchFn, limit: ITEM_LIMIT });
      if (!res.ok) {
        errors.push(`${country}/${source}:${res.reason}`);
        console.warn(`[zad-trending-pages] ${country}/${source} no data: ${res.reason}`);
        // مفتاح خلص/كوتة: مفيش داعي نكمّل نحرق نداءات.
        if (res.reason.startsWith("key_") || res.reason === "all_keys_exhausted") return { ok: true, skipped: res.reason, written, errors };
        continue;
      }
      const rows: TrendingRow[] = aggregate(res.items, source, country, now);
      if (rows.length === 0) {
        console.log(`[zad-trending-pages] ${country}/${source}: empty, kept previous rows`);
        continue;
      }
      if (opts.dryRun) {
        written += rows.length;
        continue;
      }
      const up = await sb.from("zad_trending_pages").upsert(rows, { onConflict: "country,source,kind,handle" });
      if (up?.error) {
        errors.push(`${country}/${source}:write_failed`);
        console.error("[zad-trending-pages] write failed", up.error.message);
        continue;
      }
      written += rows.length;
      // الأقدم من التشغيلة دي لنفس البلد والمصدر بيتقفل (الصفوف اليدوية مابتتلمسش).
      await sb.from("zad_trending_pages").update({ is_active: false })
        .eq("country", country).eq("source", source).lt("updated_at", now.toISOString());
    }
  }
  return { ok: errors.length === 0, written, errors };
}

Deno.serve(async (req) => {
  if (!(await secretMatches(req.headers.get("X-Trend-Cron-Secret"), "ZAD_TREND_CRON_SECRET"))) {
    return json({ error: "unauthorized" }, 401);
  }
  try {
    const body = await req.json().catch(() => ({})) as { dry_run?: unknown };
    const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    return json(await refresh((n) => Deno.env.get(n), sb, { dryRun: body?.dry_run === true }));
  } catch (e) {
    console.error("[zad-trending-pages]", e instanceof Error ? e.message : e);
    return json({ ok: false, error: "failed" }, 500);
  }
});
