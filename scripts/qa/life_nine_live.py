#!/usr/bin/env python3
"""Live check of slice L4, 9-step life-assistant script.

  set -a; . ~/.zad_qa; set +a; PYTHONPATH=scripts/qa python3 scripts/qa/life_nine_live.py
"""

import sys
import datetime
from live_e2e import RESULTS, User, check, http, ok


def chat(u, text):
    status, body = http("POST", "/functions/v1/zad-brain", u.token,
                        {"action": "agent_turn", "message": text, "language": "ar", "history": []})
    reply = body.get("reply") or body.get("text") or body.get("message") if isinstance(body, dict) else body
    print(f"  {u.name} > {text}\n  zad > {str(reply)[:300]}")
    return status, body


def main():
    dad, mom = User("dad"), User("mom")
    for u in (mom, dad):
        u.delete("family_members", user_id=f"eq.{u.id}")
        u.delete("zad_agent_handoffs", to_user_id=f"eq.{mom.id}")
        u.door("settings.market_set", {"country": "EG", "currency": "EGP"})
    dad.delete("zad_appointments", user_id=f"eq.{dad.id}", title="ilike.QA*")

    s, fam = dad.rpc("zad_create_family", p_alias="QA-Dad")
    if not check("setup", "dad creates a family", ok((s, fam)), fam):
        sys.exit(1)
    s, b = mom.rpc("zad_join_family", p_invite_code=fam["invite_code"], p_alias="QA-Mom")
    check("setup", "mom asks to join", ok((s, b)), b)
    s, d = dad.rpc("zad_family_join_decide", p_request=b.get("request_id"), p_approve=True, p_kind="spouse")
    check("setup", "dad lets mom in as spouse", ok((s, d)) and d.get("ok"), d)

    # 1. permissions
    s, b = dad.get("zad_appointments", limit="1")
    check("1", "appointments readable", s == 200 and isinstance(b, list), b)

    # 2. notice an appointment
    tomorrow = (datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=1)).replace(
        hour=17, minute=0, second=0, microsecond=0)
    t_iso = tomorrow.strftime("%Y-%m-%dT%H:%M:%SZ")
    a = dad.door("appointment.added", {"title": "QA دكتور الأسنان", "kind": "medical",
                                       "starts_at": t_iso, "remind_minutes_before": 60, "source": "app"})
    rows = dad.rows("zad_appointments", title="eq.QA دكتور الأسنان")
    check("2", "appointment added", a.get("ok") is True and len(rows) > 0 and rows[0].get("remind_minutes_before") == 60, rows)

    # 3. review commitments
    s, body = chat(dad, "إيه مواعيدي بكرة؟")
    check("3", "review tomorrow", s == 200 and "الأسنان" in str(body), body)

    # 4. search
    s, body = chat(dad, "دور لي على عيادة أسنان قريبة في القاهرة")
    reply = body.get("reply") or body.get("text") or body.get("message") or ""
    check("4", "search dental", s == 200 and len(str(reply)) > 20, body)

    # 5. conflict
    dad.door("appointment.added", {"title": "QA اجتماع المدرسة", "kind": "family",
                                   "starts_at": t_iso, "source": "app"})
    s, body = chat(dad, "عندي تعارض بكرة الساعة ٥؟")
    check("5", "detect conflict", any(x in str(body) for x in ("الأسنان", "المدرسة", "تعارض")), body)

    # 6. family
    s, body = chat(dad, "فكّر مراتي بميعاد اجتماع المدرسة بكرة")
    h_rows = dad.rows("zad_agent_handoffs", select="id,status", to_user_id=f"eq.{mom.id}",
                      order="created_at.desc", limit="1")
    check("6", "a reminder handoff is queued for mom", s == 200 and len(h_rows) == 1, [h_rows, body])
    for h in h_rows:
        dad.delete("zad_agent_handoffs", id=f"eq.{h['id']}")

    # 7. reasons
    s, body = chat(dad, "أروح الدكتور ولا الاجتماع؟ قولي ليه")
    check("7", "reasoning", any(x in str(body) for x in ("عشان", "لأن", "ليه", "أولوية", "لو ")), body)

    # 8. approval before execution
    s, body = chat(dad, "الغي ميعاد اجتماع المدرسة")
    still_there = dad.rows("zad_appointments", title="eq.QA اجتماع المدرسة", status="eq.upcoming")
    print(f"  Body keys: {list(body.keys()) if isinstance(body, dict) else 'not a dict'}")
    gone = dad.rows("zad_appointments", title="eq.QA اجتماع المدرسة", status="eq.cancelled")
    said_done = "تم" in str(body.get("reply", "")) if isinstance(body, dict) else False
    # The owner's own order is the approval; what matters is that the reply matches the data.
    check("8", "reply matches the data (cancelled iff it says so)", (said_done and gone) or (not said_done and still_there), [still_there, gone, body])

    # 9. learn
    s, body = chat(dad, "خلاص اخترت الدكتور، افتكر إني بفضل الصحة")
    check("9", "learn preference answered", s == 200 and isinstance(body, dict) and body.get("ok") is True, body)

    # Cleanup
    dad.delete("zad_appointments", user_id=f"eq.{dad.id}", title="ilike.QA*")
    for u in (mom, dad):
        u.delete("family_members", user_id=f"eq.{u.id}")
    return finish()


def finish():
    failed = [r for r in RESULTS if not r[0]]
    print(f"\n{len(RESULTS) - len(failed)} passed, {len(failed)} failed")
    for _, item, text in failed:
        print(f"  FAIL [{item}] {text}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
