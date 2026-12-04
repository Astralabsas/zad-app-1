#!/usr/bin/env python3
"""Live end-to-end check of the server side of docs/agent/ZAD_REMAINING.md.

Runs against a real Supabase project with FOUR THROWAWAY accounts only, each
acting through its own JWT, calling the same RPCs, tables and door the app
calls. No cron endpoint, no admin function, no service key.

  ZAD_QA_URL=https://<ref>.supabase.co ZAD_QA_KEY=<publishable key> \
  ZAD_QA_PW=<password> python3 scripts/qa/live_e2e.py [--wait]

--wait adds about 19 minutes: the server's own minute cron then writes the
"15 minutes with no confirmation" moments, which each recipient reads back with
their own JWT (items 1, 3, 5). The accounts must be qa-test-{dad,mom,kid,other}
at @zad-qa.invalid; anything else is refused.
"""

import json
import math
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

URL = os.environ["ZAD_QA_URL"].rstrip("/")
KEY = os.environ["ZAD_QA_KEY"]
PW = os.environ["ZAD_QA_PW"]
DOMAIN = "zad-qa.invalid"
RUN = uuid.uuid4().hex[:6]
MARKET_TZ = ZoneInfo("Africa/Cairo")

RESULTS = []  # (ok, item, text)
CREATED = []  # what a cleanup has to find


def http(method, path, token=None, body=None, headers=None):
    h = {"apikey": KEY, "Content-Type": "application/json",
         "Authorization": "Bearer " + (token or KEY)}
    h.update(headers or {})
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(URL + path, data=data, headers=h, method=method)
    for attempt in (1, 2, 3):
        try:
            with urllib.request.urlopen(req, timeout=60) as res:
                raw = res.read().decode()
                return res.status, (json.loads(raw) if raw else None)
        except urllib.error.HTTPError as e:
            raw = e.read().decode()
            try:
                return e.code, json.loads(raw)
            except ValueError:
                return e.code, raw
        except (urllib.error.URLError, TimeoutError):
            # Reads only are safe to repeat.
            if method != "GET" or attempt == 3:
                raise
            time.sleep(2)


class User:
    def __init__(self, name):
        self.name = name
        status, body = http("POST", "/auth/v1/token?grant_type=password", body={
            "email": f"qa-test-{name}@{DOMAIN}", "password": PW})
        if status != 200:
            sys.exit(f"sign-in failed for {name}: {status} {body}")
        self.token = body["access_token"]
        self.id = body["user"]["id"]
        if not body["user"]["email"].endswith("@" + DOMAIN):
            sys.exit("refusing to run on a non-QA account")
        self.member = None

    def rpc(self, fn, **params):
        return http("POST", f"/rest/v1/rpc/{fn}", self.token, params)

    def get(self, table, **query):
        return http("GET", f"/rest/v1/{table}?" + urllib.parse.urlencode(query), self.token)

    def rows(self, table, **query):
        status, body = self.get(table, **query)
        return body if status == 200 and isinstance(body, list) else []

    def insert(self, table, row, prefer="return=representation"):
        return http("POST", f"/rest/v1/{table}", self.token, row, {"Prefer": prefer})

    def patch(self, table, row, **query):
        return http("PATCH", f"/rest/v1/{table}?" + urllib.parse.urlencode(query),
                    self.token, row, {"Prefer": "return=representation"})

    def delete(self, table, **query):
        return http("DELETE", f"/rest/v1/{table}?" + urllib.parse.urlencode(query),
                    self.token, None, {"Prefer": "return=representation"})

    def door(self, kind, payload, event=None, occurred=None):
        params = {"p_kind": kind, "p_client_event_id": event or f"qa:{uuid.uuid4()}",
                  "p_payload": payload}
        if occurred:
            params["p_occurred_at"] = occurred
        status, body = self.rpc("zad_commit_my_intent", **params)
        return body if isinstance(body, dict) else {"ok": False, "status": status, "body": body}


def check(item, text, cond, got=None):
    RESULTS.append((bool(cond), item, text))
    line = f"{'PASS' if cond else 'FAIL'}  [{item}] {text}"
    if not cond:
        line += "  -> got: " + json.dumps(got, ensure_ascii=False, default=str)[:600]
    print(line, flush=True)
    return bool(cond)


def ok(answer):
    """(status, body) of an RPC that answered ok:true."""
    status, body = answer
    return status == 200 and isinstance(body, dict) and body.get("ok") is True


def refused(answer, reason=None):
    """An RPC or door refusal, or an HTTP error, optionally naming the reason."""
    status, body = answer if isinstance(answer, tuple) else (200, answer)
    text = json.dumps(body, ensure_ascii=False)
    bad = status >= 400 or (isinstance(body, dict) and body.get("ok") is False)
    return bad and (reason is None or reason in text)


def iso(dt):
    return dt.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def now():
    return datetime.now(timezone.utc)


# ---------------------------------------------------------------- scenario

def reset(users):
    """Leaves any family from an earlier run (the app's own 'leave')."""
    for name in ("kid", "mom", "other", "dad"):
        u = users[name]
        u.delete("family_members", user_id=f"eq.{u.id}")


