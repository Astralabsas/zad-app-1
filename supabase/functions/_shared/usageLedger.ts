// دفتر الاستهلاك (الخطة ١.١٣): صف لكل نداء موديل. نار وانسى: الفشل في اللوج بس، ومايكسرش الرد.
// deno-lint-ignore no-explicit-any
export type RpcClient = { rpc: (fn: string, args?: any) => any };

export type UsageRow = {
  userId: string;
  source: string;
  kind: "model" | "tts" | "search" | "image" | "system";
  provider?: string;
  model?: string;
  inputTokens?: number;
  outputTokens?: number;
  units?: number;
  requestKey?: string;
};

export function recordUsage(sb: RpcClient, row: UsageRow): void {
  try {
    Promise.resolve(sb.rpc("zad_usage_record", {
      p_user: row.userId, p_source: row.source, p_kind: row.kind, p_provider: row.provider ?? null,
      p_model: row.model ?? null, p_input_tokens: row.inputTokens ?? null, p_output_tokens: row.outputTokens ?? null,
      p_units: row.units ?? null, p_request_key: row.requestKey ?? null,
    })).then(({ error }: { error?: { message: string } | null }) => {
      if (error) console.error("[usage_ledger] insert failed:", error.message);
    }).catch((e: unknown) => console.error("[usage_ledger] insert threw:", e));
  } catch (e) {
    console.error("[usage_ledger] rpc threw:", e);
  }
}
