import { assertEquals } from "jsr:@std/assert@1";
import {
  checkMemberLimitRpc,
  evaluateUsageLimits,
  HARD_LIMITS_FLAG,
  hardLimitsEnabled,
  isRoutineSpendLogging,
  type UsageCapPolicy,
  type UsageSnapshot,
} from "./usageLimits.ts";

const envOf = (map: Record<string, string>) => (name: string) => map[name];

const ZERO_USAGE: UsageSnapshot = {
  dailyUsd: 0,
  monthlyUsd: 0,
  dailyCalls: 0,
  monthlyCalls: 0,
};

Deno.test("usageLimits: ZAD_HARD_LIMITS flag is OFF by default and enables on 1/true", () => {
  assertEquals(hardLimitsEnabled(envOf({})), false);
  assertEquals(hardLimitsEnabled(envOf({ [HARD_LIMITS_FLAG]: "0" })), false);
  assertEquals(hardLimitsEnabled(envOf({ [HARD_LIMITS_FLAG]: "false" })), false);
  assertEquals(hardLimitsEnabled(envOf({ [HARD_LIMITS_FLAG]: "1" })), true);
  assertEquals(hardLimitsEnabled(envOf({ [HARD_LIMITS_FLAG]: "TRUE" })), true);
});

Deno.test("usageLimits: when ZAD_HARD_LIMITS is OFF, exceeded caps are NOT hard-blocked", () => {
  const memberPolicy: UsageCapPolicy = {
    enabled: true,
    dailyUsdCap: 0.50,
    dailyCallsCap: 10,
    softWarnPct: 80,
  };
  const res = evaluateUsageLimits({
    env: envOf({}),
    memberPolicy,
    memberUsage: { dailyUsd: 0.90, monthlyUsd: 0.90, dailyCalls: 25, monthlyCalls: 25 },
    estimatedCostUsd: 0.10,
  });

  assertEquals(res.allowed, true);
  assertEquals(res.enforced, false);
  assertEquals(res.status, "flag_disabled");
  assertEquals(res.warnings.length, 2);
});

Deno.test("usageLimits: enforces member daily/monthly USD and call hard caps when flag is ON", () => {
  const env = envOf({ [HARD_LIMITS_FLAG]: "1" });
  const memberPolicy: UsageCapPolicy = {
    enabled: true,
    dailyUsdCap: 0.30,
    monthlyUsdCap: 2.00,
    dailyCallsCap: 20,
    monthlyCallsCap: 200,
    softWarnPct: 80,
  };

  // Exact micro-USD math: 0.10 + 0.20 == 0.30 (allowed, triggers 100% soft warning)
  const boundary = evaluateUsageLimits({
    env,
    memberPolicy,
    memberUsage: { dailyUsd: 0.10, monthlyUsd: 0.10, dailyCalls: 5, monthlyCalls: 5 },
    estimatedCostUsd: 0.20,
  });
  assertEquals(boundary.allowed, true);
  assertEquals(boundary.status, "soft_warning");
  assertEquals(boundary.warnings[0].dimension, "daily_usd");

  // Exceeds member daily USD cap
  const breachedUsd = evaluateUsageLimits({
    env,
    memberPolicy,
    memberUsage: { dailyUsd: 0.25, monthlyUsd: 0.25, dailyCalls: 5, monthlyCalls: 5 },
    estimatedCostUsd: 0.10,
  });
  assertEquals(breachedUsd.allowed, false);
  assertEquals(breachedUsd.status, "hard_limit_reached");
  assertEquals(breachedUsd.breachedScope, "member");
  assertEquals(breachedUsd.breachedDimension, "daily_usd");

  // Exceeds member daily calls cap
  const breachedCalls = evaluateUsageLimits({
    env,
    memberPolicy,
    memberUsage: { dailyUsd: 0.05, monthlyUsd: 0.05, dailyCalls: 20, monthlyCalls: 20 },
    estimatedCostUsd: 0.01,
  });
  assertEquals(breachedCalls.allowed, false);
  assertEquals(breachedCalls.breachedScope, "member");
  assertEquals(breachedCalls.breachedDimension, "daily_calls");
});

Deno.test("usageLimits: enforces family monthly cap even when individual member is under cap", () => {
  const env = envOf({ [HARD_LIMITS_FLAG]: "1" });
  const res = evaluateUsageLimits({
    env,
    memberPolicy: { enabled: true, monthlyUsdCap: 2.00 },
    familyPolicy: { enabled: true, monthlyUsdCap: 5.00, softWarnPct: 80 },
    memberUsage: { dailyUsd: 0.10, monthlyUsd: 0.50, dailyCalls: 2, monthlyCalls: 10 },
    familyUsage: { dailyUsd: 0.40, monthlyUsd: 4.95, dailyCalls: 15, monthlyCalls: 120 },
    estimatedCostUsd: 0.10,
  });

  assertEquals(res.allowed, false);
  assertEquals(res.status, "hard_limit_reached");
  assertEquals(res.breachedScope, "family");
  assertEquals(res.breachedDimension, "monthly_usd");
});

