// account-storage-purge — كرون يومي بعد zad_purge_due_accounts: بيمسح ملفات الحسابات المتمسحة من التخزين.
// الحارس: هيدر ZAD-PROACTIVE-CRON-SECRET (verify_jwt = false). مابياخدش user_id من الطلب.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { secretMatches } from "../_shared/cronSecret.ts";
import { type PurgedObject, purgeStorage } from "./purge.ts";

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

Deno.serve(async (req) => {
  if (!(await secretMatches(req.headers.get("ZAD-PROACTIVE-CRON-SECRET"), "ZAD_PROACTIVE_CRON_SECRET"))) {
    return json({ error: "unauthorized" }, 401);
  }
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  try {
    const result = await purgeStorage({
      async list() {
        const { data, error } = await sb.rpc("zad_purged_storage_objects", { p_limit: 500 });
        if (error) throw new Error(error.message);
        return (data ?? []) as PurgedObject[];
      },
      async remove(bucket, names) {
        const { data, error } = await sb.storage.from(bucket).remove(names);
        return { error: error?.message ?? null, removed: data?.length ?? 0 };
      },
    });
    if (result.failed.length) console.error("[account-storage-purge]", result.failed.join("; "));
    return json(result, result.failed.length ? 500 : 200);
  } catch (e) {
    console.error("[account-storage-purge]", (e as Error).message);
    return json({ error: "list_failed" }, 500);
  }
});
