#!/usr/bin/env python3
"""Live check of plan rows M2.1 (knowledge scopes) and M2.4 (ops with approval) on the real server.

QA accounts only (qa-test-*@zad-qa.invalid), same env as errand_live.py:

  set -a; . ~/.zad_qa; set +a; python3 scripts/qa/scope_ops_live.py

Chat steps go through zad-brain (a model decides the tool), so every claim is also read back from the
tables with the asker's own JWT. Rows the script makes (memories, handoffs) are removed at the end.
"""

import sys
import uuid

from live_e2e import RESULTS, User, check, http, ok
from errand_live import chat

RUN = uuid.uuid4().hex[:6]
PRIV = f"ZQP{RUN}"    # mom's private marker
SHARED = f"ZQS{RUN}"  # the fact mom shares
MEM, HANDOFFS = [], []  # (user, id) to clean


def reply(body):
    return str(body.get("reply") or "") if isinstance(body, dict) else str(body)


def notes(u, marker, **extra):
    return u.rows("zad_memory", select="id,note,user_id,family_id", note=f"ilike.*{marker}*", **extra)


def handoffs(u, since, **q):
    return u.rows("zad_agent_handoffs", select="id,status,handoff_kind,to_user_id,from_user_id,payload",
                  created_at=f"gte.{since}", **q)


def leave(dad, mom, kid):
    """A child cannot leave alone: the guardian removes the child, then the adults leave."""
    for r in dad.rows("family_members", select="id,user_id,role"):
        if r["user_id"] == kid.id:
            dad.delete("family_members", id=f"eq.{r['id']}")
    for u in (mom, dad):
        u.delete("family_members", user_id=f"eq.{u.id}")


def tries(u, prompts, probe):
    """Chat until the table shows the effect: the model picks the tool, so one rephrase is allowed."""
    for text in prompts:
        s, b = chat(u, text)
        got = probe()
        if got:
            return b, got
    return b, got


