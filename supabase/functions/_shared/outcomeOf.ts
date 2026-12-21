import type { Done } from "./outcomeLesson.ts";

export interface HandoffRow {
  kind: string;
  status: string;
  created_at: string;
  updated_at?: string | null;
}

export function handoffOutcome(r: HandoffRow): Done | null {
  let domain: string;
  if (r.kind === "errand") {
    domain = "المشاوير";
  } else if (r.kind === "reminder") {
    domain = "التذكير";
  } else {
    return null;
  }

  let outcome: "good" | "bad";
  if (r.status === "done") {
    outcome = "good";
  } else if (
    r.status === "declined" ||
    r.status === "expired" ||
    r.status === "failed" ||
    r.status === "cancelled"
  ) {
    outcome = "bad";
  } else if (
    r.status === "accepted" ||
    r.status === "pending" ||
    r.status === "sent"
  ) {
    return null;
  } else {
    return null;
  }

  let at: string | null = null;
  if (r.updated_at && !isNaN(Date.parse(r.updated_at))) {
    at = r.updated_at;
  } else if (r.created_at && !isNaN(Date.parse(r.created_at))) {
    at = r.created_at;
  }

  if (!at) return null;

  return {
    domain,
    outcome,
    at,
  };
}
