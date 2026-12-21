#!/usr/bin/env python3
"""Live check of slice 1, «محتاجين لبن», on the real server (plan M1.4 / M1.8).

Same throwaway accounts and env as live_e2e.py (qa-test-*@zad-qa.invalid only):

  set -a; . ~/.zad_qa; set +a; python3 scripts/qa/errand_live.py

Dad asks Zad in chat, the server picks mom, mom accepts and buys with house
money, dad approves, the house pantry gets the milk, and a second ask is
caught by the pantry. One chat turn per ask, so two model calls in all. It
writes rows under the QA accounts only and leaves the family at the end.
"""

import sys
import uuid

from live_e2e import RESULTS, User, check, http, ok

MILK = "لبن"


def chat(u, text):
    status, body = http("POST", "/functions/v1/zad-brain", u.token,
                        {"action": "agent_turn", "message": text, "language": "ar", "history": []})
    reply = body.get("reply") or body.get("text") or body.get("message") if isinstance(body, dict) else body
    print(f"  {u.name} > {text}\n  zad > {str(reply)[:300]}")
    return status, body


def inbox(u):
    status, body = u.rpc("zad_errand_inbox")
    return body if status == 200 and isinstance(body, list) else []


def mine(u, status=None):
    return [e for e in inbox(u) if status is None or e.get("status") in status]


def main():
    dad, mom, kid = User("dad"), User("mom"), User("kid")
    for u in (kid, mom, dad):  # leave any family from an earlier run
        u.delete("family_members", user_id=f"eq.{u.id}")
    for u in (dad, mom):  # milk left on the list or in the pantry by an earlier run
        for t in ("zad_shopping_list", "zad_inventory"):
            u.delete(t, user_id=f"eq.{u.id}", item_name=f"ilike.*{MILK}*")
    for u in (dad, mom, kid):
        u.door("settings.market_set", {"country": "EG", "currency": "EGP"})

    s, fam = dad.rpc("zad_create_family", p_alias="QA-Dad")
    if not check("setup", "dad creates a family", ok((s, fam)), fam):
        sys.exit(1)
    for u, alias, kind in ((mom, "QA-Mom", "spouse"), (kid, "QA-Kid", "child")):
        s, b = u.rpc("zad_join_family", p_invite_code=fam["invite_code"], p_alias=alias)
        check("setup", f"{u.name} asks to join", ok((s, b)), b)
        # joining by code waits for an admin (join_with_consent); the kind sets the role
        s, d = dad.rpc("zad_family_join_decide", p_request=b.get("request_id"), p_approve=True, p_kind=kind)
        check("setup", f"dad lets {u.name} in as {kind}", ok((s, d)) and d.get("ok"), d)
    a = dad.rpc("zad_responsibility_set", p_user=dad.id, p_domain="house_money", p_on=True)
    check("setup", "dad holds house money", ok(a), a)

    # 1. The ask goes to the only other adult, never to the child.
    s, body = chat(dad, f"محتاجين {MILK}، حد يجيبه وهو راجع")
    check("1", "chat turn answered", s == 200, body)
    sent = mine(mom, ("pending", "delivered"))
    check("1", "mom got the errand", len(sent) == 1, inbox(mom))
    check("3", "the child got nothing", mine(kid) == [], inbox(kid))
    if not sent:
        return finish()
    h = sent[0]["id"]

    # 2. Mom accepts and buys with house money: dad must approve.
    a = mom.rpc("zad_errand_answer", p_handoff=h, p_accept=True)
    check("1", "mom accepts", ok(a) and a[1].get("status") == "accepted", a)
    a = mom.rpc("zad_errand_done", p_handoff=h, p_paid_from="house", p_amount=40, p_item=MILK, p_qty=1)
    check("5", "house money waits for the holder", ok(a) and a[1].get("status") == "awaiting_approval", a)
    a = mom.rpc("zad_errand_approve", p_handoff=h, p_ok=True)
    check("11", "mom cannot approve her own house spend", not ok(a) or a[1].get("status") != "done", a)
    a = dad.rpc("zad_errand_approve", p_handoff=h, p_ok=True)
    check("5", "dad approves, errand done", ok(a), a)
    a = dad.rpc("zad_errand_approve", p_handoff=h, p_ok=True)
    check("10", "a second approve changes nothing", ok(a) and a[1].get("already") is True, a)

    done = [e for e in inbox(dad) if e.get("id") == h]
    check("1", "dad sees it done", done and done[0].get("status") == "done", done)
    log = dad.rows("zad_errand_log", handoff_id=f"eq.{h}", select="to_status", order="id")
    check("1", "every step is in the log", [r["to_status"] for r in log][-1:] == ["done"], log)
    pantry = dad.rows("zad_inventory", select="item_name,quantity,user_id",
                      item_name=f"ilike.*{MILK}*")
    check("8", "dad sees the milk mom bought in the pantry", any(r.get("user_id") == mom.id for r in pantry), pantry)

    # 3. Asking again: the pantry has it, so Zad asks instead of sending.
    s, body = chat(dad, f"محتاجين {MILK}")
    check("2", "second ask sends no new errand", mine(mom, ("pending", "delivered")) == [], inbox(mom))

    # M1.7: an adult's private space is hers alone, the family admin included.
    s, row = mom.insert("zad_private_rows", {"id": str(uuid.uuid4()), "blob": "UUEtcHJpdmF0ZS1zcGFjZS1jaGVjay0wMDAwMDAwMDAwMDAwMDAw"})
    rid = row[0]["id"] if s == 201 and row else None
    check("M1.7", "mom saves a private row", rid is not None, row)
    check("M1.7", "mom reads it back", len(mom.rows("zad_private_rows", id=f"eq.{rid}")) == 1)
    for u in (dad, kid):
        check("M1.7", f"{u.name} cannot read mom's private row", u.rows("zad_private_rows", id=f"eq.{rid}") == [])
        check("M1.7", f"{u.name} cannot delete it", u.delete("zad_private_rows", id=f"eq.{rid}")[1] == [])
    mom.delete("zad_private_rows", id=f"eq.{rid}")
    return finish()


def finish():
    failed = [r for r in RESULTS if not r[0]]
    print(f"\n{len(RESULTS) - len(failed)} passed, {len(failed)} failed")
    for _, item, text in failed:
        print(f"  FAIL [{item}] {text}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