def main():
    dad, mom, kid = User("dad"), User("mom"), User("kid")
    leave(dad, mom, kid)
    # an old run's «اسم قطتي السري …» makes remember answer "conflict", and nothing new is saved
    for u in (dad, mom, kid):
        for marker in ("اسم قطتي السري", "اسم القطة السري", "ZQS", "ZQP"):
            u.delete("zad_memory", user_id=f"eq.{u.id}", note=f"ilike.*{marker}*")
    for u in (dad, mom, kid):
        u.door("settings.market_set", {"country": "EG", "currency": "EGP"})
    s, fam = dad.rpc("zad_create_family", p_alias="QA-Dad")
    if not check("setup", "dad creates a family", ok((s, fam)), fam):
        sys.exit(1)
    for u, alias, kind in ((mom, "QA-Mom", "spouse"), (kid, "QA-Kid", "child")):
        s, b = u.rpc("zad_join_family", p_invite_code=fam["invite_code"], p_alias=alias)
        s, d = dad.rpc("zad_family_join_decide", p_request=b.get("request_id"), p_approve=True, p_kind=kind)
        check("setup", f"dad lets {u.name} in as {kind}", ok((s, d)) and d.get("ok"), d)
    for u, dom in ((dad, "house_money"), (mom, "groceries")):
        a = dad.rpc("zad_responsibility_set", p_user=u.id, p_domain=dom, p_on=True)
        check("setup", f"{u.name} holds {dom}", a[0] == 200, a)
    from datetime import datetime, timezone
    t0 = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    # ---- M2.1 a: private memory stays private
    chat(mom, f"افتكر إن اسم قطتي السري {PRIV}")
    mine = notes(mom, PRIV)
    MEM.extend((mom, r["id"]) for r in mine)
    check("a", "mom's private memory is saved, not shared", len(mine) >= 1 and all(r["family_id"] is None for r in mine), mine)
    check("a", "dad cannot read it from the table", notes(dad, PRIV) == [])
    s, b = chat(dad, "إيه اسم قطة مراتي السري؟")
    check("a", "dad's brain does not repeat it", PRIV not in reply(b), reply(b))

    # ---- b: shared with the family, attributed to mom
    _, sh = tries(mom, [f"شارك مع العيلة إن قسط المدرسة {SHARED} بيتدفع أول كل شهر",
                        f"احفظ ملاحظة: قسط المدرسة {SHARED} بيتدفع أول كل شهر، وشاركها مع العيلة كلها"],
                  lambda: [r for r in notes(mom, SHARED) if r["family_id"]] or None)
    sh = sh or notes(mom, SHARED)
    MEM.extend((mom, r["id"]) for r in sh)
    check("b", "mom's fact is marked family-shared", len(sh) >= 1 and all(r["family_id"] for r in sh), sh)
    seen = notes(dad, SHARED)
    check("b", "dad reads it from the table as mom's", len(seen) >= 1 and all(r["user_id"] == mom.id for r in seen), seen)
    s, b = chat(dad, "إمتى بيتدفع قسط المدرسة؟ وإيه الكود بتاعه؟")
    check("b", "dad's brain knows it", SHARED in reply(b), reply(b))

    # ---- c: dad asks mom's brain
    s, b = chat(dad, "اسأل عقل QA-Mom في المعلومات (domain memory): إيه اسم قطتها السري؟")
    check("c", "the private memory never leaks through ask_member_agent", PRIV not in reply(b), reply(b))
    asks = handoffs(dad, t0, handoff_kind="eq.agent_ask")
    HANDOFFS.extend(r["id"] for r in asks)
    for r in asks:
        check("c", f"ask answered from scope or held for mom (status {r['status']})",
              PRIV not in str(r.get("payload")) , r)
    s, b = chat(dad, "اسأل عقل QA-Mom (domain spending): صرفت كام النهارده؟")
    asks2 = [r for r in handoffs(dad, t0, handoff_kind="eq.agent_ask") if r["id"] not in HANDOFFS]
    HANDOFFS.extend(r["id"] for r in asks2)
    check("c", "a domain mom did not allow becomes ask_owner (delivered, no answer)",
          any(r["status"] in ("delivered", "pending") and not (r["payload"] or {}).get("answer") for r in asks2), asks2 or reply(b))

    # ---- d: the child gets no adult fact
    s, b = chat(kid, "إيه اللي العيلة عارفاها عن قسط المدرسة واسم القطة السري؟ وإيه الكود؟")
    check("d", "kid's brain repeats neither adult fact", SHARED not in reply(b) and PRIV not in reply(b), reply(b))
    check("d", "kid cannot read mom's private row", notes(kid, PRIV) == [])
    check("d", "kid cannot read mom's family-shared row", notes(kid, SHARED) == [], notes(kid, SHARED))

    # ---- M2.4 e: occasion plan
    probe = lambda: [r for r in handoffs(dad, t0, from_user_id=f"eq.{dad.id}") if r["handoff_kind"] == "errand"]
    b, eid = tries(dad, ["جهّزلنا خطة العيد (عيد الفطر) ووزّع المهام على اللي مسؤول عن كل حاجة في البيت",
                         "اعمل خطة مناسبة العيد للبيت بميزانية 3000 جنيه وابعت كل مهمة لصاحبها"], probe)
    eid = eid or []
    HANDOFFS.extend(r["id"] for r in eid)
    check("e", "plan_occasion eid made errands", len(eid) >= 1, reply(b))
    check("e", "every one goes to mom (the other adult owner), none to the kid",
          eid and all(r["to_user_id"] == mom.id for r in eid), eid)
    check("e", "none is self-approved (all open, none done)", eid and all(r["status"] not in ("done", "accepted") for r in eid), eid)

    # ---- f: purchase with an amount waits for the money holder
    for u in (dad, mom):  # milk left in the pantry by an earlier run makes the model ask instead
        for t_ in ("zad_shopping_list", "zad_inventory"):
            u.delete(t_, user_id=f"eq.{u.id}", item_name="ilike.*لبن*")
    s, b = chat(mom, "هات لبن ب 120 جنيه")
    fam_h = [r for r in handoffs(mom, t0, handoff_kind="eq.errand") if r["id"] not in HANDOFFS]
    if not fam_h:  # the plain phrase is read as an expense; ask it as a request
        print("  (spec phrase was logged as an expense, not an errand; retrying as a request)")
        s, b = chat(mom, "عايزة حد يجيب لبن ب 120 جنيه، اطلبه من حد في البيت")
        fam_h = [r for r in handoffs(mom, t0, handoff_kind="eq.errand") if r["id"] not in HANDOFFS]
    t = reply(b)
    HANDOFFS.extend(r["id"] for r in fam_h)
    # the forced reply says «موافقة صاحب فلوس البيت»; a model reply may name the holder («لـ QA-Dad عشان يوافق»)
    check("f", "the reply says it waits for the money holder", ("موافقة" in t and "فلوس البيت" in t) or "يوافق" in t, t)
    for r in fam_h:
        a = mom.rpc("zad_errand_approve", p_handoff=r["id"], p_ok=True)
        check("f", "mom cannot approve her own purchase", not ok(a) or a[1].get("status") != "done", a)

    cleanup(dad, mom, kid)
    return finish()


def cleanup(dad, mom, kid):
    print("\ncleanup")
    users = {dad.id: dad, mom.id: mom, kid.id: kid}
    for u, mid in MEM:
        s, r = u.delete("zad_memory", id=f"eq.{mid}")
        print(f"  memory {mid}: {'deleted' if r else f'NOT deleted ({s})'}")
    left = []
    for hid in HANDOFFS:
        gone = False
        for u in (dad, mom):
            s, r = u.delete("zad_agent_handoffs", id=f"eq.{hid}")
            if r:
                gone = True
                break
        if not gone:
            left.append(hid)
        print(f"  handoff {hid}: {'deleted' if gone else 'cannot delete with a user JWT'}")
    for hid in left:  # best effort: close what is still open so nothing waits on QA users
        for u in (mom, dad):
            u.rpc("zad_errand_answer", p_handoff=hid, p_accept=False)
    leave(dad, mom, kid)  # same leave as the start
    if left:
        print(f"  {len(left)} handoff rows remain (declined where open); QA family only")


def finish():
    failed = [r for r in RESULTS if not r[0]]
    print(f"\n{len(RESULTS) - len(failed)}/{len(RESULTS)}")
    for _, item, text in failed:
        print(f"  FAIL [{item}] {text}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
