import { assert, assertEquals } from "jsr:@std/assert@1";
import { FAMILY_MESH_FLAG, type MeshMember } from "./familyAgentMesh.ts";
import {
  detectFamilyCollisions,
  scoreFamilyHarmony,
  solveFamilyScheduleConflicts,
  type FamilyOrProblem,
  type FamilyOrResource,
  type FamilyOrTask,
} from "./familyOrOptimizer.ts";

const FAM_ID = "11111111-1111-4111-8111-111111111111";

const MOM: MeshMember = {
  userId: "u-mom",
  memberId: "m-mom",
  familyId: FAM_ID,
  alias: "موني",
  role: "admin",
  memberKind: "parent",
  householdRole: "mother",
  gender: "female",
  chatId: 1001,
};

const DAD: MeshMember = {
  userId: "u-dad",
  memberId: "m-dad",
  familyId: FAM_ID,
  alias: "طارق",
  role: "parent",
  memberKind: "parent",
  householdRole: "father",
  gender: "male",
  chatId: 1002,
};

const AHMED: MeshMember = {
  userId: "u-ahmed",
  memberId: "m-ahmed",
  familyId: FAM_ID,
  personId: "p-ahmed",
  alias: "أحمد",
  role: "child",
  memberKind: "child",
  birthYear: 2014,
  chatId: null,
};

const GRANDMA: MeshMember = {
  userId: "u-grandma",
  memberId: "m-grandma",
  familyId: FAM_ID,
  personId: "p-grandma",
  alias: "تيتة",
  role: "member",
  memberKind: "elder",
  chatId: null,
};

const DRIVER: MeshMember = {
  userId: "u-driver",
  memberId: "m-driver",
  familyId: FAM_ID,
  alias: "عم حسن",
  role: "member",
  memberKind: "adult",
  chatId: 1005,
};

const MEMBERS = [MOM, DAD, AHMED, GRANDMA, DRIVER];

const FULL_DAY = [{ startMin: 360, endMin: 1320 }];

const DRIVER_RES: FamilyOrResource = {
  id: "res-driver",
  userId: DRIVER.userId,
  name: "عم حسن السواق",
  kind: "driver",
  availableWindows: FULL_DAY,
};

const MOM_ESCORT: FamilyOrResource = {
  id: "res-mom",
  userId: MOM.userId,
  name: "ماما موني",
  kind: "parent",
  availableWindows: FULL_DAY,
  canEscortMedical: true,
};

const DAD_ESCORT: FamilyOrResource = {
  id: "res-dad",
  userId: DAD.userId,
  name: "بابا طارق",
  kind: "parent",
  availableWindows: [{ startMin: 540, endMin: 1200 }],
  canEscortMedical: true,
};

Deno.test("ZAD_FAMILY_MESH defaults OFF and blocks solveFamilyScheduleConflicts", () => {
  const prev = Deno.env.get(FAMILY_MESH_FLAG);
  try {
    Deno.env.delete(FAMILY_MESH_FLAG);
    const res = solveFamilyScheduleConflicts({
      familyId: FAM_ID,
      coordinatorUserId: MOM.userId,
      members: MEMBERS,
      tasks: [],
      resources: [DRIVER_RES],
      budgetHeadroom: 500,
    });
    assertEquals(res.ok, false);
    if (!res.ok) assertEquals(res.reason, "flag_disabled");
  } finally {
    if (prev === undefined) Deno.env.delete(FAMILY_MESH_FLAG);
    else Deno.env.set(FAMILY_MESH_FLAG, prev);
  }
});

