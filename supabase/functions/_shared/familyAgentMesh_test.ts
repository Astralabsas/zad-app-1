import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  buildCaretakerBindQuestion,
  buildMemberAgentHandoff,
  FAMILY_MESH_FLAG,
  familyMeshEnabled,
  isMinorMeshMember,
  formatMemberHandoffCopy,
  suggestCalmMediation,
  validateCrossHomeHandoff,
  type MemberLifeProfile,
  type MeshMember,
} from "./familyAgentMesh.ts";

const FAM_A = "11111111-1111-4111-8111-111111111111";
const FAM_B = "22222222-2222-4222-8222-222222222222";
const CHILD_PERSON_ID = "33333333-3333-4333-8333-333333333333";

const MOM: MeshMember = {
  userId: "u-mom",
  memberId: "m-mom",
  familyId: FAM_A,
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
  familyId: FAM_A,
  alias: "طارق",
  role: "parent",
  memberKind: "parent",
  householdRole: "father",
  gender: "male",
  chatId: 1002,
};

const AHMED_CHILD: MeshMember = {
  userId: "u-ahmed",
  memberId: "m-ahmed",
  familyId: FAM_A,
  personId: CHILD_PERSON_ID,
  alias: "أحمد",
  role: "child",
  memberKind: "child",
  birthYear: 2015,
  chatId: null,
};

const COPARENT_DAD_HOME_B: MeshMember = {
  userId: "u-dad-b",
  memberId: "m-dad-b",
  familyId: FAM_B,
  alias: "كريم",
  role: "admin",
  memberKind: "parent",
  householdRole: "father",
  gender: "male",
  chatId: 2002,
};

const FAMILY = [MOM, DAD, AHMED_CHILD];

Deno.test("ZAD_FAMILY_MESH set to 0 gates buildMemberAgentHandoff & buildCaretakerBindQuestion", () => {
  const prev = Deno.env.get(FAMILY_MESH_FLAG);
  try {
    Deno.env.set(FAMILY_MESH_FLAG, "0");
    assertEquals(familyMeshEnabled(), false);

    const h = buildMemberAgentHandoff({
      sender: MOM,
      members: FAMILY,
      targetHint: "أحمد",
      message: "عندك درس الساعة ٥",
    });
    assertEquals(h.ok, false);
    if (!h.ok) assertEquals(h.reason, "flag_disabled");

    const q = buildCaretakerBindQuestion(
      { kind: "doctor", subjectName: "أحمد", timeLabel: "الساعة ٥" },
      FAMILY,
    );
    assertEquals(q, null);
  } finally {
    if (prev === undefined) Deno.env.delete(FAMILY_MESH_FLAG);
    else Deno.env.set(FAMILY_MESH_FLAG, prev);
  }
});

Deno.test("buildMemberAgentHandoff resolves target member cleanly and produces structured handoff", () => {
  const res = buildMemberAgentHandoff(
    {
      sender: MOM,
      members: FAMILY,
      targetHint: "أحمد",
      message: "فكّر أحمد بالدرس الساعة ٥",
      handoffKind: "reminder",
      domain: "schedule",
      scheduledAtIso: "2026-12-19T15:00:00Z",
    },
    { enabled: true, nowYear: 2026 },
  );

  assert(res.ok);
  assertEquals(res.target.userId, AHMED_CHILD.userId);
  assertEquals(res.deliveryPlan, "deliver_now");
  assertEquals(res.handoff.family_id, FAM_A);
  assertEquals(res.handoff.from_user_id, MOM.userId);
  assertEquals(res.handoff.to_user_id, AHMED_CHILD.userId);
  assertEquals(res.handoff.subject_person_id, CHILD_PERSON_ID);
  assertEquals(res.handoff.handoff_kind, "reminder");
  assertEquals(res.handoff.cross_home_child_only, false);
  assertEquals(res.handoff.respects_quiet_hours, true);
  assertEquals(res.handoff.status, "pending");
  assertEquals(res.requiresSenderApproval, false);
});

