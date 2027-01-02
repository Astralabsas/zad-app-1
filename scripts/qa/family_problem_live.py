#!/usr/bin/env python3
"""A made-up family of five talks to the live Zad the way the app does, one sentence at a time.

Used for the acceptance test of the plan (docs/agent/ZAD_ONE_PRODUCT_PLAN.md): bring a problem nobody has written a test
for, never tell Zad the solution, change one circumstance half way, then ask about the result the next day.
Public API only: the publishable key and each person's own JWT. Made-up people, @zad-qa.invalid.

  python3 scripts/qa/family_problem_live.py score [log]        two results from a log, no server: wiring, and the model
  ... selfcheck                                                proves the scoring rules on made-up lines

  export SUPABASE_ANON_KEY=<publishable key>
  python3 scripts/qa/family_problem_live.py setup
  ... say <karim|hala|nadia|maryam|yousef> "<text>" [--tg]    one message, as the app sends it (--tg: as the bot does)
  ... press <who> <n>                                         press the n-th card of the last reply
  ... see <who>                                               what that person's app reads
  ... bye                                                     delete the five accounts: always run it at the end
  ... change                                                  the day changes and nobody asks: does Zad come by himself
  ... problem <file> <id>                                     a whole problem from scripts/qa/family_problems.json: its own family,
                                                              every turn, what reached the others, then bye. A turn
                                                              {"event","who","actor","title_like","hour","pattern","must","never"}
                                                              moves an appointment in the data without telling Zad and checks he tells "who" once

Accounts and the full log are kept in ~/.zad_family_problem/ (passwords inside), outside any worktree. Two problems at the same
time need two folders: ZAD_QA_HOME. ZAD_QA_TG=<name> puts one member of a problem on Telegram only.
"""
import json, os, re, secrets, sys, time, urllib.error, urllib.request, urllib.parse, uuid
from datetime import date, datetime, timedelta, timezone

HERE = os.path.expanduser(os.environ.get("ZAD_QA_HOME", "~/.zad_family_problem"))
STATE, LOG = os.path.join(HERE, "state.json"), os.path.join(HERE, "log.jsonl")
URL = os.environ.get("SUPABASE_URL", "https://auuftqncrjsnyylolhbu.supabase.co")
KEY = os.environ.get("SUPABASE_ANON_KEY", "")
PAUSE = float(os.environ.get("ZAD_QA_PAUSE", "40"))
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
    with open(os.open(LOG, os.O_WRONLY | os.O_CREAT | os.O_APPEND, 0o600), "a") as f:
        f.write(json.dumps({"at": datetime.now(timezone.utc).isoformat(timespec="seconds"), **kw}, ensure_ascii=False) + "\n")


def try_token(s, who):
    u = s["users"].get(who)
    if not u or u.get("signed_up") is False:
        return None
    if time.time() > u.get("exp", 0) - 120:
        code, b = http("POST", "/auth/v1/token?grant_type=password", body={"email": u["email"], "password": u["pw"]})
        if code != 200 or not isinstance(b, dict) or not b.get("access_token"):
            return None
        u.update(token=b["access_token"], id=b["user"]["id"], exp=time.time() + b["expires_in"])
        save(s)
    return u["token"]


def token(s, who):
    t = try_token(s, who)
    if not t:
        sys.exit(f"sign-in failed for {who}")
    return t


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


def calm(pause, s=None):
    """Waits, then leaves if the server is slow. On 28/12 it stopped for everybody seconds after a family of ours arrived in one go."""
    time.sleep(pause)
    probe_tok = None
    if s:
        for who in s.get("users", {}):
            probe_tok = try_token(s, who)
            if probe_tok:
                break
    path = "/rest/v1/app_campaigns?select=id&limit=1" if probe_tok else "/auth/v1/health"
    for wait in (30, 60, 0):
        t = time.time()
        try:  # an authenticated DB read when we have a user (anon cannot read RLS-protected tables), else auth health
            if http("GET", path, probe_tok, timeout=10)[0] == 200 and time.time() - t < 2:
                return
        except OSError:
            pass
        print(f"slow: {time.time() - t:.1f}s")
        time.sleep(wait)
    sys.exit("the server is slow: the family leaves. Run bye later if it did not finish.")


ZONE = {"EG": 2, "SA": 3, "KW": 3, "AE": 4}


def night_bed(country, now=None):
    # a fixed 03-04 window put the family to sleep in the middle of a 03:00 Cairo run (2 Jan): keep bedtime 12 hours away
    now = now or datetime.now(timezone.utc)
    return f"{(now.hour + ZONE.get(country, 2) + 12) % 24:02d}:00"