Deno.test("Grandma doctor vs Son exam vs Driver availability + budget constraint resolves deterministically", () => {
  // At 09:00–10:30 (540..630):
  // - Grandma has an emergency/medical doctor visit needing medical escort + driver (cost 300)
  // - Son Ahmed has a fixed critical school exam needing driver (cost 0, ride-hailing alt 80)
  // - Dad has a routine outing at the same time (reschedulable, cost 250)
  // Only 1 driver (عم حسن) + Mom & Dad escorts; budgetHeadroom = 400 (cannot afford 300 + 250 = 550!)
  const tasks: FamilyOrTask[] = [
    {
      id: "t-grandma-doc",
      title: "دكتور قلب تيتة",
      ownerUserId: GRANDMA.userId,
      subjectPersonId: GRANDMA.personId,
      subjectName: "تيتة",
      startMin: 540,
      endMin: 630,
      priorityTier: "emergency_health",
      reschedulable: false,
      needsDriver: true,
      needsMedicalEscort: true,
      preferredEscortIds: [MOM_ESCORT.id],
      estimatedCost: 300,
      domain: "medical",
    },
    {
      id: "t-ahmed-exam",
      title: "امتحان أحمد",
      ownerUserId: AHMED.userId,
      subjectPersonId: AHMED.personId,
      subjectName: "أحمد",
      startMin: 540,
      endMin: 630,
      priorityTier: "fixed_critical",
      reschedulable: false,
      needsDriver: true,
      estimatedCost: 0,
      delegateTransportCost: 80,
      domain: "child_driver_trip",
    },
    {
      id: "t-dad-outing",
      title: "خروجة النادي",
      ownerUserId: DAD.userId,
      subjectName: "طارق",
      startMin: 540,
      endMin: 630,
      priorityTier: "routine_outing",
      reschedulable: true,
      estimatedCost: 250,
      shiftOptionsMin: [120],
      domain: "schedule",
    },
  ];

  const problem: FamilyOrProblem = {
    familyId: FAM_ID,
    coordinatorUserId: MOM.userId,
    members: MEMBERS,
    tasks,
    resources: [DRIVER_RES, MOM_ESCORT], // Only Mom + Driver available -> Dad isn't free to drive
    budgetHeadroom: 400,
    currency: "جنيه",
  };

  const collisions = detectFamilyCollisions(problem);
  assert(collisions.some((c) => c.kind === "resource_collision"));
  assert(collisions.some((c) => c.kind === "budget_collision"));

  const solved = solveFamilyScheduleConflicts(problem, { enabled: true });
  assert(solved.ok);

  const byId = new Map(solved.optimalPlan.assignments.map((a) => [a.taskId, a]));

  // 1. Grandma's emergency_health visit MUST stay kept at 09:00 with Mom medical escort & driver
  const grandmaPlan = byId.get("t-grandma-doc")!;
  assertEquals(grandmaPlan.action, "keep");
  assertEquals(grandmaPlan.escortId, MOM_ESCORT.id);
  assertEquals(grandmaPlan.driverId, DRIVER_RES.id);

  // 2. Ahmed's fixed_critical exam MUST be kept on time via delegated ride-hailing (80 <= remaining 100 budget!)
  const ahmedPlan = byId.get("t-ahmed-exam")!;
  assertEquals(ahmedPlan.action, "delegate_transport");
  assertEquals(ahmedPlan.assignedStartMin, 540);
  assertEquals(ahmedPlan.totalCost, 80);

  // 3. Routine outing (cost 250) MUST be deferred because 300 + 80 + 250 > 400 budget headroom!
  const outingPlan = byId.get("t-dad-outing")!;
  assertEquals(outingPlan.action, "defer");
  assertEquals(outingPlan.totalCost, 0);

  // Total cost strictly within budget headroom (380 <= 400)
  assertEquals(solved.optimalPlan.totalCost, 380);
  assertEquals(solved.optimalPlan.remainingBudget, 20);

  // Alternative plan(s) provided and strictly ranked below or equal to optimal
  assert(solved.alternativePlans.length >= 1);
  assert(solved.optimalPlan.score >= solved.alternativePlans[0].score);

  // Clear Arabic "الأولى والأصح" reasoning
  assert(solved.reasoningAr.includes("الأولى والأصح"));
  assert(solved.reasoningAr.includes("دكتور قلب تيتة"));

  // Per-member isolated handoffs with One Door approval
  assert(solved.memberHandoffs.length >= 3);
  const ahmedHandoff = solved.memberHandoffs.find((h) => h.recipientUserId === AHMED.userId);
  assert(ahmedHandoff !== undefined);
  assertEquals(ahmedHandoff.requiresOneDoorApproval, true);
  assertEquals(ahmedHandoff.handoff.to_user_id, AHMED.userId);
  // Privacy isolation: Ahmed's handoff mentions ONLY his exam, NOT Grandma's heart doctor!
  assert(ahmedHandoff.memberActionAr.includes("امتحان أحمد"));
  assertEquals(ahmedHandoff.memberActionAr.includes("دكتور قلب"), false);
});