Deno.test("buildMemberAgentHandoff respects quiet hours (4.9) and attention cap (4.2)", () => {
  const quietDad: MeshMember = { ...DAD, inQuietHours: true };
  const quietRes = buildMemberAgentHandoff(
    {
      sender: MOM,
      members: [MOM, quietDad],
      targetHint: "طارق",
      message: "هات عيش وإنت راجع",
      respectsQuietHours: true,
    },
    { enabled: true },
  );
  assert(quietRes.ok);
  assertEquals(quietRes.deliveryPlan, "queue_after_quiet_hours");

  const cappedDad: MeshMember = { ...DAD, inQuietHours: false, attentionUsedToday: 4, attentionCap: 6 };
  const normalCapped = buildMemberAgentHandoff(
    {
      sender: MOM,
      members: [MOM, cappedDad],
      targetHint: "طارق",
      message: "معلومة عادية",
      priority: "normal",
    },
    { enabled: true },
  );
  assert(normalCapped.ok);
  // Last 2 slots of cap=6 are reserved for high priority -> normal held for digest at used=4
  assertEquals(normalCapped.deliveryPlan, "hold_for_evening_digest");

  const highAllowed = buildMemberAgentHandoff(
    {
      sender: MOM,
      members: [MOM, cappedDad],
      targetHint: "طارق",
      message: "ميعاد الدكتور اتقدّم",
      priority: "high",
    },
    { enabled: true },
  );
  assert(highAllowed.ok);
  assertEquals(highAllowed.deliveryPlan, "deliver_now");
});

Deno.test("child-safety guard blocks minor from sending financial, medical, or alarm overrides to adults", () => {
  for (
    const caseSpec of [
      { handoffKind: "alarm_request" as const, domain: "alarm" as const },
      { handoffKind: "reminder" as const, domain: "financial" as const },
      { handoffKind: "reminder" as const, domain: "medical" as const },
    ]
  ) {
    const res = buildMemberAgentHandoff(
      {
        sender: AHMED_CHILD,
        members: FAMILY,
        targetHint: "موني",
        message: "طلب تعديل",
        handoffKind: caseSpec.handoffKind,
        domain: caseSpec.domain,
      },
      { enabled: true, nowYear: 2026 },
    );
    assertEquals(res.ok, false);
    if (!res.ok) assertEquals(res.reason, "child_override_forbidden");
  }

  // Minor CAN send a normal schedule/general reminder to Mom
  const okRes = buildMemberAgentHandoff(
    {
      sender: AHMED_CHILD,
      members: FAMILY,
      targetHint: "موني",
      message: "عندي رحلة مدرسة بكرة",
      handoffKind: "reminder",
      domain: "schedule",
    },
    { enabled: true, nowYear: 2026 },
  );
  assert(okRes.ok);
});

Deno.test("buildMemberAgentHandoff returns ambiguous_target when two members share a name", () => {
  const ahmed2: MeshMember = { ...AHMED_CHILD, userId: "u-ahmed-2", memberId: "m-ahmed-2" };
  const res = buildMemberAgentHandoff(
    {
      sender: MOM,
      members: [MOM, AHMED_CHILD, ahmed2],
      targetHint: "أحمد",
      message: "ذاكر كويس",
    },
    { enabled: true },
  );
  assertEquals(res.ok, false);
  if (!res.ok) {
    assertEquals(res.reason, "ambiguous_target");
    assertEquals(res.candidates?.length, 2);
  }
});

Deno.test("buildCaretakerBindQuestion generates one concise Arabic question with concrete action chips", () => {
  const q = buildCaretakerBindQuestion(
    {
      kind: "doctor",
      subjectName: "أحمد",
      subjectMemberId: AHMED_CHILD.memberId,
      subjectPersonId: CHILD_PERSON_ID,
      timeLabel: "الساعة ٥",
      hasDriver: true,
    },
    FAMILY,
    { enabled: true, nowYear: 2026 },
  );

  assert(q !== null);
  assertEquals(q.caretakerUserId, MOM.userId);
  assertEquals(
    q.questionAr,
    "أحمد عنده ميعاد دكتور الساعة ٥ — تحبي أفكّره، أظبط له منبه، ولا أبلغ السواق؟",
  );
  assertEquals(
    q.chips.map((c) => c.id),
    ["remind_member", "request_member_alarm", "notify_driver", "skip"],
  );
  assertEquals(q.subjectPersonId, CHILD_PERSON_ID);

  // Without driver on an exam -> no driver chip, father phrasing when only dad is caretaker
  const qDad = buildCaretakerBindQuestion(
    {
      kind: "exam",
      subjectName: "أحمد",
      subjectMemberId: AHMED_CHILD.memberId,
      timeLabel: "بكرة الصبح",
      hasDriver: false,
    },
    [DAD, AHMED_CHILD],
    { enabled: true, nowYear: 2026 },
  );
  assert(qDad !== null);
  assertEquals(qDad.caretakerUserId, DAD.userId);
  assert(qDad.questionAr.includes("تحب أفكّره ولا أظبط له منبه؟"));
  assertEquals(qDad.chips.map((c) => c.id), ["remind_member", "request_member_alarm", "skip"]);
});

