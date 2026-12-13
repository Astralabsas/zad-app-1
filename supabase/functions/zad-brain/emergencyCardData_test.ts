import { assertEquals } from "jsr:@std/assert@1";
import { emergencyCardData, type EmergencyPort } from "./emergencyCardData.ts";

const ME = "me", MUM = "mum", DAD = "dad";
function port(grants: string[]): EmergencyPort {
  return {
    country: async () => "eg",
    members: async () => [{ user_id: MUM, alias: "ماما" }, { user_id: DAD, alias: "بابا" }],
    shareGranted: async (o) => grants.includes(o),
    medicines: async (ids) => [
      { user_id: ME, name: "فيتامين د", dosage: null, dose_times: null, for_person: null },
      { user_id: ME, name: "شراب كحة", dosage: "5ml", dose_times: "20:00", for_person: "عمر" },
      { user_id: MUM, name: "كونكور", dosage: "5mg", dose_times: "09:00", for_person: null },
      { user_id: DAD, name: "أنسولين", dosage: null, dose_times: null, for_person: null },
    ].filter((m) => ids.includes(m.user_id)),
    health: async (ids) => [
      { user_id: ME, condition: "allergy", note: "بنسلين" },
      { user_id: MUM, condition: "hypertension", note: null },
      { user_id: DAD, condition: "diabetes", note: null },
    ].filter((h) => ids.includes(h.user_id)),
    glucose: async (ids) => [{ user_id: MUM, emergency_phone: " 0100 ", doctor_phone: null }].filter((g) => ids.includes(g.user_id)),
  };
}

Deno.test("emergency card data: only members who shared medicines appear, with their conditions and phones", async () => {
  const d = await emergencyCardData(port([MUM]), ME, Date.parse("2026-12-13T00:00:00Z"));
  assertEquals(d.ambulance, "123");
  assertEquals(d.people.map((p) => p.person), ["أنا", "عمر", "ماما"]);
  assertEquals(d.people[0].conditions, [{ condition: "allergy", note: "بنسلين" }]);
  assertEquals(d.people[0].medicines.map((m) => m.name), ["فيتامين د"]);
  assertEquals(d.people[1].medicines.map((m) => m.name), ["شراب كحة"]);
  assertEquals(d.people[2].phones, [{ label: "emergency", number: "0100" }]);
});

Deno.test("emergency card data: a member who has not shared never leaks (no medicines, no conditions)", async () => {
  const d = await emergencyCardData(port([]), ME);
  assertEquals(d.people.map((p) => p.person), ["أنا", "عمر"]);
  assertEquals(JSON.stringify(d).includes("أنسولين"), false);
  assertEquals(JSON.stringify(d).includes("diabetes"), false);
});

Deno.test("emergency card data: unknown country has no ambulance number", async () => {
  const p = port([]); p.country = async () => "XX";
  assertEquals((await emergencyCardData(p, ME)).ambulance, null);
});
