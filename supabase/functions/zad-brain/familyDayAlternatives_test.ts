import { assert, assertEquals, assertMatch, assertStringIncludes } from "jsr:@std/assert@1";
import type { FamilyOrPlan, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { buildRankedOptions, rankedOptionsLines } from "./familyDayAlternatives.ts";
import type { DayNeeds, Money } from "./familyDayNeeds.ts";

const DAD = "11111111-1111-4111-8111-111111111111";
const MOM = "22222222-2222-4222-8222-222222222222";

const baseTask = (id: string, title: string, startMin: number, action: TaskAssignment["action"], cost = 0): TaskAssignment => ({
  taskId: id, taskTitle: title, ownerUserId: DAD, subjectPersonId: null, subjectName: "يوسف",
  priorityTier: "routine_outing", action, assignedStartMin: startMin, assignedEndMin: startMin + 60,
  driverId: null, driverName: null, escortId: null, escortName: null, totalCost: cost, requiresOneDoorApproval: action !== "keep",
});

const emptyNeeds: DayNeeds = { needs: [], more: 0, missing: [], ride: 100, matters: [] };
const money: Money = { available: 500, daysLeft: 5, committed: 0, currency: "EGP" };

Deno.test("buildRankedOptions produces up to 3 distinct ranked options with cost, time, and risk", () => {
  const bestA = [baseTask("t1", "دكتور", 600, "keep", 300), baseTask("t2", "اجتماع مدرسة", 600, "keep", 0)];
  const alt1: FamilyOrPlan = {
    rank: 2, score: 400, harmonyScore: { score: 80, satisfiedMemberCount: 1, matchedInterestHits: 0, protectedBlocksRespected: true, withinBudget: true, summaryAr: "" },
    totalCost: 300, remainingBudget: 200, overBudgetBy: 0,
    assignments: [baseTask("t1", "دكتور", 600, "keep", 300), baseTask("t2", "اجتماع مدرسة", 660, "shift", 0)],
    summaryAr: "",
  };
  const alt2: FamilyOrPlan = {
    ...alt1, rank: 3, score: 300,
    assignments: [baseTask("t1", "دكتور", 600, "keep", 300), baseTask("t2", "اجتماع مدرسة", 600, "defer", 0)],
  };

  const options = buildRankedOptions({
    day: "2026-12-30", me: DAD, tasks: [], needs: emptyNeeds, money,
    best: {
      assignments: bestA, rides: [], errand: null,
      given: [{ task: { id: "t2", title: "اجتماع مدرسة", ownerUserId: MOM, subjectName: "يوسف", startMin: 600, endMin: 660, priorityTier: "routine_outing", reschedulable: true }, who: { userId: MOM, alias: "ماما" } }],
    },
    solverAlternatives: [alt1, alt2],
  });

  assertEquals(options.length, 3);
  assert(options[0].recommended);
  assertEquals(options[0].rank, 1);
  assertStringIncludes(options[0].risk, "مستنية موافقة ماما");
  assertStringIncludes(options[1].risk, "نقل ميعاد «اجتماع مدرسة»");
  assertStringIncludes(options[2].risk, "تأجيل «اجتماع مدرسة»");

  const lines = rankedOptionsLines(options, "EGP", true);
  assertEquals(lines[0], "الخطط بالترتيب:");
  assertMatch(lines[1], /^1\. .*\(الأرشح\) — التكلفة: 300 EGP · الوقت: .* · المخاطرة: /);
  assertMatch(lines[2], /^2\. .* — التكلفة: 300 EGP · الوقت: .* · المخاطرة: /);
  assertMatch(lines[3], /^3\. .* — التكلفة: 300 EGP · الوقت: .* · المخاطرة: /);
});

Deno.test("rankedOptionsLines states honestly when only one solution exists", () => {
  const options = buildRankedOptions({
    day: "2026-12-30", me: DAD, tasks: [], needs: emptyNeeds, money,
    best: { assignments: [baseTask("t1", "دكتور", 600, "keep", 300)], rides: [], errand: null, given: [] },
    solverAlternatives: [],
  });
  assertEquals(options.length, 1);
  assertEquals(options[0].risk, "قليلة");
  const lines = rankedOptionsLines(options, "EGP", true);
  assertEquals(lines.length, 1);
  assertStringIncludes(lines[0], "مفيش غير حل واحد متاح");
});

Deno.test("risks report budget shortfall and never leak surprise titles", () => {
  const options = buildRankedOptions({
    day: "2026-12-30", me: DAD, tasks: [], needs: emptyNeeds,
    money: { available: 200, daysLeft: 5, committed: 0, currency: "EGP" },
    best: { assignments: [baseTask("t1", "مفاجأة عيد ميلاد", 600, "shift", 350)], rides: [], errand: null, given: [] },
    solverAlternatives: [],
  });
  const text = rankedOptionsLines(options, "EGP", true).join("\n");
  assertStringIncludes(text, "عجز 150 عن المتاح");
  assert(!text.includes("مفاجأة"), text);
});