Deno.test("reschedulable work commitment shifts cleanly instead of colliding with fixed critical exam", () => {
  const problem: FamilyOrProblem = {
    familyId: FAM_ID,
    coordinatorUserId: MOM.userId,
    members: MEMBERS,
    tasks: [
      {
        id: "t-exam",
        title: "امتحان سارة",
        ownerUserId: DAD.userId,
        subjectName: "طارق",
        startMin: 600,
        endMin: 660,
        priorityTier: "fixed_critical",
        reschedulable: false,
        estimatedCost: 0,
      },
      {
        id: "t-work",
        title: "اجتماع الشغل",
        ownerUserId: DAD.userId,
        subjectName: "طارق",
        startMin: 600,
        endMin: 660,
        priorityTier: "work_commitment",
        reschedulable: true,
        shiftOptionsMin: [60, 120],
        estimatedCost: 0,
      },
    ],
    resources: [DAD_ESCORT],
    budgetHeadroom: 1000,
  };

  const collisions = detectFamilyCollisions(problem);
  assertEquals(collisions.length, 1);
  assertEquals(collisions[0].kind, "time_collision");

  const res = solveFamilyScheduleConflicts(problem, { enabled: true });
  assert(res.ok);

  const byId = new Map(res.optimalPlan.assignments.map((a) => [a.taskId, a]));
  assertEquals(byId.get("t-exam")!.action, "keep");
  assertEquals(byId.get("t-exam")!.assignedStartMin, 600);
  assertEquals(byId.get("t-work")!.action, "shift");
  assertEquals(byId.get("t-work")!.assignedStartMin, 660); // Shifted cleanly by +60 min
  assertEquals(byId.get("t-work")!.requiresOneDoorApproval, true);
});

Deno.test("solver is 100% deterministic across repeated runs", () => {
  const problem: FamilyOrProblem = {
    familyId: FAM_ID,
    coordinatorUserId: MOM.userId,
    members: MEMBERS,
    tasks: [
      {
        id: "t1",
        title: "توصيلة المدرسة",
        ownerUserId: AHMED.userId,
        subjectName: "أحمد",
        startMin: 480,
        endMin: 540,
        priorityTier: "fixed_critical",
        reschedulable: false,
        needsDriver: true,
      },
      {
        id: "t2",
        title: "مشوار السوبرماركت",
        ownerUserId: DAD.userId,
        subjectName: "طارق",
        startMin: 480,
        endMin: 540,
        priorityTier: "routine_outing",
        reschedulable: true,
        needsDriver: true,
        shiftOptionsMin: [60, 120],
      },
    ],
    resources: [DRIVER_RES, DAD_ESCORT],
    budgetHeadroom: 500,
  };

  const run1 = solveFamilyScheduleConflicts(problem, { enabled: true });
  const run2 = solveFamilyScheduleConflicts(problem, { enabled: true });
  assertEquals(run1, run2);
});

Deno.test("rejects invalid task times and negative budget cleanly", () => {
  const badBudget = solveFamilyScheduleConflicts(
    {
      familyId: FAM_ID,
      coordinatorUserId: MOM.userId,
      members: MEMBERS,
      tasks: [],
      resources: [],
      budgetHeadroom: -10,
    },
    { enabled: true },
  );
  assertEquals(badBudget.ok, false);
  if (!badBudget.ok) assertEquals(badBudget.reason, "invalid_input");

  const badTime = solveFamilyScheduleConflicts(
    {
      familyId: FAM_ID,
      coordinatorUserId: MOM.userId,
      members: MEMBERS,
      tasks: [
        {
          id: "t-bad",
          title: "غلط",
          ownerUserId: DAD.userId,
          subjectName: "طارق",
          startMin: 600,
          endMin: 500,
          priorityTier: "routine_outing",
          reschedulable: false,
        },
      ],
      resources: [],
      budgetHeadroom: 100,
    },
    { enabled: true },
  );
  assertEquals(badTime.ok, false);
  if (!badTime.ok) assertEquals(badTime.reason, "invalid_input");
});