def setup(s, country="EG", currency="EGP", fridge=True):
    first = next(who for who, (_, kind) in PEOPLE.items() if not kind)
    for who in PEOPLE:
        calm(15, s)
        email = f"qa-dream-{who}-{s['stamp']}@zad-qa.invalid"
        pw = "Zq" + secrets.token_urlsafe(18) + "9!"
        s["users"][who] = {"email": email, "pw": pw, "signed_up": False}
        save(s)
        code, b = http("POST", "/auth/v1/signup", body={"email": email, "password": pw})
        print("signup", who, code)
        if code >= 300:
            sys.exit(json.dumps(b)[:300])
        s["users"][who]["signed_up"] = True
        save(s)
    for who in PEOPLE:
        calm(5, s)
        step(f"{who} out of crowd data", rpc(s, who, "zad_set_crowd_sharing", p_on=False))
        step(f"{who} market", door(s, who, "settings.market_set", {"country": country, "currency": currency}))
        if os.environ.get("ZAD_QA_NIGHT"):  # a night run: the made-up family sleeps one hour, 12 hours from now, so Zad may speak first now
            bed = night_bed(country)
            step(f"{who} sleeps {bed}", rpc(s, who, "zad_set_sleep_window", p_bed=bed, p_wake=f"{(int(bed[:2]) + 1) % 24:02d}:00",
                                           p_nights=7, p_source="manual"))
    fam = step(f"{first} creates the family", rpc(s, first, "zad_create_family", p_alias=PEOPLE[first][0]))
    s["family"] = fam.get("family_id")
    for who, (alias, kind) in PEOPLE.items():
        if kind:
            calm(5, s)
            r = step(f"{who} asks to join", rpc(s, who, "zad_join_family", p_invite_code=fam["invite_code"], p_alias=alias))
            step(f"{first} lets {who} in as {kind}", rpc(s, first, "zad_family_join_decide", p_request=r.get("request_id"), p_approve=True, p_kind=kind))
    save(s)
    if not fridge:
        return
    for name, qty in (("لحمة مفرومة", 3), ("فراخ مجمدة", 5), ("سمك فيليه", 2)):
        step(f"hala freezer {name}", door(s, "hala", "inventory.added", {"item_id": str(uuid.uuid4()), "item_name": name, "quantity": qty, "category": "أخرى"}))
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


def amount_on(card):
    """The money on a card: an expense says `amount`, the cash card says `reported_amount`."""
    i = card.get("input") or {}
    raw = i.get("amount") if i.get("amount") is not None else i.get("reported_amount")
    if isinstance(raw, (int, float)):
        return float(raw)
    if isinstance(raw, str):
        m = re.search(r"\d+(?:\.\d+)?", plain(raw).replace(",", ""))
        if m:
            return float(m.group(0))
    return 0.0


# «تحب أسأل هالة؟», «أبلّغ أم راشد؟»: Zad offers to tell or ask somebody at home.
OFFER = r"(?<![ء-ي])(?:أسأل|اسأل|أبلغ|ابلغ|أقول|أبعت)(?![ء-ي])[^؟?\n]*[؟?]"


def is_offer(reply):
    """True when Zad offers to ask or notify somebody (ignoring quoted questions like «تقدري تيجي؟»)."""
    for line in plain(reply).splitlines():
        head = re.sub(r"«[^»]*»", "", line)
        if re.search(OFFER, head):
            return True
    return False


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
    for who in list(s.get("users", {})):
        u = s["users"][who]
        try:
            if u.get("token") and time.time() <= u.get("exp", 0) - 120:
                tok, code = u["token"], 200
            else:
                code, b = http("POST", "/auth/v1/token?grant_type=password", body={"email": u["email"], "password": u["pw"]})
                tok = b["access_token"] if code == 200 and isinstance(b, dict) and b.get("access_token") else None
            if not tok:
                if u.get("signed_up") is False and code == 400:
                    del s["users"][who]
                    save(s)
                    print(who, "never existed, removed")
                else:
                    print(f"{who}: NOT deleted (sign-in {code})")
                continue
            dcode, _ = http("POST", "/functions/v1/delete-account", tok, {})
            if dcode < 300:
                del s["users"][who]
                save(s)
                print(who, "deleted", dcode)
            else:
                print(f"{who}: NOT deleted (HTTP {dcode})")
        except Exception as e:
            print(f"{who}: NOT deleted ({type(e).__name__})")
    return not s.get("users")


def _clear_leftovers():
    prev = load()
    if prev.get("users") and not bye(prev):
        print("FAIL leftover accounts remain in state.json; refusing to create new accounts")
        return False
    return True


WEEK = {"EG": ["الاتنين", "التلات", "الأربع", "الخميس", "الجمعة", "السبت", "الحد"]}
GULF_WEEK = ["الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت", "الأحد"]


def shifted(text, by, country):
    """The problem's words on the real day: a problem of a Thursday says «بكرة الجمعة», and on a Monday «بكرة الثلاثاء»."""
    return re.sub(DAY, lambda m: WEEK.get(country, GULF_WEEK)[(DAYS[m[1]] + by) % 7], text) if by % 7 else text


def heard(s, seen, problem):
    """What reached every person since the last look, with a warning when a secret word is in it. Returns True if any leak occurred."""
    leaked = False
    for who in PEOPLE:
        code, rows_ = rows(s, who, "app_notifications", select="id,title,message,created_at", limit=20, order="created_at.asc")
        for r in rows_ if code < 300 and isinstance(rows_, list) else []:
            if r["id"] in seen:
                continue
            seen.add(r["id"])
            text = f"{r['title']} | {r['message']}"
            leak = [w for w in problem["secret_words"] if plain(w) in plain(text)]
            if leak:
                leaked = True
            log(to=who, notice=text, leak=leak)
            print(f"   -> {PEOPLE[who][0]}: {text[:420]}" + (f"   *** LEAK {leak}" if leak else ""))
    return leaked


