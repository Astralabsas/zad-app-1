// zad-scout: see scout.ts. verify_jwt is off in config.toml; the bearer secret is the only door.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { handle } from "./scout.ts";

if (import.meta.main) {
  Deno.serve((req) =>
    handle(req, {
      env: (n) => Deno.env.get(n),
      sb: createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!),
      fetcher: fetch,
      now: Date.now,
    })
  );
}