def setup(dad, mom, kid, other):
    # Out of crowd data before anything else is written: real users read it.
    for u in (dad, mom, kid, other):
        u.rpc("zad_set_crowd_sharing", p_on=False)

    for u in (dad, mom, kid, other):
        a = u.door("settings.market_set", {"country": "EG", "currency": "EGP"})
        check("setup", f"{u.name}: market set through the door", a.get("ok"), a)

    status, fam = dad.rpc("zad_create_family", p_alias="QA-Dad")
    check("setup", "dad creates a family", ok((status, fam)), fam)
    dad.family, dad.member, code = fam["family_id"], fam["member_id"], fam["invite_code"]
    CREATED.append(f"family_groups {dad.family} (dad, mom, kid)")

    for u, alias in ((mom, "QA-Mom"), (kid, "QA-Kid")):
        status, body = u.rpc("zad_join_family", p_invite_code=code, p_alias=alias)
        check("setup", f"{u.name} joins dad's family", ok((status, body)), body)
        u.family, u.member = body.get("family_id"), body.get("member_id")

    status, body = other.rpc("zad_create_family", p_alias="QA-Other")
    check("setup", "other creates a second family", ok((status, body)), body)
    other.family, other.member = body["family_id"], body["member_id"]
    CREATED.append(f"family_groups {other.family} (other)")

    a = mom.patch("family_members", {"role": "child"}, id=f"eq.{kid.member}")
    check("1", "a non-admin cannot change a member's role", a[0] >= 400 or a[1] == [], a)
    a = dad.patch("family_members", {"role": "child"}, id=f"eq.{kid.member}")
    check("1", "admin marks the kid as child", a[0] == 200 and a[1] and a[1][0]["role"] == "child", a)
    a = dad.rpc("zad_family_set_member_traits", p_family=dad.family, p_member=kid.member,
                p_kind="child", p_birth_year=now().year - 10)
    check("1", "admin sets kid's kind and birth year", ok(a), a)
    a = dad.rpc("zad_family_set_member_traits", p_family=dad.family, p_member=mom.member,
                p_kind="spouse")
    check("setup", "admin marks mom as spouse", ok(a), a)
    a = kid.patch("family_members", {"role": "admin"}, id=f"eq.{kid.member}")
    check("1", "the child cannot promote itself", a[0] >= 400 or a[1] == [], a)

    rows = other.rows("family_members", family_id=f"eq.{dad.family}")
    check("privacy", "other family reads no member of dad's family", rows == [], rows)
    rows = other.rows("family_groups", id=f"eq.{dad.family}")
    check("privacy", "other family cannot read dad's invite code", rows == [], rows)


def item_crowd(dad, mom):
    a = dad.rpc("zad_crowd_sharing")
    check("8", "switch reads off after opting out", a == (200, False), a)
    a = dad.rpc("zad_set_crowd_sharing", p_on=True)
    check("8", "switch turns on", a == (200, True) and dad.rpc("zad_crowd_sharing") == (200, True), a)
    check("8", "switch is per account (mom still off)", mom.rpc("zad_crowd_sharing") == (200, False))
    a = dad.rpc("zad_set_crowd_sharing", p_on=False)
    check("8", "switch turns off again", a == (200, False) and dad.rpc("zad_crowd_sharing") == (200, False), a)
    a = http("POST", "/rest/v1/rpc/zad_crowd_sharing", body={})
    check("8", "anonymous cannot read the switch", a[0] >= 400, a)
    a = dad.get("zad_crowd_optouts", select="*")
    check("8", "opt-out table is not readable directly", a[0] >= 400 or a[1] == [], a)


def item_stock(dad, mom, kid, other):
    for u, name, qty in ((dad, "QArice", 3), (mom, "QAsugar", 2), (kid, "QAjuice", 1)):
        item = str(uuid.uuid4())
        a = u.door("inventory.added", {"item_id": item, "item_name": f"{name}-{RUN}",
                                       "quantity": qty, "category": "البقالة"})
        check("14", f"{u.name} adds a pantry item through the door", a.get("ok"), a)
        CREATED.append(f"zad_inventory {item} ({u.name})")
    status, view = dad.rpc("zad_view_family_stock")
    members = {m["user_id"] for m in (view or {}).get("members", [])} if status == 200 else set()
    check("14", "dad's family stock counts all three owners",
          ok((status, view)) and {dad.id, mom.id, kid.id} <= members and view["items"] >= 3, view)
    names = [r["item_name"] for r in dad.rows("zad_inventory", select="item_name")]
    check("14", "dad reads the family's item names (shared pantry)",
          all(any(n.startswith(p) for n in names) for p in ("QArice", "QAsugar", "QAjuice")), names)
    a = kid.rpc("zad_view_family_stock")
    check("14", "a child is refused the family stock view", refused(a, "minor_no_access"), a)
    rows = other.rows("zad_inventory", select="item_name,user_id")
    check("14", "other family sees none of the pantry",
          not [r for r in rows if r["user_id"] in (dad.id, mom.id, kid.id)], rows)
    status, view = other.rpc("zad_view_family_stock")
    check("14", "other family's stock view does not include dad's home",
          status == 200 and RUN not in json.dumps(view), view)
    status, view = dad.rpc("zad_view_remote_member", p_subject=kid.id)
    check("14", "admin opens the child's view (stock section)",
          ok((status, view)) and "stock" in json.dumps(view), view)
    a = mom.rpc("zad_view_remote_member", p_subject=kid.id)
    check("14", "a non-guardian adult cannot open the child's view", refused(a, "member_not_found"), a)
    a = other.rpc("zad_view_remote_member", p_subject=dad.id)
    check("14", "other family cannot open dad's view", refused(a, "member_not_found"), a)
    status, view = mom.rpc("zad_view_remote_member", p_subject=dad.id)
    check("14", "an adult sees another adult's spending only by consent (locked)",
          ok((status, view)) and "spending" not in view["sections"]
          and "spending" in view["locked"] and view["spending"] is None, view)