Deno.test("suggestCalmMediation flags harsh/blaming text without ever overwriting originalText", () => {
  const harsh = "إنت دايماً بتنسى تجيب دوا أحمد!";
  const res = suggestCalmMediation(harsh);

  assertEquals(res.flagged, true);
  assertEquals(res.originalText, harsh);
  assert(res.suggestedText !== null && res.suggestedText !== harsh);
  assert(res.suggestedText.includes("دوا أحمد"));
  assertEquals(res.requiresExplicitApproval, true);
  assert(res.matchedSignals.includes("blame_generalization"));

  // Constructive message stays unflagged
  const calm = "ممكن تفكّر أحمد بميعاد التمرين الساعة ٦؟";
  const cleanRes = suggestCalmMediation(calm);
  assertEquals(cleanRes.flagged, false);
  assertEquals(cleanRes.suggestedText, null);
  assertEquals(cleanRes.originalText, calm);
});

Deno.test("buildMemberAgentHandoff keeps original message and attaches mediation suggestion for approval", () => {
  const original = "إنت عمرك ما بتفتكر ميعاد مدرسة أحمد";
  const res = buildMemberAgentHandoff(
    {
      sender: MOM,
      members: FAMILY,
      targetHint: "طارق",
      message: original,
    },
    { enabled: true },
  );
  assert(res.ok);
  assertEquals(res.handoff.handoff_kind, "calm_relay");
  assertEquals(res.handoff.payload.message, original); // never silently replaced
  assert(res.handoff.mediation_suggested_text !== null);
  assertEquals(res.requiresSenderApproval, true);
});

Deno.test("validateCrossHomeHandoff allows ONLY shared-child schedule/medicine/school/driver_trip", () => {
  for (const domain of ["child_schedule", "child_medicine", "child_school", "child_driver_trip"]) {
    const ok = validateCrossHomeHandoff({
      fromFamilyId: FAM_A,
      toFamilyId: FAM_B,
      handoffKind: "coparent_sync",
      domain,
      subjectPersonId: CHILD_PERSON_ID,
      hasActiveCustodyLink: true,
    });
    assertEquals(ok.allowed, true);
  }

  // Strictly block financial, personal_memory, general, alarm_request, missing child, missing custody link
  for (const blockedDomain of ["financial", "personal_memory", "general", "alarm"]) {
    const res = validateCrossHomeHandoff({
      fromFamilyId: FAM_A,
      toFamilyId: FAM_B,
      handoffKind: "coparent_sync",
      domain: blockedDomain,
      subjectPersonId: CHILD_PERSON_ID,
      hasActiveCustodyLink: true,
    });
    assertEquals(res.allowed, false);
    if (!res.allowed) assertEquals(res.reason, "blocked_domain");
  }

  const alarmBlocked = validateCrossHomeHandoff({
    fromFamilyId: FAM_A,
    toFamilyId: FAM_B,
    handoffKind: "alarm_request",
    domain: "child_schedule",
    subjectPersonId: CHILD_PERSON_ID,
    hasActiveCustodyLink: true,
  });
  assertEquals(alarmBlocked.allowed, false);
  if (!alarmBlocked.allowed) assertEquals(alarmBlocked.reason, "alarm_cross_home_forbidden");

  // Integrated via buildMemberAgentHandoff across separate homes
  const crossOk = buildMemberAgentHandoff(
    {
      sender: MOM,
      members: [MOM, COPARENT_DAD_HOME_B],
      targetHint: "كريم",
      message: "جرعة مضاد أحمد الساعة ٨ بالليل",
      domain: "child_medicine",
      subjectPersonId: CHILD_PERSON_ID,
      hasActiveCustodyLink: true,
    },
    { enabled: true },
  );
  assert(crossOk.ok);
  assertEquals(crossOk.handoff.cross_home_child_only, true);
  assertEquals(crossOk.handoff.handoff_kind, "coparent_sync");

  const crossFinanceBlocked = buildMemberAgentHandoff(
    {
      sender: MOM,
      members: [MOM, COPARENT_DAD_HOME_B],
      targetHint: "كريم",
      message: "تفاصيل حسابك البنكي",
      domain: "financial",
      subjectPersonId: CHILD_PERSON_ID,
      hasActiveCustodyLink: true,
    },
    { enabled: true },
  );
  assertEquals(crossFinanceBlocked.ok, false);
  if (!crossFinanceBlocked.ok) assertEquals(crossFinanceBlocked.reason, "cross_home_blocked");
});

