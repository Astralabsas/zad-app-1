#!/usr/bin/env python3
"""A made-up family of five talks to the live Zad the way the app does, one sentence at a time.

Used for the acceptance test of the plan (docs/agent/ZAD_ONE_PRODUCT_PLAN.md): bring a problem nobody has written a test
for, never tell Zad the solution, change one circumstance half way, then ask about the result the next day.
Public API only: the publishable key and each person's own JWT. Made-up people, @zad-qa.invalid.

  export SUPABASE_ANON_KEY=<publishable key>
  python3 scripts/qa/family_problem_live.py setup
  ... say <karim|hala|nadia|maryam|yousef> "<text>" [--tg]    one message, as the app sends it (--tg: as the bot does)
  ... press <who> <n>                                         press the n-th card of the last reply
  ... see <who>                                               what that person's app reads
  ... bye                                                     delete the five accounts: always run it at the end

Accounts and the full log are kept in zad_flutter/build/family_problem/ (gitignored, passwords inside).
"""
import json, os, secrets, sys, time, urllib.error, urllib.request, urllib.parse, uuid
from datetime import datetime, timezone

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../zad_flutter/build/family_problem")
STATE, LOG = os.path.join(HERE, "state.json"), os.path.join(HERE, "log.jsonl")
URL = os.environ.get("SUPABASE_URL", "https://auuftqncrjsnyylolhbu.supabase.co")
KEY = os.environ["SUPABASE_ANON_KEY"]
PEOPLE = {"karim": ("كريم", None), "hala": ("هالة", "spouse"), "nadia": ("ماما نادية", "elder"),
          "maryam": ("مريم", "relative"), "yousef": ("يوسف", "child")}