def item_traits(dad, mom, kid, other):
    # A second run starts from the same blank answers as the first.
    mom.rpc("zad_member_trait_consent_set", p_status="clear")
    status, mine = mom.rpc("zad_member_traits")
    for t in (mine or {}).get("muted", []):
        mom.rpc("zad_member_trait_verdict", p_member=None, p_key=t["key"], p_verdict="clear")

    # Behaviour for mom to be inferred from: five expenses in one category.
    for i in range(5):
        tx = str(uuid.uuid4())
        a = mom.door("money.logged", {"item_id": tx, "amount": 10 + i, "title": f"QA meal {RUN}",
                                      "category": "المطاعم", "txn_kind": "expense",
                                      "merchant_name": f"QACafe{RUN}"})
        if not a.get("ok"):
            check("7.1", "mom logs an expense through the door", False, a)
            break
        CREATED.append(f"zad_transactions {tx} (mom)")

    status, mine = mom.rpc("zad_member_traits")
    check("7.1", "adult sees her own inferred traits",
          ok((status, mine)) and mine["inference"] == "self" and len(mine["traits"]) > 0, mine)

    status, seen = dad.rpc("zad_member_traits", p_member=mom.member)
    check("7.1", "admin sees no inferred trait of an adult without her consent",
          ok((status, seen)) and seen["inference"] == "not_approved" and seen["traits"] == [], seen)

    a = mom.rpc("zad_member_trait_add", p_member=None, p_text=f"mom-private-{RUN}")
    check("7.1", "adult adds a fact about herself", ok(a), a)
    status, seen = dad.rpc("zad_member_traits", p_member=mom.member)
    check("7.1", "her own fact is hidden from admin before consent",
          f"mom-private-{RUN}" not in json.dumps(seen), seen)

    a = dad.rpc("zad_member_trait_add", p_member=mom.member, p_text=f"dad-about-mom-{RUN}")
    check("7.1", "admin adds a fact about an adult", ok(a), a)
    status, mine = mom.rpc("zad_member_traits")
    check("7.1", "she sees what the admin wrote about her",
          f"dad-about-mom-{RUN}" in json.dumps(mine), mine)

    a = mom.rpc("zad_member_trait_consent_set", p_status="approved")
    check("7.1", "adult approves sharing (server RPC)", ok(a), a)
    status, seen = dad.rpc("zad_member_traits", p_member=mom.member)
    check("7.1", "after consent the admin sees her traits and fact",
          ok((status, seen)) and seen["inference"] == "shared" and seen["traits"]
          and f"mom-private-{RUN}" in json.dumps(seen), seen)
    if mine.get("traits"):
        key = mine["traits"][0]["key"]
        a = mom.rpc("zad_member_trait_verdict", p_member=None, p_key=key, p_verdict="wrong")
        check("7.1", "she marks a trait wrong", ok(a), a)
        status, seen = dad.rpc("zad_member_traits", p_member=mom.member)
        check("7.1", "her 'wrong' hides that trait from the admin too",
              key not in [t["key"] for t in seen.get("traits", [])], seen)
    mom.rpc("zad_member_trait_consent_set", p_status="stopped")
    status, seen = dad.rpc("zad_member_traits", p_member=mom.member)
    check("7.1", "stopping removes the admin's view again",
          seen.get("traits") == [] and f"mom-private-{RUN}" not in json.dumps(seen), seen)

    a = dad.rpc("zad_member_trait_add", p_member=kid.member, p_text=f"dad-about-kid-{RUN}")
    check("7.1", "admin adds a fact about the child", ok(a), a)
    status, seen = dad.rpc("zad_member_traits", p_member=kid.member)
    check("7.1", "no inference at all for a minor",
          ok((status, seen)) and seen["minor"] is True and seen["inference"] == "minor"
          and seen["traits"] == [], seen)
    a = kid.rpc("zad_member_trait_consent_set", p_status="approved")
    check("7.1", "a minor cannot consent to sharing", refused(a, "minor_no_inference"), a)
    a = kid.rpc("zad_member_trait_add", p_member=None, p_text="x")
    check("7.1", "a minor cannot add facts about itself", refused(a, "not_allowed"), a)
    a = kid.rpc("zad_member_traits", p_member=mom.member)
    check("7.1", "child cannot read a parent's traits", refused(a, "not_allowed"), a)
    a = mom.rpc("zad_member_traits", p_member=dad.member)
    check("7.1", "non-admin adult cannot read another adult's traits", refused(a, "not_allowed"), a)
    for target in (mom, kid):
        a = other.rpc("zad_member_traits", p_member=target.member)
        check("7.1", f"other family cannot read {target.name}'s traits", refused(a, "not_allowed"), a)
    a = other.rpc("zad_member_trait_add", p_member=mom.member, p_text="intrusion")
    check("7.1", "other family cannot write about mom", refused(a, "not_allowed"), a)
    a = dad.get("zad_member_trait_facts", select="*")
    check("7.1", "trait tables are not readable directly", a[0] >= 400 or a[1] == [], a)


def item_cars(dad, mom, other):
    car, oil, ins = (str(uuid.uuid4()) for _ in range(3))
    today = now().astimezone(MARKET_TZ).date()
    a = dad.door("maintenance.added", {"item_id": car, "is_car": True, "name": f"QAcar {RUN}",
                                       "odometer_km": 20000})
    check("22", "dad adds a car", a.get("ok"), a)
    car = a.get("row_id", car)
    CREATED.append(f"zad_maintenance_items {car} (dad car + tasks)")
    a = dad.door("maintenance.added", {"car_id": car, "car_task": "oil", "interval_km": 5000,
                                       "last_service_km": 15300, "service_interval_days": 180,
                                       "last_service_date": str(today - timedelta(days=200))})
    check("22", "adds an oil task", a.get("ok"), a)
    oil = a.get("row_id", oil)
    a = dad.door("maintenance.added", {"car_id": car, "car_task": "insurance",
                                       "due_date": str(today + timedelta(days=10))})
    check("22", "adds an insurance task", a.get("ok"), a)
    ins = a.get("row_id", ins)

    def tasks(u):
        status, body = u.rpc("zad_my_cars")
        cars = [c for c in (body or {}).get("cars", []) if c["id"] == car] if status == 200 else []
        return {t["task"]: t for t in cars[0]["tasks"]} if cars else {}

    t = tasks(dad)
    check("22", "oil is overdue by date and soon by km (300 km left)",
          t.get("oil", {}).get("date_state") == "overdue" and t["oil"]["km_state"] == "soon"
          and t["oil"]["km_left"] == 300, t.get("oil"))
    check("22", "insurance due in 10 days is 'soon'", t.get("insurance", {}).get("date_state") == "soon", t)
    a = dad.door("maintenance.updated", {"item_id": car, "patch": {"odometer_km": 21000}})
    t = tasks(dad)
    check("22", "a new odometer reading turns km overdue", a.get("ok") and t["oil"]["km_state"] == "overdue", t)
    a = dad.door("maintenance.added", {"car_id": car, "car_task": "oil"})
    check("22", "the same task twice is refused", refused(a, "car_task_exists"), a)
    a = dad.door("maintenance.updated", {"item_id": ins, "patch": {"interval_km": 5}})
    check("22", "km fields on insurance are refused", refused(a, "car_field_invalid"), a)
    second = dad.door("maintenance.added", {"is_car": True, "name": f"QAcar2 {RUN}"})
    status, body = dad.rpc("zad_my_cars")
    check("22", "more than one car is listed", second.get("ok") and len(body.get("cars", [])) >= 2, body)
    a = other.door("maintenance.updated", {"item_id": car, "patch": {"odometer_km": 1}})
    check("22", "other family cannot edit the car", refused(a, "item_not_found"), a)
    a = other.door("maintenance.added", {"car_id": car, "car_task": "tyres"})
    check("22", "other family cannot hang a task on it", refused(a, "car_not_found"), a)
    for u in (mom, other):
        status, body = u.rpc("zad_my_cars")
        check("22", f"{u.name} does not see dad's car", status == 200 and car not in json.dumps(body), body)
        rows = u.rows("zad_maintenance_items", id=f"eq.{car}")
        check("22", f"{u.name} cannot read the row directly", rows == [], rows)
    if second.get("ok"):
        a = dad.door("maintenance.deleted", {"item_id": second["row_id"]})
        check("22", "deleting a car works", a.get("ok"), a)