Deno.test("formatMemberHandoffCopy adapts tone across all 4 age groups with child safety & elder voice-first", () => {
  const sampleHandoff = {
    handoff_kind: "reminder" as const,
    payload: { message: "تجهيز شنطة التمرين الساعة ٥ (تكلفة 200 جنيه عشان الميزانية)" },
  };

  // 1. Child: playful Zado tone + ZERO money/health pressure
  const childProfile: MemberLifeProfile = {
    ageGroup: "child",
    interests: ["كرة قدم", "رسم"],
    needs: ["playful"],
  };
  const childCopy = formatMemberHandoffCopy(childProfile, sampleHandoff);
  assertEquals(childCopy.style, "playful_zado");
  assertEquals(childCopy.sanitizedForChild, true);
  assert(childCopy.textAr.includes("يا بطل"));
  assertEquals(childCopy.textAr.includes("200"), false);
  assertEquals(childCopy.textAr.includes("الميزانية"), false);

  // 2. Teen: brief respectful non-nagging tone
  const teenProfile: MemberLifeProfile = {
    ageGroup: "teen",
    interests: ["برمجة", "تنس"],
    needs: ["study"],
  };
  const teenCopy = formatMemberHandoffCopy(teenProfile, {
    handoff_kind: "reminder",
    payload: { message: "درس الفيزياء الساعة ٦" },
  });
  assertEquals(teenCopy.style, "respectful_brief");
  assertEquals(teenCopy.oneLine, true);
  assert(teenCopy.textAr.includes("تذكير سريع"));

  // 3. Elder: warm calm voice-first phrasing
  const elderProfile: MemberLifeProfile = {
    ageGroup: "elder",
    interests: ["قراءة", "مشي هادي"],
    needs: ["meds", "rest", "voice-first"],
  };
  const elderCopy = formatMemberHandoffCopy(elderProfile, {
    handoff_kind: "reminder",
    payload: { message: "ميعاد دكتور العيون الساعة ١١ الصبح" },
  });
  assertEquals(elderCopy.style, "warm_voice_first");
  assertEquals(elderCopy.voiceFirst, true);
  assert(elderCopy.textAr.includes("بكل هدوء"));
  assert(elderCopy.textAr.includes("بالصوت"));

  // 4. Adult parent: concise 1-line executive card
  const adultProfile: MemberLifeProfile = {
    ageGroup: "adult",
    interests: ["تنظيم"],
    needs: [],
  };
  const adultCopy = formatMemberHandoffCopy(adultProfile, {
    handoff_kind: "appointment_bind",
    payload: { message: "تأكيد توصيلة مدرسة أحمد الساعة ٧:٣٠" },
  });
  assertEquals(adultCopy.style, "executive_card");
  assertEquals(adultCopy.oneLine, true);
  assert(adultCopy.textAr.startsWith("ملخص سريع:"));
});


Deno.test("isMinorMeshMember: the explicit child_mode flag beats the role name; teen and age never infer", () => {
  assertEquals(isMinorMeshMember({ role: "child", childMode: false }, 2026), false);
  assertEquals(isMinorMeshMember({ role: "member", birthYear: 1990, childMode: true }, 2026), true);
  assertEquals(isMinorMeshMember({ role: "child", childMode: null }, 2026), true);
  assertEquals(isMinorMeshMember({ role: "member", memberKind: "teen", birthYear: 2011 }, 2026), false);
});
