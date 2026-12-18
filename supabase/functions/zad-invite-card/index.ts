// 5.5: Value-first staff invite card (preview + approve/decline trip before full signup).
//
// Security & privacy invariants:
// - Guarded behind `ZAD_VALUE_INVITE === "1"` (default OFF -> 404 feature_disabled).
// - Rate-limited per client IP against invite code brute force (both request cap and
//   failed-code cap, returning 429 + Retry-After).
// - Uses service-role RPCs `zad_invite_card_preview` and `zad_invite_card_respond`;
//   never queries household money, health, or PII tables.
// - All logs pass through `redactForLog` with invite codes masked.

import { createClient } from "jsr:@supabase/supabase-js@2";
import { redactForLog } from "../zad-core-intelligence/redact.ts";

const CODE_RE = /^[A-Za-z0-9-]{4,32}$/;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const DEFAULT_WINDOW_MS = 15 * 60 * 1000;
const DEFAULT_MAX_REQUESTS = 30;
const DEFAULT_MAX_FAILURES = 8;
const MAX_RATE_BUCKETS = 2000;

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "apikey, x-client-info, Content-Type, Authorization, x-zad-trace-id",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Content-Type": "application/json",
};

export interface RpcResult {
  data: unknown;
  error: { message: string } | null;
}

export interface InviteRpcClient {
  rpc(fn: string, params: Record<string, unknown>): Promise<RpcResult>;
}

export interface RateLimitConfig {
  windowMs?: number;
  maxRequests?: number;
  maxFailures?: number;
}

export interface InviteCardHandlerDeps {
  envGet?: (key: string) => string | undefined;
  createRpcClient?: () => InviteRpcClient;
  now?: () => number;
  rateLimit?: RateLimitConfig;
  log?: (level: "info" | "warn" | "error", event: string, payload: Record<string, unknown>) => void;
}

interface RateBucket {
  windowStart: number;
  requests: number;
  failures: number;
}

export interface InviteTripPreview {
  id: string;
  title: string;
  place: string | null;
  at: string | null;
  status: string;
  response_status: string;
}

function jsonResponse(
  body: Record<string, unknown>,
  status = 200,
  extraHeaders: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, ...extraHeaders },
  });
}

function clientIpFrom(req: Request): string {
  const forwarded = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim();
  const realIp = req.headers.get("cf-connecting-ip")?.trim() || req.headers.get("x-real-ip")?.trim();
  return (forwarded || realIp || "unknown").slice(0, 128);
}

function maskCode(code: string | null | undefined): string {
  if (!code) return "";
  return "[redacted_code]";
}

function defaultLog(
  level: "info" | "warn" | "error",
  event: string,
  payload: Record<string, unknown>,
): void {
  const safe = redactForLog({ ...payload, code: payload.code ? maskCode(String(payload.code)) : undefined });
  const line = JSON.stringify({ fn: "zad-invite-card", event, data: safe });
  if (level === "error") console.error(line);
  else if (level === "warn") console.warn(line);
  else console.log(line);
}

function defaultRpcClient(envGet: (key: string) => string | undefined): InviteRpcClient {
  const url = envGet("SUPABASE_URL") ?? "";
  const key = envGet("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!url || !key) {
    throw new Error("Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY");
  }
  const client = createClient(url, key);
  return {
    async rpc(fn: string, params: Record<string, unknown>): Promise<RpcResult> {
      const { data, error } = await client.rpc(fn, params);
      return { data, error: error ? { message: error.message } : null };
    },
  };
}

function sanitizeTrip(raw: unknown): InviteTripPreview | null {
  if (!raw || typeof raw !== "object") return null;
  const r = raw as Record<string, unknown>;
  if (typeof r.id !== "string" || typeof r.title !== "string") return null;
  return {
    id: r.id,
    title: r.title,
    place: typeof r.place === "string" ? r.place : null,
    at: typeof r.at === "string" ? r.at : null,
    status: typeof r.status === "string" ? r.status : "pending",
    response_status: typeof r.response_status === "string" ? r.response_status : "pending",
  };
}