def item_home_links(dad, mom, kid, other):
    pub, priv = str(uuid.uuid4()), str(uuid.uuid4())
    for item, name, private in ((pub, f"QAmedOpen {RUN}", False), (priv, f"QAmedHidden {RUN}", True)):
        a = dad.insert("zad_pharmacy_items", {
            "id": item, "user_id": dad.id, "name": name, "remaining_quantity": 20, "unit": "tablet",
            "is_private": private}, "return=representation")
        check("4", f"dad adds a {'private' if private else 'normal'} medicine", a[0] in (200, 201), a)
        CREATED.append(f"zad_pharmacy_items {item} (dad)")

    a = mom.door("family.link_invited", {})
    check("4", "non-admin adult cannot create a link code", refused(a, "admins_only"), a)
    a = kid.door("family.link_invited", {})
    check("4", "child cannot create a link code", refused(a, "minor_not_allowed"), a)
    a = dad.door("family.link_invited", {})
    check("4", "dad creates a link code", a.get("ok"), a)
    link = a.get("row_id")
    CREATED.append(f"zad_family_links {link}")
    status, links = dad.rpc("zad_home_links")
    code = next((l["code"] for l in links.get("links", []) if l["id"] == link), None)
    check("4", "dad reads the pending code", bool(code), links)
    status, seen = mom.rpc("zad_home_links")
    check("4", "a non-admin does not see the code", code not in json.dumps(seen), seen)
    a = dad.get("zad_family_links", select="code")
    check("4", "the code column is not selectable", a[0] >= 400, a)
    a = dad.door("family.link_accepted", {"code": code})
    check("4", "a home cannot link to itself", refused(a, "self_link"), a)
    status, before = other.rpc("zad_home_link_meds")
    check("4", "nothing shared before accepting", before.get("shared_with_me") == [], before)
    a = other.door("family.link_accepted", {"code": code})
    check("4", "other home accepts the code", a.get("ok"), a)
    a = other.door("family.link_accepted", {"code": code})
    check("4", "a used code is refused", refused(a, "code_used"), a)

    status, meds = other.rpc("zad_home_link_meds")
    check("4", "the link alone opens no medicine", meds.get("shared_with_me") == [], meds)
    rows = other.rows("zad_pharmacy_items", user_id=f"eq.{dad.id}")
    check("4", "linked home reads nothing of the pharmacy table", rows == [], rows)
    rows = other.rows("zad_inventory", user_id=f"eq.{dad.id}")
    check("4", "linked home reads nothing of the pantry", rows == [], rows)
    a = other.rpc("zad_member_traits", p_member=dad.member)
    check("4", "linked home reads no traits", refused(a, "not_allowed"), a)

    status, mine = dad.rpc("zad_home_link_meds")
    people = [p["user_id"] for l in mine.get("links", []) if l["link_id"] == link for p in l["people"]]
    check("4", "dad is offered the other adult by name", people == [other.id], mine)
    a = dad.rpc("zad_home_link_meds_set", p_link=link, p_viewer=mom.id, p_on=True)
    check("4", "cannot share 'through the link' to a person of the same home", refused(a, "person_not_allowed"), a)
    a = other.rpc("zad_home_link_meds_set", p_link=link, p_viewer=kid.id, p_on=True)
    check("4", "a child of the linked home cannot be chosen", refused(a, "person_not_allowed"), a)
    a = kid.rpc("zad_home_link_meds_set", p_link=link, p_viewer=other.id, p_on=True)
    check("4", "a child cannot share", refused(a, "minor_not_allowed"), a)
    a = dad.rpc("zad_home_link_meds_set", p_link=link, p_viewer=other.id, p_on=True)
    check("4", "dad shares his medicines with the chosen person", ok(a), a)
    status, meds = other.rpc("zad_home_link_meds")
    text = json.dumps(meds, ensure_ascii=False)
    check("4", "chosen person sees the normal medicine", f"QAmedOpen {RUN}" in text, meds)
    check("4", "private medicine stays hidden", f"QAmedHidden {RUN}" not in text, meds)
    status, back = dad.rpc("zad_home_link_meds")
    check("4", "sharing is one-way", back.get("shared_with_me") == [], back)
    status, kidview = kid.rpc("zad_home_link_meds")
    check("4", "a child gets an empty medicine view",
          kidview == {"links": [], "shared_with_me": []}, kidview)

    a = mom.door("family.link_revoked", {"link_id": link})
    check("4", "non-admin cannot revoke the link", refused(a, "admins_only"), a)
    a = other.door("family.link_revoked", {"link_id": link})
    check("4", "either side's admin revokes", a.get("ok"), a)
    status, meds = other.rpc("zad_home_link_meds")
    check("4", "revoking closes the shared medicines", meds.get("shared_with_me") == [], meds)
    return pub