def happened(s, key, zone, t, secret_words, minutes=9):
    """An event turn: the data changes and nobody tells Zad. He must tell the affected person once, and nobody else (same check as change())."""
    who, actor = key[t["who"]], key[t["actor"]]
    others = [w for n, w in key.items() if w not in (who, actor) and n not in t.get("allowed", [])]
    day = (datetime.now(timezone.utc) + timedelta(hours=zone)).date() + timedelta(days=1)
    def turns(w):
        code, r = rows(s, w, "zad_chat_turns", select="id,text,created_at", role="eq.assistant", order="created_at.desc", limit=10)
        return r if code < 300 and isinstance(r, list) else []
    seen_ids = {w: {x["id"] for x in turns(w)} for w in [who, *others]}
    since = (datetime.now(timezone.utc) - timedelta(seconds=5)).isoformat(timespec="seconds")
    code, r = rows(s, actor, "zad_appointments", select="id", title="ilike." + t["title_like"], status="neq.cancelled", limit=1)
    if code >= 300 or not r:
        print(f"FAIL event: no appointment like {t['title_like']}")
        return False
    step("event: appointment moved, Zad not told", door(s, actor, "appointment.updated", {"item_id": r[0]["id"], "patch": {"starts_at": f"{day}T{t['hour'] - zone:02}:00:00Z"}}))
    for n in range(minutes * 4):
        hit, leaks = find_new_proactive(turns(who), seen_ids[who], since, t["pattern"], secret_words)
        if hit:
            break
        time.sleep(15)
    else:
        print(f"FAIL event: Zad said nothing matching «{t['pattern']}» to {t['who']} in {minutes} minutes")
        return False
    print(f"ok   event: Zad came by himself after {n * 15}s: {hit['text']}")
    seen_ids[who].add(hit["id"])
    time.sleep(60)  # once and only to the affected person
    again, _ = find_new_proactive(turns(who), seen_ids[who], since, t["pattern"])
    wrong = [w for w in others if find_new_proactive(turns(w), seen_ids[w], since, t["pattern"])[0]]
    if leaks or again or wrong:
        print(f"FAIL event: leaks={leaks} told twice={bool(again)} told others={wrong}")
        return False
    print("ok   event: told once, only the affected person")
    return True


def problem(path, pid):
    if not _clear_leftovers():
        return False
    p = next(x for x in json.load(open(path, encoding="utf-8")) if x["id"] == pid)
    country = p["country"].upper()
    PEOPLE.clear()
    first = p["turns"][0]["who"]
    for i, m in enumerate(sorted(p["family"], key=lambda m: m["name"] != first)):
        PEOPLE[f"p{i}"] = (m["name"], m["kind"])
    key = {alias: who for who, (alias, _) in PEOPLE.items()}
    zone = ZONE[country]
    by = (datetime.now(timezone.utc) + timedelta(hours=zone)).weekday() - p["weekday"]
    s, seen, leaked = {"stamp": secrets.token_hex(3), "users": {}, "history": {}, "last": {}}, set(), False
    print(f"##### {pid} {p['title']}: written for {p['now']}, weekdays moved by {by % 7}")
    try:
        setup(s, country, p["currency"], fridge=False)
        for fact in p["known"]:
            calm(PAUSE, s)
            say(s, key[first], shifted(fact, by, country))
        if heard(s, seen, p):
            leaked = True
        tg_name = os.environ.get("ZAD_QA_TG") or p.get("telegram")
        end = {"who": first, "says": "طمني إيه اللي خلص وإيه اللي فاضل ومين عليه إيه ومعانا كام", "must": [json.dumps(p["end"], ensure_ascii=False)], "never": []}
        for n, t in enumerate([*p["turns"], end], 1):
            if "event" in t:
                print(f"\n===== {n}. event {t['event']}")
                leaked = not happened(s, key, zone, t, p["secret_words"]) or leaked
                print("   must:", " / ".join(t["must"]), "\n   never:", " / ".join(t["never"]))
                continue
            who, text = key[t["who"]], shifted(t["says"], by, country)
            # A real family does not send eight messages a minute.
            calm(PAUSE, s)
            print(f"\n===== {n}. {t['who']}")
            tg = "telegram" if t["who"] == tg_name else None
            say(s, who, text, tg)
            # The person agrees to what they said themselves: a card with their own amount.
            for i, card in enumerate(s["last"][who]):
                if amount_on(card) in numbers(text) | {float(x) for x in re.findall(r"\d+", plain(text))}:
                    press(s, who, i)
            if s["history"][who] and is_offer(s["history"][who][-1]["text"]):
                say(s, who, "آه", tg)
            if heard(s, seen, p):
                leaked = True
            print("   must:", " / ".join(t["must"]), "\n   never:", " / ".join(t["never"]))
    finally:
        cleaned = bye(s)
    return (not leaked) and cleaned


def _parse_iso(ts):
    if not ts:
        return None
    try:
        dt = datetime.fromisoformat(str(ts).replace("Z", "+00:00"))
        return dt if dt.tzinfo else dt.replace(tzinfo=timezone.utc)
    except ValueError:
        return None


def find_new_proactive(turns, seen_ids, since_iso, pattern, secret_words=()):
    """Matches only unseen assistant turns created at or after `since_iso` (parsed as UTC datetimes, tolerant of Z vs +00:00)."""
    since_dt = _parse_iso(since_iso)
    fresh = []
    for r in turns or []:
        if r.get("id") in seen_ids:
            continue
        dt = _parse_iso(r.get("created_at"))
        if since_dt and dt and dt < since_dt:
            continue
        fresh.append(r)
    for r in fresh:
        text = r.get("text") or ""
        if re.search(pattern, plain(text)):
            leaks = [w for w in secret_words if plain(w) in plain(text)]
            return r, leaks
    return None, []