function sanitizePreviewPayload(raw: Record<string, unknown>): Record<string, unknown> {
  const trips = Array.isArray(raw.trips)
    ? raw.trips.map(sanitizeTrip).filter((t): t is InviteTripPreview => t !== null)
    : [];
  const firstTrip = sanitizeTrip(raw.trip) ?? trips[0] ?? null;
  return {
    ok: true,
    inviter_alias: typeof raw.inviter_alias === "string" ? raw.inviter_alias : null,
    staff_role: typeof raw.staff_role === "string" ? raw.staff_role : "driver",
    staff_label: typeof raw.staff_label === "string" ? raw.staff_label : null,
    expires_at: typeof raw.expires_at === "string" ? raw.expires_at : null,
    trip: firstTrip,
    trips,
  };
}

/** Creates an isolated HTTP handler for `zad-invite-card` (testable without starting a server). */
export function createInviteCardHandler(deps: InviteCardHandlerDeps = {}): (req: Request) => Promise<Response> {
  const envGet = deps.envGet ?? ((k: string) => Deno.env.get(k));
  const now = deps.now ?? (() => Date.now());
  const log = deps.log ?? defaultLog;
  const windowMs = deps.rateLimit?.windowMs ?? DEFAULT_WINDOW_MS;
  const maxRequests = deps.rateLimit?.maxRequests ?? DEFAULT_MAX_REQUESTS;
  const maxFailures = deps.rateLimit?.maxFailures ?? DEFAULT_MAX_FAILURES;

  const buckets = new Map<string, RateBucket>();
  let rpcClient: InviteRpcClient | null = null;

  function getRpcClient(): InviteRpcClient {
    if (deps.createRpcClient) return deps.createRpcClient();
    if (!rpcClient) rpcClient = defaultRpcClient(envGet);
    return rpcClient;
  }

  function pruneBuckets(ts: number): void {
    if (buckets.size < MAX_RATE_BUCKETS) return;
    for (const [k, b] of buckets) {
      if (ts - b.windowStart >= windowMs) buckets.delete(k);
    }
    while (buckets.size >= MAX_RATE_BUCKETS) {
      const oldest = buckets.keys().next().value;
      if (oldest === undefined) break;
      buckets.delete(oldest);
    }
  }

  function getBucket(ip: string, ts: number): RateBucket {
    const existing = buckets.get(ip);
    if (existing && ts - existing.windowStart < windowMs) return existing;
    pruneBuckets(ts);
    const fresh: RateBucket = { windowStart: ts, requests: 0, failures: 0 };
    buckets.set(ip, fresh);
    return fresh;
  }

  function retryAfterSeconds(bucket: RateBucket, ts: number): number {
    return Math.max(1, Math.ceil((bucket.windowStart + windowMs - ts) / 1000));
  }

  return async (req: Request): Promise<Response> => {
    if (req.method === "OPTIONS") {
      return new Response("ok", { headers: CORS_HEADERS });
    }

    if (envGet("ZAD_VALUE_INVITE") !== "1") {
      return jsonResponse({ ok: false, error: "feature_disabled" }, 404);
    }

    if (req.method !== "GET" && req.method !== "POST") {
      return jsonResponse({ ok: false, error: "method_not_allowed" }, 405);
    }

    const ts = now();
    const ip = clientIpFrom(req);
    const bucket = getBucket(ip, ts);

    if (bucket.requests >= maxRequests || bucket.failures >= maxFailures) {
      const retryAfter = retryAfterSeconds(bucket, ts);
      log("warn", "rate_limited", { ip, requests: bucket.requests, failures: bucket.failures });
      return jsonResponse(
        { ok: false, error: "rate_limited", retry_after_seconds: retryAfter },
        429,
        { "Retry-After": String(retryAfter) },
      );
    }
    bucket.requests += 1;

    let action = "preview";
    let rawCode = "";
    let rawTripId = "";

    if (req.method === "GET") {
      const url = new URL(req.url);
      rawCode = (url.searchParams.get("code") ?? "").trim();
    } else {
      const body = await req.json().catch(() => null);
      if (!body || typeof body !== "object") {
        return jsonResponse({ ok: false, error: "invalid_body" }, 400);
      }
      const b = body as Record<string, unknown>;
      action = typeof b.action === "string" && b.action.trim() ? b.action.trim().toLowerCase() : "preview";
      rawCode = typeof b.code === "string" ? b.code.trim() : "";
      rawTripId = typeof b.trip_id === "string" ? b.trip_id.trim() : "";
    }

    if (action !== "preview" && action !== "approve" && action !== "decline") {
      return jsonResponse({ ok: false, error: "invalid_action" }, 400);
    }

    if (!CODE_RE.test(rawCode)) {
      bucket.failures += 1;
      return jsonResponse({ ok: false, error: "invalid_code" }, 400);
    }

    const normalizedCode = rawCode.toUpperCase();

    if (action !== "preview" && !UUID_RE.test(rawTripId)) {
      return jsonResponse({ ok: false, error: "invalid_trip_id" }, 400);
    }

    try {
      const sb = getRpcClient();
      if (action === "preview") {
        const { data, error } = await sb.rpc("zad_invite_card_preview", {
          p_code: normalizedCode,
        });
        if (error) {
          log("error", "preview_rpc_failed", { ip, message: error.message });
          return jsonResponse({ ok: false, error: "preview_failed" }, 500);
        }
        const row = (data && typeof data === "object" ? data : {}) as Record<string, unknown>;
        if (row.ok !== true) {
          bucket.failures += 1;
          const reason = typeof row.reason === "string" ? row.reason : "bad_code";
          log("info", "preview_rejected", { ip, reason, code: normalizedCode });
          return jsonResponse({ ok: false, error: reason }, 404);
        }
        log("info", "preview_ok", { ip, role: row.staff_role, code: normalizedCode });
        return jsonResponse(sanitizePreviewPayload(row), 200);
      }

      const { data, error } = await sb.rpc("zad_invite_card_respond", {
        p_code: normalizedCode,
        p_trip_id: rawTripId,
        p_action: action,
      });
      if (error) {
        log("error", "respond_rpc_failed", { ip, action, message: error.message });
        return jsonResponse({ ok: false, error: "respond_failed" }, 500);
      }
      const row = (data && typeof data === "object" ? data : {}) as Record<string, unknown>;
      if (row.ok !== true) {
        const reason = typeof row.reason === "string" ? row.reason : "respond_rejected";
        if (reason === "bad_code") bucket.failures += 1;
        const status = reason === "bad_code" || reason === "trip_not_found" ? 404 : 400;
        log("info", "respond_rejected", { ip, action, reason, code: normalizedCode });
        return jsonResponse({ ok: false, error: reason }, status);
      }

      log("info", "respond_ok", {
        ip,
        action,
        trip_id: rawTripId,
        response_status: row.response_status,
      });
      return jsonResponse({
        ok: true,
        trip_id: typeof row.trip_id === "string" ? row.trip_id : rawTripId,
        action: typeof row.action === "string" ? row.action : action,
        status: typeof row.status === "string" ? row.status : "pending",
        response_status: typeof row.response_status === "string" ? row.response_status : action === "approve" ? "approved" : "declined",
      }, 200);
    } catch (e) {
      log("error", "internal_error", { ip, message: String((e as Error)?.message ?? e) });
      return jsonResponse({ ok: false, error: "internal" }, 500);
    }
  };
}

export const handle = createInviteCardHandler();

if (import.meta.main) Deno.serve(handle);
