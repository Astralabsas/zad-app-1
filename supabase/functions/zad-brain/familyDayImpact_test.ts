import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import {
  externalFixedQuestions, externalInstitutionKind, isClinicFixed, isExternallyFixed, personImpactLines,
} from "./familyDayImpact.ts";

const DAD = "11111111-1111-4111-8111-111111111111";

const task = (title: string, action: TaskAssignment["action"], startMin = 600, subjectName = ""): TaskAssignment => ({
  taskId: `appt:${title}`, taskTitle: title, ownerUserId: DAD, subjectPersonId: null, subjectName,
  priorityTier: "routine_outing", action, assignedStartMin: startMin, assignedEndMin: startMin + 60,
  driverId: null, driverName: null, escortId: null, escortName: null, totalCost: 0, requiresOneDoorApproval: action !== "keep",
});

Deno.test("externalInstitutionKind identifies clinic, school, and official dates", () => {
  assertEquals(externalInstitutionKind("عيادة العيون"), "clinic");
  assertEquals(externalInstitutionKind("تحاليل دم"), "clinic");
  assertEquals(externalInstitutionKind("مستشفى السلام"), "clinic");
  assert(isClinicFixed("عيادة الأسنان"));
  assertEquals(externalInstitutionKind("اجتماع أولياء الأمور"), "school");
  assertEquals(externalInstitutionKind("امتحان رياضيات"), "school");
  assertEquals(externalInstitutionKind("ميعاد في المدرسة"), "school");
  assertEquals(externalInstitutionKind("ميعاد السفارة"), "official");
  assertEquals(externalInstitutionKind("تجديد الجوازات"), "official");
  assertEquals(externalInstitutionKind("رحلة طيران"), "official");
  assertEquals(externalInstitutionKind("انترفيو شغل"), "official");
  assert(isExternallyFixed("اجتماع أولياء الأمور"));
});

Deno.test("everyday non-institution titles never trigger externalInstitutionKind", () => {
  for (const title of [
    "خروجة العيلة",
    "زيارة قرايب",
    "زيارة الجيران",
    "عشا مع صحابي",
    "تمرين الكورة",
    "توصيل التمرين",
    "شنطة المدرسة",
    "هدوم المدرسة",
    "مصاريف المدرسة",
    "كتب المدرسة",
    "لعبة دكتور للأطفال",
    "كورس أونلاين",
    "شراء لبن من السوبرماركت",
    "فيلم في السينما",
  ]) {
    assertEquals(externalInstitutionKind(title), null, title);
    assertEquals(isExternallyFixed(title), false, title);
  }
});

Deno.test("externalFixedQuestions warns on shifted or deferred school/clinic/official dates only", () => {
  const q = externalFixedQuestions([
    task("اجتماع أولياء الأمور", "shift", 660, "يوسف"),
    task("خروجة العيلة", "defer", 1080),
    task("ميعاد السفارة", "keep", 600),
  ]);
  assertEquals(q.length, 1);
  assertStringIncludes(q[0], "«اجتماع أولياء الأمور»");
  assertStringIncludes(q[0], "المدرسة هي اللي محددة ميعاده: اسألهم الأول ينفع يبقى 11:00 ص؟");
});

Deno.test("personImpactLines lists changed impact per person, drops unchanged items, and hides surprises and private medicines", () => {
  const lines = personImpactLines({
    me: DAD,
    home: null,
    tasks: [],
    assignments: [
      task("مفاجأة عيد ميلاد", "shift", 720, "ماما"),
      task("دكتور القلب", "keep", 600, "تيتا"),
      task("خروجة العيلة", "defer", 900, "تيتا"),
    ],
    rides: [],
    errand: {
      needs: [{
        kind: "medicine", name: "دواء سري", forPerson: null, price: 100, ownerId: "other", hidden: true,
        endsOn: "2026-12-30", firstMissing: null, inCharge: null,
      }],
      who: { userId: DAD, alias: "بابا", minor: false, elder: false },
      after: null, startMin: 840, other: null,
    },
    given: [],
  });
  const text = lines.join("\n");
  assertEquals(lines[0], "أثر القرار على كل فرد:");
  assertStringIncludes(text, "- ماما: ميعاد اتنقل لـ12:00 م");
  assertStringIncludes(text, "- تيتا: «خروجة العيلة» اتأجل ليوم تاني");
  assert(!text.includes("دكتور القلب"), text);
  assertStringIncludes(text, "- إنت: مشوار من 2:00 لـ2:45 م");
  assert(!text.includes("مفاجأة"), text);
  assert(!text.includes("دواء سري"), text);

  // Caller-only day produces no section at all.
  assertEquals(
    personImpactLines({
      me: DAD,
      home: null,
      tasks: [],
      assignments: [task("دكتور الأطفال", "keep", 600, "")],
      rides: [],
      errand: null,
      given: [],
    }),
    [],
  );
});