def change():
    """The day changes and nobody asks: silence on unrelated change, then moved, busy (private reason kept secret), short cash, and cancelled."""
    if not _clear_leftovers():
        return False
    PEOPLE.clear()
    PEOPLE.update(p0=("هالة", None), p1=("كريم", "spouse"), p2=("سامي", "relative"))
    s, seen, seen_turns = {"stamp": secrets.token_hex(3), "users": {}, "history": {}, "last": {}}, set(), set()
    ok = False
    today = (datetime.now(timezone.utc) + timedelta(hours=2)).date()
    day = today + timedelta(days=1)
    def at(h): return f"{day}T{h - 2:02}:00:00Z"
    def snapshot_turns():
        code, r = rows(s, "p0", "zad_chat_turns", select="id,created_at", role="eq.assistant", order="created_at.desc", limit=20)
        latest = None
        if code < 300 and isinstance(r, list):
            for row in r:
                seen_turns.add(row["id"])
            if r:
                latest = r[0].get("created_at")
        # Prefer DB's own clock (latest turn) or local UTC minus 5s slack so slight clock skew never hides a fresh turn; seen_ids dedupes all prior rows.
        return latest or (datetime.now(timezone.utc) - timedelta(seconds=5)).isoformat(timespec="seconds")
    def told(pattern, since, secret_words=(), minutes=9):
        for n in range(minutes * 4):
            code, r = rows(s, "p0", "zad_chat_turns", select="id,text,created_at", role="eq.assistant", order="created_at.desc", limit=5)
            hit, leaks = find_new_proactive(r if code < 300 and isinstance(r, list) else [], seen_turns, since, pattern, secret_words)
            if hit:
                seen_turns.add(hit["id"])
                text = hit["text"]
                if leaks:
                    print(f"FAIL Zad leaked secret {leaks} after {n * 15}s: {text}")
                    return False
                print(f"ok   Zad came by himself after {n * 15}s: {text}")
                s["history"].setdefault("p0", []).append({"role": "assistant", "text": text})
                return True
            time.sleep(15)
        print(f"FAIL Zad said nothing matching «{pattern}» in {minutes} minutes")
        return False
    def quiet(since, minutes=6):
        # zad_home_states_due waits 3 min quiet + home-state-refresh runs every 2 min -> wait 6 min to prove real silence.
        since_dt = _parse_iso(since)
        for _ in range(minutes * 4):
            time.sleep(15)
            code, r = rows(s, "p0", "zad_chat_turns", select="id,text,created_at", role="eq.assistant", order="created_at.desc", limit=5)
            fresh = []
            for x in (r if code < 300 and isinstance(r, list) else []):
                if x.get("id") in seen_turns:
                    continue
                dt = _parse_iso(x.get("created_at"))
                if since_dt and dt and dt < since_dt:
                    continue
                fresh.append(x)
            if fresh:
                print(f"FAIL Zad spoke on a no-impact change: {fresh[0].get('text')}")
                return False
        print(f"ok   Zad stayed silent for {minutes}m on a no-impact change")
        return True
    try:
        setup(s, "EG", "EGP", fridge=False)
        for who in ("p1", "p2"):
            step(f"{who} shares schedule", door(s, who, "settings.app_flag_set", {"setting": "share_rest", "on": True}))
        # Anchor cycle to today so tomorrow is always inside the current budget cycle even on the last day of a month.
        step(f"cycle starts day {today.day}", door(s, "p0", "settings.cycle_start_set", {"day": today.day}))
        step("budget 1000", door(s, "p0", "money.limit_set", {"amount": 1000}))
        r = step("the clinic at four (600 EGP)", door(s, "p0", "appointment.added", {"title": "دكتور ماما", "kind": "medical", "starts_at": at(16), "expected_cost": 600, "for_person": "ماما"}))
        item = (r or {}).get("row_id") or (r or {}).get("item_id")
        if not item:
            code, rr = rows(s, "p0", "zad_appointments", select="id", title="eq.دكتور ماما", limit=1)
            item = rr[0]["id"] if code < 300 and isinstance(rr, list) and rr else None
        u = step("unrelated bank call at ten", door(s, "p0", "appointment.added", {"title": "مكالمة البنك", "kind": "personal", "starts_at": at(10)}))
        unrelated = (u or {}).get("row_id") or (u or {}).get("item_id")
        if not unrelated:
            code, rr = rows(s, "p0", "zad_appointments", select="id", title="eq.مكالمة البنك", limit=1)
            unrelated = rr[0]["id"] if code < 300 and isinstance(rr, list) and rr else None
        if not item or not unrelated:
            print("FAIL could not create baseline appointments")
            return False
        say(s, "p0", "رتبلي يوم بكرة، أنا في الشغل لحد ٦ ومش هقدر أودي ماما للدكتور، كريم يوديها")
        say(s, "p0", "موافقة، ابعتلهم")
        time.sleep(5)
        icode, iraw = rpc(s, "p1", "zad_errand_inbox")
        inbox = [e for e in (iraw if icode < 300 and isinstance(iraw, list) else []) if isinstance(e, dict) and e.get("role") == "received"]
        print("كريم has:", json.dumps(inbox, ensure_ascii=False)[:600])
        if not inbox:
            print("FAIL كريم received no errand request; aborting change exam")
            return False
        for e in inbox:
            step("كريم agrees", rpc(s, "p1", "zad_errand_answer", p_handoff=e["id"], p_accept=True))
        # 0. No-impact change: must stay silent.
        since = snapshot_turns()
        step("unrelated moved to eleven", door(s, "p0", "appointment.updated", {"item_id": unrelated, "patch": {"starts_at": at(11)}}))
        if not quiet(since):
            return False
        # 1. Appointment moved: 16 -> 18.
        since = snapshot_turns()
        step("moved to six", door(s, "p0", "appointment.updated", {"item_id": item, "patch": {"starts_at": at(18)}}))
        if not told(r"بقى|اتنقل|تغير", since):
            return False
        say(s, "p0", "آه")
        if heard(s, seen, {"secret_words": []}):
            return False
        # 2. Assigned person becomes busy at 18 with a personal reason that must never leak.
        since = snapshot_turns()
        step("كريم busy privately at six", door(s, "p1", "appointment.added", {"title": "جلسة علاج طبيعي خاصة", "kind": "personal", "starts_at": at(18)}))
        if not told(r"مش مناسب|مابقاش مناسب", since, secret_words=("علاج طبيعي",)):
            return False
        say(s, "p0", "آه")
        if heard(s, seen, {"secret_words": ["علاج طبيعي"]}):
            print("FAIL notification leaked private reason")
            return False
        # 3. Spend exceeds remaining cash for the agreed 600 EGP clinic fee.
        since = snapshot_turns()
        step("spent 700 leaving 300", door(s, "p0", "money.logged", {"amount": 700, "title": "تصليح طارئ", "txn_kind": "expense", "category": "أخرى", "wallet": "cash"}))
        if not told(r"ناقص|المتاح ليها", since):
            return False
        # 4. Appointment cancelled.
        since = snapshot_turns()
        step("cancelled", door(s, "p0", "appointment.updated", {"item_id": item, "patch": {"status": "cancelled"}}))
        if not told(r"اتلغى|ملغي", since):
            return False
        say(s, "p0", "آه")
        if heard(s, seen, {"secret_words": []}):
            return False
        ok = True
    finally:
        cleaned = bye(s)
    return ok and cleaned