Deno.test("respects elder rest/meds & teen study protected blocks and scores interest-balanced family harmony", () => {
  const teen: MeshMember = {
    userId: "u-sara",
    memberId: "m-sara",
    familyId: FAM_ID,
    alias: "سارة",
    role: "member",
    memberKind: "teen",
    birthYear: 2010,
    chatId: null,
    lifeProfile: {
      ageGroup: "teen",
      interests: ["قراءة", "حديقة", "كافيه"],
      needs: ["study"],
      energyWindow: {
        peak: "evening",
        protectedBlocks: [{ startMin: 960, endMin: 1080, reason: "study" }], // 16:00-18:00 exam study
      },
    },
  };

  const elderWithRest: MeshMember = {
    ...GRANDMA,
    lifeProfile: {
      ageGroup: "elder",
      interests: ["حديقة", "جلسة عائلية"],
      needs: ["rest", "meds", "voice-first"],
      energyWindow: {
        peak: "morning",
        protectedBlocks: [{ startMin: 840, endMin: 960, reason: "rest" }], // 14:00-16:00 rest/meds
      },
    },
  };

  const childWithInterests: MeshMember = {
    ...AHMED,
    lifeProfile: {
      ageGroup: "child",
      interests: ["حديقة", "ألعاب"],
      needs: [],
      energyWindow: { peak: "morning" },
    },
  };

  const richFamily = [MOM, DAD, childWithInterests, teen, elderWithRest];

  // Shared family outing initially clashes with Grandma's 14:00-16:00 rest block -> MUST shift to 18:00 (after both elder rest & teen study!)
  const problem: FamilyOrProblem = {
    familyId: FAM_ID,
    coordinatorUserId: MOM.userId,
    members: richFamily,
    tasks: [
      {
        id: "t-family-park",
        title: "فسحة حديقة وجلسة عائلية",
        ownerUserId: MOM.userId,
        subjectName: "العيلة",
        startMin: 870, // 14:30 -> clashes with elder rest!
        endMin: 930,
        priorityTier: "routine_outing",
        reschedulable: true,
        shiftOptionsMin: [120, 210], // +120 => 16:30 (clashes teen study!), +210 => 18:00 (1080..1140, clean for everyone!)
        estimatedCost: 150,
        tags: ["حديقة", "جلسة عائلية", "ألعاب"],
        participantUserIds: [MOM.userId, childWithInterests.userId, teen.userId, elderWithRest.userId],
      },
    ],
    resources: [MOM_ESCORT],
    budgetHeadroom: 300,
  };

  const collisions = detectFamilyCollisions(problem);
  assert(collisions.some((c) => c.kind === "energy_or_need_collision"));

  const solved = solveFamilyScheduleConflicts(problem, { enabled: true });
  assert(solved.ok);

  // Must shift to 18:00 (1080) skipping BOTH 14:30 (elder rest) and 16:30 (teen study)!
  const outing = solved.optimalPlan.assignments[0];
  assertEquals(outing.action, "shift");
  assertEquals(outing.assignedStartMin, 1080);
  assertEquals(solved.optimalPlan.harmonyScore.protectedBlocksRespected, true);
  assertEquals(solved.optimalPlan.harmonyScore.withinBudget, true);
  assert(solved.optimalPlan.harmonyScore.satisfiedMemberCount >= 3);

  // Harmony comparison: multi-interest shared outing scores strictly higher than narrow zero-interest outing
  const narrowProblem: FamilyOrProblem = {
    ...problem,
    tasks: [
      {
        ...problem.tasks[0],
        title: "مشوار إداري ممل",
        tags: ["أوراق"],
      },
    ],
  };
  const narrowHarmony = scoreFamilyHarmony(solved.optimalPlan.assignments, narrowProblem);
  assert(solved.optimalPlan.harmonyScore.score > narrowHarmony.score);
});