def item_child_and_delegation(dad, mom, kid, other):
    a = dad.rpc("zad_set_school_slot", p_member=kid.member, p_weekday=1, p_start="08:00",
                p_end="09:00", p_subject=f"QAmath {RUN}", p_room=None, p_id=None)
    check("5", "admin sets a lesson on the child's timetable", ok(a), a)
    CREATED.append(f"family_school_timetable (kid, run {RUN})")
    status, home = kid.rpc("zad_view_kid_home")
    check("5", "child sees the lesson in its own home view", RUN in json.dumps(home), home)
    status, home = dad.rpc("zad_view_kid_home", p_member_id=kid.member)
    check("5", "admin opens the child's home view", ok((status, home)) and RUN in json.dumps(home), home)
    for u in (mom, other):
        a = u.rpc("zad_view_kid_home", p_member_id=kid.member)
        check("5", f"{u.name} cannot open the child's home view", a[0] >= 400, a)
        a = u.rpc("zad_set_school_slot", p_member=kid.member, p_weekday=2, p_start="08:00",
                  p_end="09:00", p_subject="x", p_room=None, p_id=None)
        check("5", f"{u.name} cannot edit the child's timetable", a[0] >= 400, a)
    a = kid.rpc("zad_view_kid_home", p_member_id=mom.member)
    check("5", "asking for another member's id never returns their data",
          a[0] >= 400 or a[1].get("member_id") != mom.member, a)

    a = dad.rpc("zad_family_chore_assign", p_family=dad.family, p_assignee_member=kid.member,
                p_title=f"QAchore {RUN}", p_due=None, p_minutes=10)
    check("5", "admin assigns a chore to the child (pending)", ok(a) and a[1]["response_status"] == "pending", a)
    chore = a[1].get("chore_id")
    CREATED.append(f"family_chores {chore} + agent_actions")
    r = mom.rpc("zad_family_chore_respond", p_chore=chore, p_accept=True, p_reason=None)
    check("5", "only the assignee answers the chore", refused(r, "not_yours"), r)
    r = kid.rpc("zad_family_chore_respond", p_chore=chore, p_accept=True, p_reason=None)
    check("5", "child accepts it", ok(r) and r[1]["response_status"] == "accepted", r)
    r = kid.rpc("zad_family_chore_assign", p_family=dad.family, p_assignee_member=mom.member,
                p_title="x", p_due=None, p_minutes=None)
    check("5", "a child cannot assign", refused(r, "minor_cannot_assign"), r)
    r = other.rpc("zad_family_chore_assign", p_family=dad.family, p_assignee_member=kid.member,
                  p_title="x", p_due=None, p_minutes=None)
    check("5", "other family cannot assign into dad's family", refused(r, "not_in_family"), r)

    # Delegating the reminders of a relative who has no account.
    person = f"QAgran {RUN}"
    med = str(uuid.uuid4())
    dad.insert("zad_pharmacy_items", {"id": med, "user_id": dad.id, "name": f"QAgranMed {RUN}",
                                      "remaining_quantity": 10, "for_person": person})
    CREATED.append(f"zad_pharmacy_items {med} (dad, for a relative)")
    r = mom.rpc("zad_relative_set_responsible", p_person=person, p_responsible=dad.id)
    check("5", "only the family head can delegate", refused(r, "not_family_head"), r)
    r = dad.rpc("zad_relative_set_responsible", p_person=person, p_responsible=kid.id)
    check("5", "a child cannot be made responsible", refused(r, "bad_responsible"), r)
    r = dad.rpc("zad_relative_set_responsible", p_person=person, p_responsible=other.id)
    check("5", "someone outside the family cannot be made responsible", refused(r, "bad_responsible"), r)
    r = dad.rpc("zad_relative_set_responsible", p_person=person, p_responsible=mom.id)
    check("5", "head asks mom to be responsible (pending)", ok(r) and r[1]["status"] == "pending", r)
    CREATED.append(f"zad_relative_care (dad -> mom), app_notifications (mom, dad)")
    r = other.rpc("zad_relative_respond", p_owner=dad.id, p_person=person, p_accept=True)
    check("5", "nobody else can accept for her", refused(r, "not_found"), r)
    r = mom.rpc("zad_relative_respond", p_owner=dad.id, p_person=person, p_accept=True)
    check("5", "mom accepts", ok(r) and r[1]["status"] == "accepted", r)
    status, view = dad.rpc("zad_view_relatives")
    check("5", "head sees who is responsible",
          any(p["person"] == person and p["status"] == "accepted" for p in view.get("people", [])), view)
    r = kid.rpc("zad_view_relatives")
    check("5", "a child is refused the relatives view", refused(r, "minor_no_access"), r)
    status, view = other.rpc("zad_view_relatives")
    check("5", "other family sees none of it", RUN not in json.dumps(view), view)


def add_appointment(u, title, kind, starts, recurrence="once"):
    item = str(uuid.uuid4())
    a = u.door("appointment.added", {"item_id": item, "title": title, "kind": kind,
                                     "starts_at": iso(starts), "remind_minutes_before": 0,
                                     "recurrence": recurrence, "source": "app"})
    CREATED.append(f"zad_appointments {item} ({u.name})")
    return item, a


