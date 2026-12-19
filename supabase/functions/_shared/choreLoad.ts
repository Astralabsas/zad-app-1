// 9.3: ميزان مهام البيت: مين خلّص إيه آخر ٧ أيام ومين عليه إيه دلوقتي. أرقام بس، من غير حكم على حد.
// اللي خلّص المهمة (completed_by) بيتحسبله، مش اللي كانت عليه؛ ولو مش متسجّل بنرجع لصاحبها.
export const LOAD_DEFAULT_MINUTES = 15;

export interface LoadMember { id?: string | null; user_id?: string | null; alias?: string | null }
export interface LoadChore {
  assigned_to: string | null; completed_by: string | null; is_completed: boolean | null; minutes: number | null;
}
export interface ChoreLoad { name: string; me?: true; done_week: number; done_minutes: number; open: number; open_minutes: number }

/** [chores] = المفتوح + اللي خلص في الفترة. فاضي لو أقل من فردين أو مفيش مهام: مفيش ميزان يتقال. */
export function choreLoad(members: readonly LoadMember[], chores: readonly LoadChore[], me: string): ChoreLoad[] {
  if (members.length < 2) return [];
  const rows = new Map<string, ChoreLoad>();
  const byUser = new Map<string, string>();
  for (const m of members) {
    if (!m.id) continue;
    if (m.user_id) byUser.set(m.user_id, m.id);
    rows.set(m.id, {
      name: m.alias?.trim() || "فرد", ...(m.user_id === me ? { me: true as const } : {}),
      done_week: 0, done_minutes: 0, open: 0, open_minutes: 0,
    });
  }
  let counted = 0;
  for (const c of chores) {
    const minutes = c.minutes ?? LOAD_DEFAULT_MINUTES;
    const doer = c.is_completed && c.completed_by ? byUser.get(c.completed_by) : undefined;
    const row = rows.get(doer ?? c.assigned_to ?? "");
    if (!row) continue;
    counted++;
    if (c.is_completed) { row.done_week++; row.done_minutes += minutes; } else { row.open++; row.open_minutes += minutes; }
  }
  if (!counted) return [];
  return [...rows.values()].sort((a, b) => b.done_minutes - a.done_minutes || b.open_minutes - a.open_minutes);
}
