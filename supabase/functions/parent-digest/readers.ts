export type DigestMember = { role: string | null; member_kind: string | null };

/** Who gets the weekly report on a child's spending: the family's admin, a parent or a spouse. A member the family
 * named as a relative, an elder or anyone else does not. One with no kind yet still does: it is usually the second
 * parent, who joined by code. */
export const readsChildReport = (m: DigestMember): boolean =>
  m.role !== "child" &&
  (m.role === "admin" || m.member_kind === null || m.member_kind === "parent" || m.member_kind === "spouse");