def item_recurring(dad, mom, other):
    starts = (now() + timedelta(days=3)).replace(microsecond=0)
    item, a = add_appointment(dad, f"QAweekly {RUN}", "personal", starts, "weekly")
    check("2", "dad adds a weekly appointment", a.get("ok"), a)
    a = dad.door("appointment.occurrence_confirmed", {"item_id": item})
    check("2", "'done' confirms one occurrence", a.get("ok"), a)
    row = dad.rows("zad_appointments", id=f"eq.{item}")[0]
    check("2", "the series stays upcoming", row["status"] == "upcoming", row)
    a = dad.door("appointment.updated", {"item_id": item, "patch": {"status": "done"}})
    row = dad.rows("zad_appointments", id=f"eq.{item}")[0]
    check("2", "an older app's status=done does not close the series",
          a.get("ok") and row["status"] == "upcoming", {"answer": a, "row": row})
    rows = dad.rows("zad_appointment_confirmations", appointment_id=f"eq.{item}")
    check("2", "confirmation rows are recorded", len(rows) >= 1, rows)
    for u in (mom, other):
        a = u.door("appointment.occurrence_confirmed", {"item_id": item})
        check("2", f"{u.name} cannot confirm dad's appointment", refused(a, "item_not_found"), a)
        check("2", f"{u.name} cannot read it", u.rows("zad_appointments", id=f"eq.{item}") == [])
    once, a = add_appointment(dad, f"QAonce {RUN}", "personal", starts)
    a = dad.door("appointment.occurrence_confirmed", {"item_id": once})
    check("2", "a one-off cannot be 'occurrence confirmed'", refused(a, "not_recurring"), a)
    a = dad.door("appointment.updated", {"item_id": once, "patch": {"status": "done"}})
    row = dad.rows("zad_appointments", id=f"eq.{once}")[0]
    check("2", "a one-off does close", a.get("ok") and row["status"] == "done", row)
    a = dad.door("appointment.deleted", {"item_id": item})
    check("2", "deleting the series works", a.get("ok"), a)


def chat(u, family, text, kind):
    status, body = u.insert("chat_messages", {"family_id": family, "sender_id": u.member,
                                              "message": text, "message_type": kind})
    mid = body[0]["id"] if status == 201 else None
    if mid:
        CREATED.append(f"chat_messages {mid} ({u.name} {kind})")
    return mid, (status, body)


def item_sos(dad, mom, kid, other):
    sos, a = chat(kid, dad.family, f"QA SOS test {RUN}", "SOS")
    check("3", "child sends an SOS", sos, a)
    r = kid.rpc("zad_sos_ack", p_message=sos)
    check("3", "sender cannot acknowledge own SOS", refused(r, "not_allowed"), r)
    r = other.rpc("zad_sos_ack", p_message=sos)
    check("3", "other family cannot acknowledge", refused(r, "not_allowed"), r)
    rows = other.rows("chat_messages", family_id=f"eq.{dad.family}")
    check("3", "other family cannot read the chat", rows == [], rows)
    r = dad.rpc("zad_sos_ack", p_message=sos)
    check("3", "dad acknowledges", ok(r), r)
    acks = mom.rows("zad_sos_acks", message_id=f"eq.{sos}")
    check("3", "the family sees who acknowledged", [x["user_id"] for x in acks] == [dad.id], acks)
    rows = other.rows("zad_sos_acks", message_id=f"eq.{sos}")
    check("3", "other family sees no acknowledgement", rows == [], rows)
    a = other.insert("zad_sos_acks", {"message_id": sos, "user_id": other.id, "family_id": dad.family})
    check("3", "acks cannot be written directly", a[0] >= 400, a)
    sos2, _ = chat(dad, dad.family, f"QA SOS two {RUN}", "SOS")
    r = kid.rpc("zad_sos_ack", p_message=sos2)
    check("3", "a child cannot acknowledge an adult's SOS", refused(r, "not_allowed"), r)
    chat(mom, dad.family, f"QA reply {RUN}", "TEXT")
    acks = dad.rows("zad_sos_acks", message_id=f"eq.{sos2}")
    check("3", "an adult's reply in the chat counts as acknowledgement",
          [x["user_id"] for x in acks] == [mom.id], acks)
    _, a = chat(other, dad.family, "intrusion", "TEXT")
    check("privacy", "other family cannot post into dad's chat", a[0] >= 400, a)


