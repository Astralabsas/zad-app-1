// zad-mcp: MCP connector endpoint (Streamable HTTP, stateless). Rules and tools: mcp.ts.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { handle } from "./mcp.ts";

const env = (n: string) => Deno.env.get(n);
const sb = createClient(env("SUPABASE_URL")!, env("SUPABASE_SERVICE_ROLE_KEY")!);

Deno.serve((req) =>
  handle(req, {
    env,
    sb,
    userOf: async (token) => (await sb.auth.getUser(token)).data.user?.id ?? null,
  })
);
