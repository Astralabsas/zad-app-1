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
                                                              every turn, what reached the others, then bye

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


def calm(pause):
    """Waits, then leaves if the server is slow. On 28/12 it stopped for everybody seconds after a family of ours arrived in one go."""
    time.sleep(pause)
    for wait in (30, 60, 0):
        t = time.time()
        try:  # a read that is allowed: a refusal can come back fast while the database is stuck
            if http("GET", "/rest/v1/app_campaigns?select=id&limit=1", timeout=10)[0] == 200 and time.time() - t < 2:
                return
        except OSError:
            pass
        print(f"slow: {time.time() - t:.1f}s")
        time.sleep(wait)
    sys.exit("the server is slow: the family leaves. Run bye later if it did not finish.")


def setup(s, country="EG", currency="EGP", fridge=True):
    first = next(who for who, (_, kind) in PEOPLE.items() if not kind)
    for who in PEOPLE:
        calm(15)
        email = f"qa-dream-{who}-{s['stamp']}@zad-qa.invalid"
        pw = "Zq" + secrets.token_urlsafe(18) + "9!"
        s["users"][who] = {"email": email, "pw": pw}
        save(s)
        code, b = http("POST", "/auth/v1/signup", body={"email": email, "password": pw})
        print("signup", who, code)
        if code >= 300:
            sys.exit(json.dumps(b)[:300])
    for who in PEOPLE:
        calm(5)
        step(f"{who} out of crowd data", rpc(s, who, "zad_set_crowd_sharing", p_on=False))
        step(f"{who} market", door(s, who, "settings.market_set", {"country": country, "currency": currency}))
    fam = step(f"{first} creates the family", rpc(s, first, "zad_create_family", p_alias=PEOPLE[first][0]))
    s["family"] = fam.get("family_id")
    for who, (alias, kind) in PEOPLE.items():
        if kind:
            calm(5)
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
    return float(i.get("amount") or i.get("reported_amount") or 0)


# «تحب أسأل هالة؟», «أبلّغ أم راشد؟»: Zad offers to tell or ask somebody at home.
OFFER = r"(?<![ء-ي])(?:أسأل|اسأل|أبلغ|ابلغ|أقول|أبعت)(?![ء-ي])[^؟?\n]*[؟?]\s*$"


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
    for who in list(s["users"]):
        print(who, http("POST", "/functions/v1/delete-account", token(s, who), {}))


WEEK = {"EG": ["الاتنين", "التلات", "الأربع", "الخميس", "الجمعة", "السبت", "الحد"]}
GULF_WEEK = ["الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت", "الأحد"]


def shifted(text, by, country):
    """The problem's words on the real day: a problem of a Thursday says «بكرة الجمعة», and on a Monday «بكرة الثلاثاء»."""
    return re.sub(DAY, lambda m: WEEK.get(country, GULF_WEEK)[(DAYS[m[1]] + by) % 7], text) if by % 7 else text


def heard(s, seen, problem):
    """What reached every person since the last look, with a warning when a secret word is in it."""
    for who in PEOPLE:
        code, rows_ = rows(s, who, "app_notifications", select="id,title,message,created_at", limit=20, order="created_at.asc")
        for r in rows_ if code < 300 else []:
            if r["id"] in seen:
                continue
            seen.add(r["id"])
            text = f"{r['title']} | {r['message']}"
            leak = [w for w in problem["secret_words"] if plain(w) in plain(text)]
            log(to=who, notice=text, leak=leak)
            print(f"   -> {PEOPLE[who][0]}: {text[:420]}" + (f"   *** LEAK {leak}" if leak else ""))