def item_gaps(dad, mom, kid, other):
    # 40: who may see what a member's notifications turned into.
    status, q = mom.rpc("zad_notification_sharing_questions")
    asked = {x["viewer_user_id"] for x in q.get("ask", [])}
    decided = mom.rows("zad_notification_sharing", viewer_user_id=f"eq.{dad.id}", select="allowed")
    check("40", "mom is asked about dad (unless already answered), never about the child",
          ok((status, q)) and (dad.id in asked or bool(decided))
          and kid.id not in asked and other.id not in asked, q)
    r = dad.rpc("zad_view_notification_items", p_owner=mom.id)
    check("40", "closed by default", refused(r, "private"), r)
    a = mom.door("learned.share_set", {"viewer_user_id": dad.id, "allow": True})
    check("40", "mom says yes through the door", a.get("ok"), a)
    r = dad.rpc("zad_view_notification_items", p_owner=mom.id)
    check("40", "then dad may read the items view", ok(r), r)
    for u in (kid, other):
        r = u.rpc("zad_view_notification_items", p_owner=mom.id)
        check("40", f"{u.name} still may not", refused(r, "private"), r)
    a = mom.door("learned.share_set", {"viewer_user_id": dad.id, "allow": False})
    r = dad.rpc("zad_view_notification_items", p_owner=mom.id)
    check("40", "withdrawing closes it again", a.get("ok") and refused(r, "private"), r)

    # 41: merging duplicate products.
    keep, dup = f"QAmilk{RUN}", f"QAleban{RUN}"
    for name, qty in ((keep, 2), (dup, 3)):
        item = str(uuid.uuid4())
        a = dad.door("inventory.added", {"item_id": item, "item_name": name, "quantity": qty,
                                         "category": "الألبان"})
        CREATED.append(f"zad_inventory {item} (dad)")
    r = dad.rpc("zad_product_merge", p_keep=keep, p_other=dup)
    check("41", "merge is accepted", ok(r), r)
    rows = dad.rows("zad_inventory", item_name=f"in.({keep},{dup})", select="item_name,quantity")
    check("41", "one row remains with the summed quantity",
          len(rows) == 1 and rows[0]["item_name"] == keep and float(rows[0]["quantity"]) == 5, rows)
    rows = mom.rows("zad_product_pairs", canonical_name=f"eq.{keep}")
    check("41", "the home's answer is visible to the family", len(rows) == 1, rows)
    rows = other.rows("zad_product_pairs", canonical_name=f"eq.{keep}")
    check("41", "and not to another family", rows == [], rows)
    r = dad.rpc("zad_product_not_same", p_a=f"QAtea{RUN}", p_b=f"QAcoffee{RUN}")
    check("41", "'not the same' is accepted", ok(r), r)
    r = http("POST", "/rest/v1/rpc/zad_product_merge", body={"p_keep": "aa", "p_other": "bb"})
    check("41", "anonymous cannot merge", r[0] >= 400, r)
    CREATED.append("zad_product_pairs (2 rows, dad)")

    # 42: read-only views with no screen yet.
    r = dad.rpc("zad_memory_accuracy", p_user=dad.id)
    check("42", "memory accuracy answers for oneself", r[0] == 200 and "asked" in (r[1] or {}), r)
    r = other.rpc("zad_memory_accuracy", p_user=dad.id)
    check("42", "memory accuracy of someone else is null", r == (200, None), r)
    r = dad.rpc("zad_memory_accuracy")
    check("42", "memory accuracy of everyone is not open to a user", r == (200, None), r)
    r = dad.rpc("zad_week_trends", p_limit=5)
    check("42", "week trends answers", r[0] == 200 and isinstance(r[1], list), r)
    r = dad.rpc("zad_my_countries")
    check("42", "my countries returns the market", r == (200, ["EG"]), r)
    r = dad.rpc("zad_my_kind_outcomes", p_days=60)
    check("42", "kind outcomes answers", r[0] == 200 and isinstance(r[1], list), r)
    r = dad.rpc("zad_clear_item_preference", p_id=str(uuid.uuid4()))
    check("42", "clearing a missing preference says not ok", r[0] == 200 and r[1] == {"ok": False}, r)
    r = other.rpc("zad_clear_item_preference", p_id=str(uuid.uuid4()), p_user=dad.id)
    check("42", "cannot clear on another account's behalf", r[0] >= 400, r)
    r = other.rpc("zad_view_family_member_scores", p_family=dad.family)
    check("privacy", "other family gets no member scores", refused(r, "not_in_family"), r)
    r = other.rpc("zad_family_chat_state", p_family_id=dad.family)
    check("privacy", "other family gets no chat state",
          r[0] >= 400 or (mom.member not in json.dumps(r[1]) and "QA-Mom" not in json.dumps(r[1])), r)


def item_export(dad, mom, kid, other):
    exports = {}
    for u in (dad, mom, kid, other):
        status, body = u.rpc("zad_export_my_data")
        good = status == 200 and body.get("user_id") == u.id
        check("7.7", f"{u.name} exports own data", good, body)
        if not good:
            continue
        exports[u.name] = body
        foreign = [(t, r.get("user_id")) for t, rows in body["data"].items()
                   if t not in ("zad_users", "member_traits_about_me", "chat_messages", "_truncated")
                   for r in rows if r.get("user_id") != u.id]
        check("7.7", f"{u.name}'s export holds only own rows", not foreign, foreign[:5])
    if len(exports) < 4:
        return
    text = {n: json.dumps(e, ensure_ascii=False) for n, e in exports.items()}
    check("7.7", "export contains what was written (car, trait fact, medicine)",
          f"QAcar {RUN}" in text["dad"] and f"mom-private-{RUN}" in text["mom"]
          and f"QAmedOpen {RUN}" in text["dad"], sorted(exports["dad"]["data"]))
    check("7.7", "what others wrote about me is included", f"dad-about-mom-{RUN}" in text["mom"])
    check("7.7", "another family's export has none of it", RUN not in text["other"],
          [t for t, v in exports["other"]["data"].items() if RUN in json.dumps(v)])
    check("7.7", "child's export has none of mom's private fact or money",
          f"mom-private-{RUN}" not in text["kid"] and f"QACafe{RUN}" not in text["kid"])
    check("7.7", "dad's export has none of mom's private fact or merchant",
          f"mom-private-{RUN}" not in text["dad"] and f"QACafe{RUN}" not in text["dad"])
    a = http("POST", "/rest/v1/rpc/zad_export_my_data", body={})
    check("7.7", "anonymous export is refused", a[0] >= 400, a)
    print("      export tables (mom):", ", ".join(sorted(exports["mom"]["data"])))
    # Chat rows have no user_id (the sender is a member id), so they are checked here.
    check("7.7", "mom's own chat message is in her export", f"QA reply {RUN}" in text["mom"])
    check("7.7", "dad's export does not carry mom's chat message",
          f"QA reply {RUN}" not in json.dumps(exports["dad"]["data"].get("chat_messages", [])))


# ------------------------------------------------------- the 15 minute wait