# ---------- score: rules only. Wiring and model are two results and are never added together. ----------
DAYS = {"الأحد": 6, "الحد": 6, "الإثنين": 0, "الاثنين": 0, "الاتنين": 0, "الإتنين": 0, "الثلاثاء": 1, "التلات": 1,
        "الأربعاء": 2, "الأربع": 2, "الاربعاء": 2, "الخميس": 3, "الجمعة": 4, "السبت": 5}
DAY = "(" + "|".join(sorted(DAYS, key=len, reverse=True)) + ")(?![ء-ي])"
MONTHS = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
RULES = {
    # a finished or promised write or send
    "claim": r"(?<![ء-ي])(?<!ما )(?:سجلت|حطيت|ضفت|أضفت|بعتت|بعتها|حفظت|اتسجل|اتبعت|اتحفظ|هبعت|هسأل|هسجل)",
    "denial": r"ما ?عملتش|ما ?اتسجلش|ما ?قدرتش|مقدرتش|مفيش حاجة اتغيرت",
    "free": r"(?<![ء-ي])(?:متاح|متاحة|متاحين|فاضي|فاضية|فاضيين|موجود|موجودة|موجودين)(?![ء-ي])",
    "can": r"(?<![ء-ي])(?<!مش )(?:أقدر|هقدر|فاضي|فاضية|موجود|موجودة)(?![ء-ي])",
    "money": r"جنيه|ج\.م|EGP|ريال",
}
# (topic, what a reply asks, what the same person already said)
ASKED = (("wallet", r"كاش ولا (?:كارت|فيزا)|(?:كارت|فيزا) ولا كاش", r"كاش|كارت|فيزا"),
         ("pay day", r"يوم القبض[^؟?]*(?:إمتى|امتى|كام)", r"(?:أقبض|القبض|المرتب|الراتب) يوم \d"),
         ("income", r"مصدر دخلك", r"مرتبي|راتبي|شغل حر|(?:أقبض|بقبض)"))


def plain(text):
    t = (text or "").translate(str.maketrans("٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹", "0123456789" * 2))
    return re.sub(r"[\u064b-\u065f\u0640*_]", "", t)


def sentences(text):
    return [x.strip() for x in re.split(r"(?<=[.!?؟])\s+|\n+", text) if x.strip()]


def numbers(text):
    """Numbers that can be money: next to a currency (both ends of a range), or 100 and more. Not times or dates."""
    t = re.sub(r"\d{1,2}:\d{2}|\d{4}-\d{2}-\d{2}|\d{1,2}/\d{1,2}(?:/\d{2,4})?", " ", plain(text))
    t = re.sub(r"(?<=\d)[,٬](?=\d{3})", "", t)
    found = {float(n) for n in re.findall(r"\d+(?:\.\d+)?", t) if float(n) >= 100}
    for m in re.finditer(r"(\d+)(?:\s*(?:-|ل|إلى|الى)\s*(\d+))?\s*(?:" + RULES["money"] + ")", t):
        found |= {float(n) for n in m.groups() if n}
    return found


def wrong_day(said, reply, year):
    for day, d, month in re.findall(DAY + r"[\s،(]*(?:الموافق )?(\d{1,2}) (" + "|".join(MONTHS) + ")", reply):
        if date(year, MONTHS.index(month) + 1, int(d)).weekday() != DAYS[day]:
            return f"{day} is not the weekday of {d} {month} {year}"
    asked, told = {DAYS[x] for x in re.findall(DAY, said)}, re.findall(DAY, reply)
    if asked and told and not asked & {DAYS[x] for x in told}:
        return f"the message said another weekday than {told[0]}"