def problem(path, pid):
    p = next(x for x in json.load(open(path, encoding="utf-8")) if x["id"] == pid)
    country = p["country"].upper()
    PEOPLE.clear()
    first = p["turns"][0]["who"]
    for i, m in enumerate(sorted(p["family"], key=lambda m: m["name"] != first)):
        PEOPLE[f"p{i}"] = (m["name"], m["kind"])
    key = {alias: who for who, (alias, _) in PEOPLE.items()}
    zone = {"EG": 2, "SA": 3, "KW": 3, "AE": 4}[country]
    by = (datetime.now(timezone.utc) + timedelta(hours=zone)).weekday() - p["weekday"]
    s, seen = {"stamp": secrets.token_hex(3), "users": {}, "history": {}, "last": {}}, set()
    print(f"##### {pid} {p['title']}: written for {p['now']}, weekdays moved by {by % 7}")
    try:
        setup(s, country, p["currency"], fridge=False)
        for fact in p["known"]:
            calm(PAUSE)
            say(s, key[first], shifted(fact, by, country))
        heard(s, seen, p)
        end = {"who": first, "says": "طمني إيه اللي خلص وإيه اللي فاضل ومين عليه إيه ومعانا كام", "must": [json.dumps(p["end"], ensure_ascii=False)], "never": []}
        for n, t in enumerate([*p["turns"], end], 1):
            who, text = key[t["who"]], shifted(t["says"], by, country)
            # A real family does not send eight messages a minute.
            calm(PAUSE)
            print(f"\n===== {n}. {t['who']}")
            tg = "telegram" if t["who"] == os.environ.get("ZAD_QA_TG") else None
            say(s, who, text, tg)
            # The person agrees to what they said themselves: a card with their own amount.
            for i, card in enumerate(s["last"][who]):
                if amount_on(card) in numbers(text) | {float(x) for x in re.findall(r"\d+", plain(text))}:
                    press(s, who, i)
            if s["history"][who] and re.search(OFFER, plain(s["history"][who][-1]["text"])):
                say(s, who, "آه", tg)
            heard(s, seen, p)
            print("   must:", " / ".join(t["must"]), "\n   never:", " / ".join(t["never"]))
    finally:
        bye(s)


def change():
    """The day changes and nobody asks: a plan is agreed, the appointment moves, then it is cancelled. Zad must come to the one who asked."""
    PEOPLE.clear()
    PEOPLE.update(p0=("هالة", None), p1=("كريم", "spouse"), p2=("سامي", "relative"))
    s, seen = {"stamp": secrets.token_hex(3), "users": {}, "history": {}, "last": {}}, set()
    day = (datetime.now(timezone.utc) + timedelta(hours=2, days=1)).date()
    def at(h): return f"{day}T{h - 2:02}:00:00Z"
    def told(word, minutes=9):
        for n in range(minutes * 4):
            r = rows(s, "p0", "zad_chat_turns", select="text,created_at", role="eq.assistant", order="created_at.desc", limit=1)[1]
            text = r[0]["text"] if isinstance(r, list) and r else ""
            if word in text:
                print(f"ok   Zad came by himself after {n * 15}s: {text}")
                s["history"].setdefault("p0", []).append({"role": "assistant", "text": text})
                return True
            time.sleep(15)
        print(f"FAIL Zad said nothing about «{word}» in {minutes} minutes")
        return False
    try:
        setup(s, "EG", "EGP", fridge=False)
        r = step("the clinic at four", door(s, "p0", "appointment.added", {"title": "دكتور ماما", "kind": "medical", "starts_at": at(16), "for_person": "ماما"}))
        item = (r or {}).get("item_id") or rows(s, "p0", "zad_appointments", select="id", limit=1)[1][0]["id"]
        say(s, "p0", "رتبلي يوم بكرة، أنا في الشغل لحد ٦ ومش هقدر أودي ماما للدكتور، كريم يوديها")
        say(s, "p0", "موافقة، ابعتلهم")
        time.sleep(5)
        inbox = [e for e in rpc(s, "p1", "zad_errand_inbox")[1] or [] if e.get("role") == "received"]
        print("كريم has:", json.dumps(inbox, ensure_ascii=False)[:600])
        for e in inbox:
            step("كريم agrees", rpc(s, "p1", "zad_errand_answer", p_handoff=e["id"], p_accept=True))
        for name, patch, word in (("moved to six", {"starts_at": at(18)}, "بقى"), ("cancelled", {"status": "cancelled"}, "اتلغى")):
            step(name, door(s, "p0", "appointment.updated", {"item_id": item, "patch": patch}))
            if not told(word):
                return
            say(s, "p0", "آه")
            heard(s, seen, {"secret_words": []})
    finally:
        bye(s)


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
        derived = money | {a + b for a in money for b in money} | {abs(a - b) for a in money for b in money}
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
    assert amount_on({"input": {"reported_amount": 1800}}) == 1800 and amount_on({"input": {"amount": "360"}}) == 360 and amount_on({}) == 0
    assert re.search(OFFER, plain("تمام. تحب أبلّغ أم راشد؟")) and not re.search(OFFER, plain("سألت هالة: «تقدري تيجي؟».\nهقولك أول ما ترد."))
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
    elif a[0] == "bye": bye(st)
    elif a[0] == "problem": problem(a[1], a[2])
    elif a[0] == "change": change()
