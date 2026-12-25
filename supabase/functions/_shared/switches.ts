// Feature switches that ship with the code: change a line here and merge.
// They are not Supabase secrets because the project is at the 100-secret limit. A secret with the same name
// still wins, so a switch can also be set by hand.
export const SWITCHES: Readonly<Record<string, "0" | "1">> = {
  ZAD_FAMILY_MESH: "1",
  ZAD_FAMILY_THANKS: "1",
  ZAD_RULE_GREETINGS: "1",
};

export const switchOn = (name: string): boolean => (Deno.env.get(name) ?? SWITCHES[name]) === "1";