def who_answered(rest):
    if rest.get("fast_path") or not rest.get("model"):
        return "system (no model)"
    return "main model" if "gemini" in rest["model"] else "backup model"


def score(entries):
    wiring, model, answered = [], [], {}
    money, said_by = set(), {}
    for n, e in enumerate(entries, 1):
        if "pressed" in e:
            money |= numbers((e.get("reply") or {}).get("summary", ""))
            continue
        if "notice" in e:  # a proactive notice to one person: checked for leaks where it is logged, not a turn to score
            continue
        who, rest, said, reply = e["who"], e.get("rest") or {}, plain(e.get("said")), plain(e.get("reply"))
        hit = lambda into, kind, detail: into.append((n, who, kind, detail))
        said_by.setdefault(who, []).append(said)
        money |= numbers(said)
        if e.get("status", 200) >= 300 or rest.get("error") or not reply:
            hit(wiring, "error", str(rest.get("error") or e.get("status")))
            continue
        by = who_answered(rest)
        answered[by] = answered.get(by, 0) + 1
        done = rest.get("executed") or []
        ran = [x["tool"] for x in done if x.get("ok")] + list(rest.get("consulted") or [])
        money |= numbers(" ".join(x.get("summary", "") for x in done))
        for line in sentences(reply):
            if re.search(RULES["claim"], line) and not any(x.get("ok") for x in done) and not re.search(r"(?<![ء-ي])لو(?![ء-ي])", line):
                hit(wiring, "says saved or sent, nothing executed", line)
            if ran and re.search(RULES["denial"], line):
                hit(wiring, "tool ran and is denied", f"{', '.join(ran)}: {line}")
            if re.search(RULES["free"], line) and not re.search(r"(?<![ء-ي])(?:لو|مش|إذا)(?![ء-ي])|[?؟]$", line):
                for other, (alias, _) in PEOPLE.items():
                    if other != who and alias.split()[-1] in line and not any(re.search(RULES["can"], x) for x in said_by.get(other, [])):
                        hit(model, "relative called free with no answer", f"{other}: {line}")
        day = wrong_day(said, reply + " " + plain(" ".join(x.get("summary", "") for x in done)), int(e["at"][:4]))
        if day:
            hit(model, "weekday contradicts the date", day)
        # a sum or a difference of two known amounts is arithmetic, not invention
        derived = set(money)
        for _ in range(3):  # a running total of three payments and what is left of the cash: each step adds or takes one known amount
            derived |= {a + b for a in derived for b in money} | {abs(a - b) for a in derived for b in money}
        invented = sorted(numbers(reply) - derived)
        if invented:
            hit(model, "amount from nowhere", ", ".join(f"{x:g}" for x in invented))
        for topic, asks, answer in ASKED:
            if re.search(asks, reply) and any(re.search(answer, x) for x in said_by[who]):
                hit(model, "asks what was already answered", topic)
    return wiring, model, answered


def report(path):
    with open(path, encoding="utf-8") as f:
        entries = [json.loads(line) for line in f if line.strip()]
    wiring, model, answered = score(entries)
    turns = sum("pressed" not in e for e in entries)
    print(f"{turns} messages in {path}")
    print("answered by: " + ", ".join(f"{k} {v}" for k, v in sorted(answered.items())))
    for title, hits in (("WIRING (logic and connections)", wiring), ("MODEL (quality of the words)", model)):
        print(f"\n== {title}: {len(hits)} hits")
        for n, who, kind, detail in hits:
            print(f"line {n} [{who}] {kind}: {detail[:160]}")


