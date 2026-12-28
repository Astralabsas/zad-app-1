// The outage of 28/12/2026 left no reading of memory or CPU, so its cause could only be guessed. The ops job now writes one
// line about the machine every 15 minutes, taken from Supabase's metrics endpoint (Prometheus text). It is a log line, not an
// alert: a stalled database cannot start the job that would send one.

const MB = 1024 * 1024;

/** The few numbers that tell a full memory from a throttled CPU. The `_s` and `swap_` ones only grow: compare two lines. */
export function serverLoad(metrics: string): Record<string, number> {
  const sum: Record<string, number> = {};
  for (const line of metrics.split("\n")) {
    const m = /^(node_\w+)(?:\{([^}]*)\})? (\S+)/.exec(line);
    const value = m ? Number(m[3]) : NaN;
    if (!m || !Number.isFinite(value)) continue;
    const mode = m[1] === "node_cpu_seconds_total" ? `:${/mode="(\w+)"/.exec(m[2] ?? "")?.[1]}` : "";
    sum[m[1] + mode] = (sum[m[1] + mode] ?? 0) + value;
  }
  const all: Record<string, number | undefined> = {
    mem_total_mb: sum.node_memory_MemTotal_bytes / MB,
    mem_free_mb: sum.node_memory_MemAvailable_bytes / MB,
    swap_used_mb: (sum.node_memory_SwapTotal_bytes - sum.node_memory_SwapFree_bytes) / MB,
    swap_in: sum.node_vmstat_pswpin,
    swap_out: sum.node_vmstat_pswpout,
    oom_kills: sum.node_vmstat_oom_kill,
    load1: sum.node_load1,
    load15: sum.node_load15,
    cpu_busy_s: sum["node_cpu_seconds_total:user"] + sum["node_cpu_seconds_total:system"],
    cpu_wait_s: sum["node_cpu_seconds_total:iowait"],
    cpu_steal_s: sum["node_cpu_seconds_total:steal"],
    cpu_idle_s: sum["node_cpu_seconds_total:idle"],
  };
  return Object.fromEntries(Object.entries(all).filter(([, v]) => Number.isFinite(v)).map(([k, v]) => [k, Math.round(v! * 100) / 100]));
}

/** Never throws: the alerts it runs beside must go out whatever it finds. */
export async function logServerLoad(url: string, key: string, fetcher: typeof fetch = fetch): Promise<void> {
  try {
    const res = await fetcher(`${url}/customer/v1/privileged/metrics`, {
      headers: { Authorization: `Basic ${btoa(`service_role:${key}`)}` },
      signal: AbortSignal.timeout(8000),
    });
    const body = await res.text();
    console.log(res.ok ? `[server_load] ${JSON.stringify(serverLoad(body))}` : `[server_load] no reading: ${res.status}`);
  } catch (e) {
    console.warn(`[server_load] no reading: ${(e as Error).name}`);
  }
}