def http(method, path, token=None, body=None, headers=None, timeout=150):
    h = {"apikey": KEY, "Content-Type": "application/json", "Authorization": "Bearer " + (token or KEY)}
    h.update(headers or {})
    req = urllib.request.Request(URL + path, data=None if body is None else json.dumps(body).encode(), headers=h, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw, code = r.read().decode(), r.status
    except urllib.error.HTTPError as e:
        raw, code = e.read().decode(), e.code
    try:
        return code, json.loads(raw) if raw else None
    except ValueError:
        return code, raw


def load():
    return json.load(open(STATE)) if os.path.exists(STATE) else {"stamp": secrets.token_hex(3), "users": {}, "history": {}, "last": {}}


def save(s):
    with open(os.open(STATE, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        json.dump(s, f, ensure_ascii=False)


def log(**kw):
    with open(LOG, "a") as f:
        f.write(json.dumps({"at": datetime.now(timezone.utc).isoformat(timespec="seconds"), **kw}, ensure_ascii=False) + "\n")


def token(s, who):
    u = s["users"][who]
    if time.time() > u.get("exp", 0) - 120:
        code, b = http("POST", "/auth/v1/token?grant_type=password", body={"email": u["email"], "password": u["pw"]})
        if code != 200:
            sys.exit(f"sign-in failed for {who}: {code}")
        u.update(token=b["access_token"], id=b["user"]["id"], exp=time.time() + b["expires_in"])
        save(s)
    return u["token"]


def rpc(s, who, fn, **p):
    return http("POST", f"/rest/v1/rpc/{fn}", token(s, who), p)


def door(s, who, kind, payload):
    return rpc(s, who, "zad_commit_my_intent", p_kind=kind, p_client_event_id=f"qa:{uuid.uuid4()}", p_payload=payload)


def rows(s, who, table, **q):
    return http("GET", f"/rest/v1/{table}?" + urllib.parse.urlencode(q), token(s, who))


def step(name, answer):
    code, b = answer
    good = code < 300 and not (isinstance(b, dict) and b.get("ok") is False)
    print(("ok   " if good else "FAIL ") + name + ("" if good else f" {code} {json.dumps(b, ensure_ascii=False)[:300]}"))
    return b if good else {}


def setup(s):
    for who in PEOPLE:
        email = f"qa-dream-{who}-{s['stamp']}@zad-qa.invalid"
        pw = "Zq" + secrets.token_urlsafe(18) + "9!"
        s["users"][who] = {"email": email, "pw": pw}
        save(s)
        code, b = http("POST", "/auth/v1/signup", body={"email": email, "password": pw})
        print("signup", who, code)
        if code >= 300:
            sys.exit(json.dumps(b)[:300])
    for who in PEOPLE:
        step(f"{who} out of crowd data", rpc(s, who, "zad_set_crowd_sharing", p_on=False))
        step(f"{who} market", door(s, who, "settings.market_set", {"country": "EG", "currency": "EGP"}))
    fam = step("karim creates the family", rpc(s, "karim", "zad_create_family", p_alias=PEOPLE["karim"][0]))
    s["family"] = fam.get("family_id")
    for who, (alias, kind) in PEOPLE.items():
        if kind:
            r = step(f"{who} asks to join", rpc(s, who, "zad_join_family", p_invite_code=fam["invite_code"], p_alias=alias))
            step(f"karim lets {who} in as {kind}", rpc(s, "karim", "zad_family_join_decide", p_request=r.get("request_id"), p_approve=True, p_kind=kind))
    for name, qty in (("لحمة مفرومة", 3), ("فراخ مجمدة", 5), ("سمك فيليه", 2)):
        step(f"hala freezer {name}", door(s, "hala", "inventory.added", {"item_id": str(uuid.uuid4()), "item_name": name, "quantity": qty, "category": "المجمدات"}))
    u = s["users"]["nadia"]
    step("nadia insulin", http("POST", "/rest/v1/zad_pharmacy_items", token(s, "nadia"),
         {"id": str(uuid.uuid4()), "user_id": u["id"], "name": "انسولين لانتوس", "dosage": "٢٠ وحدة", "dose_times": ["08:00", "20:00"],
          "daily_dose_count": 2, "remaining_quantity": 4, "unit": "قلم", "is_recurring": True}, {"Prefer": "return=minimal"}))
    save(s)


def say(s, who, text, source=None):
    hist = s["history"].setdefault(who, [])
    body = {"action": "agent_turn", "message": text, "language": "ar", "voice_mode": False,
            "request_id": str(uuid.uuid4()), "history": hist[-8:]}
    if source:
        body["source"] = source
    t = time.time()
    code, b = http("POST", "/functions/v1/zad-brain", token(s, who), body)
    b = b if isinstance(b, dict) else {"raw": b}
    reply = b.get("reply") or ""
    if reply:  # the app keeps a failed message on screen, marked, and out of the history it sends
        hist += [{"role": "user", "text": text}, {"role": "assistant", "text": reply}]
    s["last"][who] = b.get("proposals") or []
    save(s)
    rest = {k: v for k, v in b.items() if k not in ("reply", "ok")}
    log(who=who, said=text, source=source or "app", status=code, seconds=round(time.time() - t, 1), reply=reply, rest=rest)
    print(f"\n[{who}{' تليجرام' if source else ''}] {text}\n[زاد {time.time()-t:.0f}s] {reply}")
    for k in ("fast_path", "executed", "proposals", "limited", "error", "raw", "suggestions", "chips"):
        if rest.get(k):
            print(f"   {k}: {json.dumps(rest[k], ensure_ascii=False)[:900]}")
    print("   keys:", ",".join(rest))


def press(s, who, n):
    p = s["last"][who][n]
    code, b = http("POST", "/functions/v1/zad-brain", token(s, who),
                   {"action": "agent_confirm", "tool": p["tool"], "input": p["input"], "source": "confirm", "language": "ar"})
    log(who=who, pressed=p, status=code, reply=b)
    print(f"[{who} presses {p['tool']}] {code} {json.dumps(b, ensure_ascii=False)[:900]}")


def see(s, who):
    print(f"--- {who} opens the app")
    code, inbox = rpc(s, who, "zad_errand_inbox")
    print("requests:", json.dumps(inbox, ensure_ascii=False)[:1500])
    for table, sel in (("app_notifications", "title,message,source,created_at"), ("zad_appointments", "title,starts_at,status,for_person"),
                       ("zad_shopping_list", "item_name,quantity,is_purchased"), ("zad_transactions", "title,amount,txn_kind,category"),
                       ("family_chores", "title,assigned_to,status,due_date"), ("zad_inventory", "item_name,quantity,user_id")):
        code, r = rows(s, who, table, select=sel, limit=12, order="created_at.desc")
        if code >= 300:
            code, r = rows(s, who, table, select="*", limit=3)
        print(f"{table} ({code}):", json.dumps(r, ensure_ascii=False)[:1100])


def bye(s):
    for who in PEOPLE:
        print(who, http("POST", "/functions/v1/delete-account", token(s, who), {}))


if __name__ == "__main__":
    os.makedirs(HERE, exist_ok=True)
    st, a = load(), sys.argv[1:] or sys.exit(__doc__)
    if a[0] == "setup": setup(st)
    elif a[0] == "say": say(st, a[1], a[2], "telegram" if "--tg" in a else None)
    elif a[0] == "press": press(st, a[1], int(a[2]))
    elif a[0] == "see": see(st, a[1])
    elif a[0] == "bye": bye(st)