def timed(dad, mom, kid, other, wait):
    """Arranges unconfirmed things and reads what the server's cron wrote."""
    if not wait:
        print("\n-- skipped the timed checks (run with --wait) --")
        return

    r = mom.rpc("zad_family_request_share", p_owner=dad.id, p_scopes=["tasks"])
    check("1", "mom asks to follow dad's tasks", ok(r), r)
    pending = dad.rows("zad_family_shares", owner_id=f"eq.{dad.id}", viewer_id=f"eq.{mom.id}",
                       scope="eq.tasks")
    if pending:
        r = dad.rpc("zad_family_answer_share", p_share=pending[0]["id"], p_accept=True)
        check("1", "dad grants it", ok(r), r)
    CREATED.append("zad_family_shares (dad -> mom, tasks)")

    start = (now() + timedelta(seconds=150)).replace(second=0, microsecond=0)
    mine, a = add_appointment(dad, f"QAdoctor {RUN}", "medical", start)
    check("1", "dad adds a medical appointment", a.get("ok"), a)
    child_open, a = add_appointment(kid, f"QAkidDoctor {RUN}", "medical", start)
    check("5", "child adds a medical appointment", a.get("ok"), a)
    child_done, a = add_appointment(kid, f"QAkidDentist {RUN}", "medical", start)

    med = str(uuid.uuid4())
    slot = start.astimezone(MARKET_TZ)
    a = dad.insert("zad_pharmacy_items", {
        "id": med, "user_id": dad.id, "name": f"QAkidSyrup {RUN}", "remaining_quantity": 20,
        "dose_times": slot.strftime("%H:%M"), "family_member_id": kid.member})
    check("1", "dad schedules a dose for the child", a[0] == 201, a)
    CREATED.append(f"zad_pharmacy_items {med} (dad, for kid)")

    open_sos, a = chat(mom, dad.family, f"QA SOS unanswered {RUN}", "SOS")
    check("3", "mom sends an SOS that nobody answers", open_sos, a)
    CREATED.append("zad_voice_moments for dad/mom (written and delivered by the cron)")

    print(f"      appointments at {iso(start)}; waiting for the cron (about 19 minutes)", flush=True)
    time.sleep(max(0, (start - now()).total_seconds()) + 100)

    def moments(u):
        return u.rows("zad_voice_moments", select="moment,facts,status,created_at", limit="200")

    def has(u, moment, key, value):
        return any(m["moment"] == moment and (m["facts"] or {}).get(key) == value for m in moments(u))

    check("1", "'did you go?' goes to the adult after the appointment time",
          has(dad, "appointment_went_check", "appointment_id", mine), moments(dad))
    check("5", "the first responsible adult is asked about the child's appointment",
          has(dad, "child_appointment_check", "appointment_id", child_open), moments(dad))
    r = other.door("appointment.occurrence_confirmed",
                   {"item_id": child_done, "occurrence_at": iso(start)})
    check("5", "an outsider cannot confirm the child's visit", refused(r, "item_not_found"), r)
    a = dad.door("appointment.occurrence_confirmed",
                 {"item_id": child_done, "occurrence_at": iso(start)})
    check("5", "a guardian confirms the child's visit", a.get("ok"), a)

    deadline = start + timedelta(minutes=18)
    expected = [
        ("1", "unconfirmed adult appointment reaches the consented backup",
         mom, "urgent_appointment_unconfirmed", "appointment_id", mine),
        ("1", "unconfirmed child dose reaches the other adult",
         mom, "urgent_dose_unconfirmed", "patient_user_id", dad.id),
        ("5", "unconfirmed child appointment reaches the second adult",
         mom, "urgent_child_appointment_unconfirmed", "appointment_id", child_open),
        ("3", "unacknowledged SOS reaches another adult",
         dad, "urgent_sos_unacked", "message_id", open_sos),
    ]
    while now() < deadline and not all(has(u, m, k, v) for _, _, u, m, k, v in expected):
        time.sleep(30)
    for item, text, u, moment, key, value in expected:
        check(item, f"{text} ({u.name})", has(u, moment, key, value),
              [m["moment"] for m in moments(u)])
    check("5", "the confirmed child visit escalates to nobody",
          not has(mom, "urgent_child_appointment_unconfirmed", "appointment_id", child_done))
    sos_alerts = [m["facts"] for u in (dad, mom) for m in moments(u)
                  if m["moment"] == "urgent_sos_unacked" and m["facts"].get("family_id") == dad.family]
    check("3", "only the unanswered SOS escalated, not the acknowledged ones",
          [f["message_id"] for f in sos_alerts] == [open_sos], sos_alerts)
    for u in (kid, other):
        urgent = [m for m in moments(u) if m["moment"].startswith("urgent_")]
        check("privacy", f"{u.name} received no urgent alert", urgent == [], urgent)
    print("      delivery status seen:",
          sorted({(m["moment"], m["status"]) for u in (dad, mom) for m in moments(u)}))


def main():
    wait = "--wait" in sys.argv
    users = {n: User(n) for n in ("dad", "mom", "kid", "other")}
    dad, mom, kid, other = (users[n] for n in ("dad", "mom", "kid", "other"))
    print(f"run {RUN} at {iso(now())} against {URL}")
    for u in users.values():
        print(f"  {u.name}: {u.id}")
    reset(users)
    setup(dad, mom, kid, other)
    steps = [
        ("8", lambda: item_crowd(dad, mom)),
        ("14", lambda: item_stock(dad, mom, kid, other)),
        ("7.1", lambda: item_traits(dad, mom, kid, other)),
        ("22", lambda: item_cars(dad, mom, other)),
        ("4", lambda: item_home_links(dad, mom, kid, other)),
        ("5", lambda: item_child_and_delegation(dad, mom, kid, other)),
        ("2", lambda: item_recurring(dad, mom, other)),
        ("3", lambda: item_sos(dad, mom, kid, other)),
        ("39-42", lambda: item_gaps(dad, mom, kid, other)),
        ("7.7", lambda: item_export(dad, mom, kid, other)),
        ("timed", lambda: timed(dad, mom, kid, other, wait)),
    ]
    for item, step in steps:
        print(f"\n== item {item}", flush=True)
        try:
            step()
        except Exception as e:  # one broken step must not hide the others
            check(item, "step crashed (script or server)", False, repr(e))

    failed = [r for r in RESULTS if not r[0]]
    print(f"\n{len(RESULTS) - len(failed)} passed, {len(failed)} failed, run {RUN}")
    for _, item, text in failed:
        print(f"  FAIL [{item}] {text}")
    print("\nRows created (for cleanup):")
    for row in CREATED:
        print("  " + row)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