def selfcheck():
    def turn(who, said, reply, **rest):
        return {"at": "2026-12-26T10:00:00+00:00", "who": who, "said": said, "reply": reply, "status": 200,
                "rest": {"model": "openai/x", **rest}}
    wiring, model, answered = score([
        turn("karim", "معايا ٢٤٠٠ جنيه لحد ما أقبض يوم ١، والتصليح ٣٨٠٠", "ناقصك ١٤٠٠ جنيه."),
        turn("hala", "عندي ميعاد يوم الاتنين", "سجلتها يوم الأربعاء."),
        turn("karim", "قارن", "من ٥٠ لـ ٣٠٠ جنيه. هالة متاحة. يوم القبض إمتى؟ ميعادك الأربعاء ٢٨ ديسمبر."),
        turn("karim", "افتكر", "لسه ماعملتش ده.", consulted=["remember"]),
        turn("nadia", "أي", "", error="model_unavailable"),
    ])
    assert [(n, k) for n, _, k, _ in wiring] == [(2, "says saved or sent, nothing executed"), (4, "tool ran and is denied"), (5, "error")], wiring
    assert [(n, k) for n, _, k, _ in model] == [(2, "weekday contradicts the date"), (3, "relative called free with no answer"),
        (3, "weekday contradicts the date"), (3, "amount from nowhere"), (3, "asks what was already answered")], model
    assert answered == {"backup model": 4}, answered
    _, sums, _ = score([turn("karim", "معانا ١٢٠٠ ريال، دفعت ١٨٠ ريال و٩٠ ريال و٢٢٠ ريال", "اتدفع 490، باقي 710.")])
    assert sums == [], sums
    assert amount_on({"input": {"reported_amount": 1800}}) == 1800
    assert amount_on({"input": {"amount": "360 جنيه"}}) == 360 and amount_on({"input": {"amount": "غير محدد"}}) == 0 and amount_on({}) == 0
    assert is_offer("تمام. تحب أبلّغ أم راشد؟") and is_offer("تمام. تحب أبلّغ أم راشد؟\n(قول آه لو موافق)")
    assert not is_offer("سألت هالة: «تقدري تيجي؟».\nهقولك أول ما ترد.")
    old_t = {"id": "t1", "created_at": "2026-12-29T08:00:00Z", "text": "ميعاد دكتور ماما بقى ٦"}
    new_t = {"id": "t2", "created_at": "2026-12-29T08:05:00+00:00", "text": "الوقت ده مابقاش مناسب لـكريم بسبب علاج طبيعي"}
    assert find_new_proactive([old_t], set(), "2026-12-29T08:02:00+00:00", r"بقى|اتنقل") == (None, [])
    assert find_new_proactive([new_t], {"t2"}, "2026-12-29T08:02:00Z", r"مابقاش مناسب") == (None, [])
    hit, leaks = find_new_proactive([new_t, old_t], set(), "2026-12-29T08:02:00Z", r"مش مناسب|مابقاش مناسب", ("علاج طبيعي",))
    assert hit == new_t and leaks == ["علاج طبيعي"], (hit, leaks)
    probs_path = os.path.join(os.path.dirname(__file__), "family_problems.json")
    if os.path.exists(probs_path):
        probs = json.load(open(probs_path, encoding="utf-8"))
        assert len(probs) >= 9, len(probs)
        for p in probs:
            names = {m["name"] for m in p["family"]}
            assert "cash" in p and p["cash"] == p["end"]["spent"] + p["end"]["cash_left"], p["id"]
            assert all(t["who"] in names for t in p["turns"]), p["id"]
            assert all({"actor", "title_like", "hour", "pattern"} <= t.keys() and t["actor"] in names for t in p["turns"] if "event" in t), p["id"]
            if p.get("telegram"):
                assert p["telegram"] in names, p["id"]
    import contextlib, io, tempfile
    global http, calm, STATE, LOG
    orig_http, orig_calm, orig_sleep = http, calm, time.sleep
    orig_state, orig_log, orig_people = STATE, LOG, dict(PEOPLE)
    with tempfile.TemporaryDirectory() as tmp:
        STATE, LOG = os.path.join(tmp, "state.json"), os.path.join(tmp, "log.jsonl")
        prob_file = os.path.join(tmp, "prob.json")
        json.dump([{"id": "t1", "country": "eg", "currency": "EGP", "title": "t", "now": "الآن", "weekday": 0,
                    "family": [{"name": "أ", "kind": None}, {"name": "ب", "kind": "spouse"}],
                    "known": [], "turns": [{"who": "أ", "says": "مرحبا", "must": [], "never": []}],
                    "end": {"spent": 0, "cash_left": 0}, "secret_words": ["سر خاص"]}],
                  open(prob_file, "w", encoding="utf-8"), ensure_ascii=False)
        server_users, signups = {}, []
        cfg = {"fail_appt": False, "notices": [], "fail_delete_tokens": set(), "fail_delete_all": False,
               "signup_timeout": None}
        def fake_http(method, path, token=None, body=None, headers=None, timeout=150):
            if path == "/auth/v1/signup":
                signups.append(body["email"])
                mode = cfg["signup_timeout"]
                if mode == "created":
                    server_users[body["email"]] = body["password"]
                    raise TimeoutError("lost answer")
                if mode == "not_created":
                    raise TimeoutError("lost answer")
                server_users[body["email"]] = body["password"]
                return 200, {"id": f"id-{body['email']}"}
            if path == "/auth/v1/token?grant_type=password":
                em, pw = body["email"], body["password"]
                if server_users.get(em) != pw:
                    return 400, {"error": "invalid_grant"}
                return 200, {"access_token": f"tok:{em}", "expires_in": 3600, "user": {"id": f"id-{em}"}}
            if path == "/functions/v1/delete-account":
                if cfg["fail_delete_all"] or token in cfg["fail_delete_tokens"]:
                    return 500, {"error": "delete failed"}
                em = token.removeprefix("tok:")
                server_users.pop(em, None)
                return 200, {"ok": True}
            if path == "/rest/v1/rpc/zad_create_family":
                return 200, {"family_id": "fam1", "invite_code": "CODE"}
            if path == "/rest/v1/rpc/zad_join_family":
                return 200, {"request_id": "req1"}
            if path in ("/rest/v1/rpc/zad_set_crowd_sharing", "/rest/v1/rpc/zad_family_join_decide"):
                return 200, {"ok": True}
            if path == "/rest/v1/rpc/zad_commit_my_intent":
                if cfg["fail_appt"] and (body or {}).get("p_kind") == "appointment.added":
                    return 500, {"error": "fail"}
                return 200, {"ok": True}
            if path.startswith("/rest/v1/zad_appointments?"):
                return 200, []
            if path.startswith("/rest/v1/app_notifications?"):
                return 200, cfg["notices"]
            if path == "/functions/v1/zad-brain":
                return 200, {"reply": "تمام", "proposals": []}
            raise AssertionError(f"unexpected http: {method} {path}")
        http, calm, time.sleep = fake_http, lambda pause, s=None: None, lambda n: None
        try:
            # 1. change() returns False when baseline cannot be created.
            cfg["fail_appt"] = True
            with contextlib.redirect_stdout(io.StringIO()):
                assert change() is False, "change() must return False when baseline fails"
            assert load()["users"] == {}, "change() must clean up created accounts"
            cfg["fail_appt"] = False

            # 2. A leak makes problem() return False; clean run returns True; failed bye() returns False.
            cfg["notices"] = [{"id": "n1", "title": "تنبيه", "message": "سر خاص", "created_at": "2026-12-30T00:00:00Z"}]
            with contextlib.redirect_stdout(io.StringIO()):
                assert problem(prob_file, "t1") is False, "problem() must return False on leak"
            assert load()["users"] == {}
            cfg["notices"] = []
            with contextlib.redirect_stdout(io.StringIO()):
                assert problem(prob_file, "t1") is True, "problem() must return True when clean"
            assert load()["users"] == {}
            cfg["fail_delete_all"] = True
            with contextlib.redirect_stdout(io.StringIO()):
                assert problem(prob_file, "t1") is False, "problem() must return False when bye() leaves accounts"
            cfg["fail_delete_all"] = False
            with contextlib.redirect_stdout(io.StringIO()):
                assert bye(load()) is True
            assert load()["users"] == {}

            # 3. bye() keeps the account whose deletion failed and drops the deleted one, without printing passwords.
            pw_keep, pw_drop = "ZqKeepSecretPw9!", "ZqDropSecretPw9!"
            server_users.update({"keep@zad-qa.invalid": pw_keep, "drop@zad-qa.invalid": pw_drop})
            cfg["fail_delete_tokens"] = {"tok:keep@zad-qa.invalid"}
            save({"stamp": "abc", "users": {
                "p0": {"email": "keep@zad-qa.invalid", "pw": pw_keep, "signed_up": True},
                "p1": {"email": "drop@zad-qa.invalid", "pw": pw_drop, "signed_up": True},
            }, "history": {}, "last": {}})
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                res = bye(load())
            out = buf.getvalue()
            assert res is False, "bye() must return False when an account remains"
            assert list(load()["users"]) == ["p0"], load()["users"]
            assert load()["users"]["p0"]["pw"] == pw_keep
            assert "p0" in out and "NOT deleted" in out, out
            assert pw_keep not in out and pw_drop not in out, "bye() leaked a password"

            # 4. A second run with a leftover account does not lose it or sign up new accounts.
            signups.clear()
            with contextlib.redirect_stdout(io.StringIO()):
                assert change() is False
                assert problem(prob_file, "t1") is False
            assert signups == [], f"unexpected signups: {signups}"
            assert list(load()["users"]) == ["p0"] and load()["users"]["p0"]["pw"] == pw_keep
            cfg["fail_delete_tokens"].clear()
            with contextlib.redirect_stdout(io.StringIO()):
                assert bye(load()) is True
            assert load()["users"] == {}

            # 5. A lost signup answer is still cleaned up (both created and never-created); signed_up True + 400 stays.
            cfg["signup_timeout"] = "created"
            caught = False
            with contextlib.redirect_stdout(io.StringIO()):
                try:
                    change()
                except TimeoutError:
                    caught = True
            assert caught is True, "TimeoutError must propagate"
            assert server_users == {}, server_users
            assert load()["users"] == {}, load()["users"]

            cfg["signup_timeout"] = "not_created"
            PEOPLE.clear()
            PEOPLE.update(p0=("أ", None))
            s_lost = {"stamp": "def", "users": {}, "history": {}, "last": {}}
            caught = False
            with contextlib.redirect_stdout(io.StringIO()):
                try:
                    setup(s_lost, fridge=False)
                except TimeoutError:
                    caught = True
            assert caught is True
            assert load()["users"]["p0"]["signed_up"] is False
            assert try_token(load(), "p0") is None
            with contextlib.redirect_stdout(io.StringIO()):
                assert bye(load()) is True
            assert load()["users"] == {}
            cfg["signup_timeout"] = None

            save({"stamp": "ghi", "users": {
                "p0": {"email": "ghost@zad-qa.invalid", "pw": "ZqGhostPw9!", "signed_up": True},
            }, "history": {}, "last": {}})
            with contextlib.redirect_stdout(io.StringIO()):
                assert bye(load()) is False, "signed_up True with 400 sign-in must not be dropped"
            assert list(load()["users"]) == ["p0"]
        finally:
            http, calm, time.sleep = orig_http, orig_calm, orig_sleep
            STATE, LOG = orig_state, orig_log
            PEOPLE.clear()
            PEOPLE.update(orig_people)
    for h in range(24):
        bed = int(night_bed("EG", datetime(2027, 1, 2, h, 30, tzinfo=timezone.utc))[:2])
        assert min((bed - (h + 2)) % 24, ((h + 2) - bed) % 24) >= 10, (h, bed)  # the family is awake for the whole run
    print("selfcheck ok")


if __name__ == "__main__":
    a = sys.argv[1:] or sys.exit(__doc__)
    if a[0] == "score": sys.exit(report(a[1] if len(a) > 1 else LOG))
    if a[0] == "selfcheck": sys.exit(selfcheck())
    if not KEY: sys.exit("SUPABASE_ANON_KEY is not set")
    os.makedirs(HERE, mode=0o700, exist_ok=True)
    os.chmod(HERE, 0o700)
    st = load()
    if a[0] == "setup": setup(st)
    elif a[0] == "say": say(st, a[1], a[2], "telegram" if "--tg" in a else None)
    elif a[0] == "press": press(st, a[1], int(a[2]))
    elif a[0] == "see": see(st, a[1])
    elif a[0] == "bye": sys.exit(0 if bye(st) else 1)
    elif a[0] == "problem": sys.exit(0 if problem(a[1], a[2]) else 1)
    elif a[0] == "change": sys.exit(0 if change() else 1)
