import { assertEquals } from "jsr:@std/assert@1";
import { logServerLoad, serverLoad } from "./serverLoad.ts";

const SAMPLE = `# HELP node_cpu_seconds_total Seconds the CPUs spent in each mode.
# TYPE node_cpu_seconds_total counter
node_cpu_seconds_total{cpu="0",mode="idle",service_type="db"} 1000.5
node_cpu_seconds_total{cpu="1",mode="idle",service_type="db"} 999.5
node_cpu_seconds_total{cpu="0",mode="user",service_type="db"} 60
node_cpu_seconds_total{cpu="0",mode="system",service_type="db"} 15.25
node_cpu_seconds_total{cpu="0",mode="steal",service_type="db"} 7
node_cpu_seconds_total{cpu="0",mode="iowait",service_type="db"} 3
node_memory_MemTotal_bytes{service_type="db"} 1.048576e+09
node_memory_MemAvailable_bytes{service_type="db"} 1.048576e+08
node_memory_SwapTotal_bytes{service_type="db"} 1.073741824e+09
node_memory_SwapFree_bytes{service_type="db"} 5.36870912e+08
node_vmstat_pswpin{service_type="db"} 42
node_load1{service_type="db"} 0.5
node_load15 NaN
pg_stat_database_num_backends{datname="postgres"} 21
`;

Deno.test("the machine's line: memory, swap and CPU by kind, and nothing for what is missing", () => {
  assertEquals(serverLoad(SAMPLE), {
    mem_total_mb: 1000, mem_free_mb: 100, swap_used_mb: 512, swap_in: 42, load1: 0.5,
    cpu_busy_s: 75.25, cpu_wait_s: 3, cpu_steal_s: 7, cpu_idle_s: 2000,
  });
  assertEquals(serverLoad("<html>not metrics</html>"), {});
});

Deno.test("a metrics endpoint that refuses or hangs never stops the alerts", async () => {
  await logServerLoad("https://x.invalid", "k", (() => Promise.resolve(new Response("no", { status: 401 }))) as typeof fetch);
  await logServerLoad("https://x.invalid", "k", (() => Promise.reject(new Error("down"))) as typeof fetch);
});