Deno.test("usageLimits: preserves 100% free unmetered routine spend logging invariant", () => {
  const env = envOf({ [HARD_LIMITS_FLAG]: "1" });
  const exhaustedPolicy: UsageCapPolicy = {
    enabled: true,
    dailyUsdCap: 0,
    dailyCallsCap: 0,
  };

  assertEquals(isRoutineSpendLogging({ routineSpendLogging: true }), true);
  assertEquals(isRoutineSpendLogging({ feature: "log_expense" }), true);
  assertEquals(isRoutineSpendLogging({ tools: ["log_transaction"] }), true);
  assertEquals(isRoutineSpendLogging({ tools: ["log_transaction", "web_search"] }), false);

  const byFlag = evaluateUsageLimits({
    env,
    memberPolicy: exhaustedPolicy,
    memberUsage: { dailyUsd: 50, monthlyUsd: 500, dailyCalls: 1000, monthlyCalls: 9999 },
    estimatedCostUsd: 1.0,
    context: { routineSpendLogging: true },
  });
  assertEquals(byFlag.allowed, true);
  assertEquals(byFlag.status, "exempt");
  assertEquals(byFlag.exemption, "routine_spend_free");

  const byTool = evaluateUsageLimits({
    env,
    memberPolicy: exhaustedPolicy,
    memberUsage: ZERO_USAGE,
    estimatedCostUsd: 0.05,
    context: { tools: ["money.logged"] },
  });
  assertEquals(byTool.allowed, true);
  assertEquals(byTool.exemption, "routine_spend_free");
});

Deno.test("usageLimits: preserves Family Care & Medication Safety exemption even at 100% cap", () => {
  const env = envOf({ [HARD_LIMITS_FLAG]: "1" });
  const exhaustedPolicy: UsageCapPolicy = {
    enabled: true,
    dailyUsdCap: 0,
    monthlyUsdCap: 0,
    dailyCallsCap: 0,
  };

  const doseRes = evaluateUsageLimits({
    env,
    memberPolicy: exhaustedPolicy,
    memberUsage: { dailyUsd: 10, monthlyUsd: 100, dailyCalls: 50, monthlyCalls: 500 },
    estimatedCostUsd: 0.5,
    context: { feature: "dose_missed" },
  });
  assertEquals(doseRes.allowed, true);
  assertEquals(doseRes.status, "exempt");
  assertEquals(doseRes.exemption, "family_care_safety");
  assertEquals(doseRes.familyCareReason, "doses");

  const emergencyRes = evaluateUsageLimits({
    env,
    memberPolicy: exhaustedPolicy,
    memberUsage: { dailyUsd: 10, monthlyUsd: 100, dailyCalls: 50, monthlyCalls: 500 },
    estimatedCostUsd: 0.5,
    context: { text: "الحقني ابني عنده سخونية وعايز صيدلية طوارئ" },
  });
  assertEquals(emergencyRes.allowed, true);
  assertEquals(emergencyRes.exemption, "family_care_safety");
});

Deno.test("usageLimits: checkMemberLimitRpc short-circuits exemptions/flag-off and delegates when ON", async () => {
  let rpcCalls = 0;
  const mockSb = {
    rpc: (fn: string, args?: Record<string, unknown>) => {
      rpcCalls++;
      assertEquals(fn, "zad_check_member_limit");
      assertEquals(args?.p_user, "u-1");
      return Promise.resolve({
        data: {
          allowed: false,
          status: "hard_limit_reached",
          breached_scope: "member",
          breached_dimension: "daily_usd",
          warnings: [{ scope: "member", dimension: "daily_usd" }],
        },
        error: null,
      });
    },
  };

  // Flag OFF -> zero RPC calls
  const offRes = await checkMemberLimitRpc(mockSb, {
    userId: "u-1",
    env: envOf({}),
  });
  assertEquals(offRes.allowed, true);
  assertEquals(offRes.status, "flag_disabled");
  assertEquals(rpcCalls, 0);

  // Routine spend with flag ON -> zero RPC calls
  const spendRes = await checkMemberLimitRpc(mockSb, {
    userId: "u-1",
    context: { routineSpendLogging: true },
    env: envOf({ [HARD_LIMITS_FLAG]: "1" }),
  });
  assertEquals(spendRes.allowed, true);
  assertEquals(spendRes.exemption, "routine_spend_free");
  assertEquals(rpcCalls, 0);

  // Normal metered request with flag ON -> invokes zad_check_member_limit RPC
  const meteredRes = await checkMemberLimitRpc(mockSb, {
    userId: "u-1",
    estimatedCostUsd: 0.05,
    env: envOf({ [HARD_LIMITS_FLAG]: "1" }),
  });
  assertEquals(rpcCalls, 1);
  assertEquals(meteredRes.allowed, false);
  assertEquals(meteredRes.breachedScope, "member");
  assertEquals(meteredRes.breachedDimension, "daily_usd");

  // RPC error fails closed when flag is ON
  const errSb = { rpc: () => Promise.resolve({ data: null, error: { message: "timeout" } }) };
  const errRes = await checkMemberLimitRpc(errSb, {
    userId: "u-1",
    env: envOf({ [HARD_LIMITS_FLAG]: "1" }),
  });
  assertEquals(errRes.allowed, false);
  assertEquals(errRes.status, "rpc_error");
});
