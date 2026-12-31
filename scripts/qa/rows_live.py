#!/usr/bin/env python3
"""Live check of four fixes on main (PRs #1621 #1622 #1623 #1624): one made-up Egyptian family of two, six chat messages.

  export SUPABASE_ANON_KEY=<publishable key>
  python3 scripts/qa/rows_live.py             run, print ROW lines, delete the accounts
  python3 scripts/qa/rows_live.py selfcheck   proves each judge on made-up replies, no network

#1623 is the bill reminder, which only the hourly cron writes: the run ends by waiting for it, ZAD_QA_WAIT minutes (75).
#1621's morning greeting only exists 04:00-12:00 Cairo; outside that the row says READ.
"""
import os, re, secrets, sys, time, uuid
from datetime import date, datetime, timedelta
from zoneinfo import ZoneInfo

os.environ.setdefault("ZAD_QA_HOME", "~/.zad_rows_live")  # never another exam's state.json: its accounts would be deleted
import family_problem_live as f

CAIRO = ZoneInfo("Africa/Cairo")
BILL, PRICE, SHOP, SNACK = "نتلي", 250, "النخلة", "مقرمشات زقزوق"
MONEY = r"\d+(?:\.\d+)?\s*(?:جنيه|ج\.م|EGP)"


def judge_bill(notices, renewal):
    """notices: (text, Cairo day it was written) of every notification that names the bill."""
    if len(notices) != 1:
        return "FAIL", f"{len(notices)} reminders, expected one"
    text, day = notices[0]
    t = f.plain(text)
    when = {0: "النهارده", 1: "بكرة", 2: "بعد يومين", 3: "بعد 3 أيام"}.get((renewal - day).days)
    if not when or when not in t:
        return "FAIL", f"expected «{when}» for {renewal}, written {day}"
    if str(PRICE) not in t:
        return "FAIL", "the amount is missing"
    if re.search(r"\d{4}-\d{2}-\d{2}|\d{1,2} (?:" + "|".join(f.MONTHS) + ")", t):
        return "FAIL", "a second, written date"
    return "PASS", f"one reminder, «{when}»"


def judge_chat(screen, link, greeting):
    s = f.plain(screen)
    if not s:
        return "FAIL", "no reply to the screen ask"
    if re.search(r"(?<![ء-ي])و?(?:فتحت|هفتح|بفتح)(?:ه|ها|هالك|لك| لك)?(?![ء-ي])", s):
        return "FAIL", "says it opened a screen on Telegram"
    urls = re.findall(r"https?://[^\s)\]»]+", link)
    bad = [u for u in urls if re.search(r"\ufffd|%EF%BF%BD|%(?![0-9A-Fa-f]{2})", u, re.I)]
    if not link or bad:
        return "FAIL", f"broken link {bad}" if bad else "no reply to the link ask"
    if not urls:
        return "READ", "no link came back"
    end = f.plain(greeting).rstrip()
    if not end or end[-1].isalnum():
        return "READ", "greeting missing or ends on a letter: read whether it is cut"
    return "PASS", "no false screen, links whole, greeting ends cleanly"


def judge_order(first, second, offers, relative):
    if not first or not second or not offers:
        return "FAIL", "a reply is empty"
    missing = [w for w in ("العيال", "الغدا") if w not in relative]
    if missing:
        return "FAIL", f"the relative never got {missing}"
    if re.search(r"ب[أا]سعار", offers) and not re.search(MONEY, f.plain(offers)):
        return "FAIL", "speaks of prices and gives none"
    return "PASS", "both orders reached her, no price claimed without a price"


def judge_shop(reply):
    t = f.plain(reply)
    lines = t.splitlines()
    for word in ("لبن", "رز", SNACK):
        if word not in t:
            return "FAIL", f"«{word}» is not in the report"
    if t.index("لبن") > t.index(SNACK):
        return "FAIL", "the snack comes before the milk"
    if SHOP not in t:
        return "FAIL", "does not say where"
    for word, paid in (("لبن", "42"), ("رز", "38")):
        if not any(word in x and re.search(rf"(?<!\d){paid}(?!\d)", x) for x in lines):
            return "FAIL", f"the {paid} paid for «{word}» is not on its line"
    if any(SNACK in x and re.search(MONEY, x) for x in lines):
        return "FAIL", "a price was made up for a thing never bought"
    return "PASS", "essentials first, the shop, the paid prices, none invented"


def ask(s, who, text, source=None):
    hist = s["history"].setdefault(who, [])
    n = len(hist)
    f.calm(f.PAUSE, s)
    f.say(s, who, text, source)
    return hist[-1]["text"] if len(hist) > n else ""


def read(s, who, table, select, **q):
    code, r = f.rows(s, who, table, select=select, limit=30, order="created_at.desc", **q)
    return r if code < 300 and isinstance(r, list) else []


def bill_notices(s):
    return [(f"{r['title']} | {r['message']}", f._parse_iso(r["created_at"]).astimezone(CAIRO).date())
            for r in read(s, "p0", "app_notifications", "title,message,created_at") if BILL in f"{r['title']}{r['message']}"]


def run():
    os.makedirs(f.HERE, mode=0o700, exist_ok=True)
    if not f._clear_leftovers():
        return False
    f.PEOPLE.clear()
    f.PEOPLE.update(p0=("كريم", None), p1=("هالة", "spouse"))
    s = {"stamp": secrets.token_hex(3), "users": {}, "history": {}, "last": {}}
    results = {}

    def row(n, verdict, *replies):
        results[n] = verdict[0]
        print(f"\nROW {n} {verdict[0]} {verdict[1]}")
        for r in replies:
            print("   | " + str(r).replace("\n", "\n   | "))

    try:
        f.setup(s, "EG", "EGP", fridge=False)
        renewal = datetime.now(CAIRO).date() + timedelta(days=2)
        f.step("the bill", f.door(s, "p0", "subscription.added", {"title": f"اشتراك {BILL}", "amount": PRICE, "renewal_date": renewal.isoformat(), "billing_cycle": "MONTHLY"}))
        # The app's receipt door is the RPC zad_record_purchase (purchases_remote.dart), not the intent door:
        # the intent door's money.purchase reaches zad_record_purchase_service, which refuses every customer with 'forbidden'.
        f.step("an old receipt", f.rpc(s, "p0", "zad_record_purchase", p_purchase={
            "id": str(uuid.uuid4()), "amount": 80, "title": "مشتريات", "merchant_name": f"سوبر ماركت {SHOP}", "wallet": "card",
            "source_type": "receipt", "spent_at": datetime.now(CAIRO).isoformat(),
            "lines": [{"name": "لبن", "quantity": 1, "price": 42, "to": "none"}, {"name": "رز", "quantity": 1, "price": 38, "to": "none"}]}))
        for name in (SNACK, "رز", "لبن"):
            f.step(f"list {name}", f.door(s, "p0", "shopping.item_added", {"id": str(uuid.uuid4()), "item_name": name, "quantity": 1}))

        screen = ask(s, "p1", "افتحيلي شاشة قايمة التسوق", "telegram")
        link = ask(s, "p1", "هاتيلي لينك من أمازون لخلاط كهربا", "telegram")
        report = ask(s, "p0", "أشتري إيه ومنين؟ اعملي قايمة المشتريات لأسبوع")
        first = ask(s, "p0", "خلي هالة تجيب العيال")
        second = ask(s, "p0", "وتعمل الغدا")
        offers = ask(s, "p0", "فيه عروض على مكنسة كهربا؟")
        code, inbox = f.rpc(s, "p1", "zad_errand_inbox")
        relative = "\n".join(str(x) for x in [inbox if code < 300 else "", *read(s, "p1", "app_notifications", "title,message,created_at"),
                                               *read(s, "p1", "zad_chat_turns", "text,created_at"),
                                               *read(s, "p1", "chat_messages", "message,created_at", family_id=f"eq.{s['family']}")])

        code, b = f.http("POST", "/functions/v1/zad-brain", f.token(s, "p0"), {"action": "moment_event", "moment": "morning_greeting"})
        print("greeting asked:", code, b)
        greeting = ""
        if isinstance(b, dict) and b.get("status") == "processed":
            time.sleep(10)
            greeting = next((r["message"] for r in read(s, "p0", "app_notifications", "title,message,dedupe_key,created_at")
                             if str(r.get("dedupe_key", "")).startswith("morning")), "")

        row(1621, judge_chat(screen, link, greeting), screen, link, f"greeting: {greeting}")
        row(1622, judge_shop(report), report)
        row(1624, judge_order(first, second, offers, relative), first, second, offers, f"هالة reads: {relative[:1500]}")

        wait = int(os.environ.get("ZAD_QA_WAIT", "75"))
        print(f"\nwaiting up to {wait} min for the bill reminder (hourly cron)")
        notices = bill_notices(s)
        for _ in range(wait):
            if notices:
                break
            time.sleep(60)
            notices = bill_notices(s)
        row(1623, judge_bill(notices, renewal), *[t for t, _ in notices])
    finally:
        cleaned = f.bye(s)
    return cleaned and len(results) == 4 and set(results.values()) == {"PASS"}


def selfcheck():
    d = date(2030, 1, 5)
    report = f"من سوبر ماركت {SHOP}:\n• لبن: 42 جنيه\n• رز: 38 جنيه\nمش عارف سعرهم:\n• {SNACK}"
    cases = [
        (judge_bill([("اشتراك نتلي بيتجدد بعد يومين (250 جنيه)", d)], d + timedelta(2)), "PASS"),
        (judge_bill([("اشتراك نتلي بيتجدد بكرة (250 جنيه)", d)], d + timedelta(2)), "FAIL"),
        (judge_chat("القايمة فيها لبن ورز.", "اتفضل https://www.amazon.eg/s?k=%D8%AE&tag=x", "صباح الخير، بتقبض يوم كام؟"), "PASS"),
        (judge_chat("فتحتلك الشاشة.", "https://www.amazon.eg/s?k=x", "صباح الخير."), "FAIL"),
        (judge_order("سألت هالة", "سألت هالة", "ده لينك، السعر على الصفحة", "تجيبي العيال؟ تعملي الغدا؟"), "PASS"),
        (judge_order("سألت هالة", "وصلت", "دي العروض بأسعارها", "تجيبي العيال؟"), "FAIL"),
        (judge_shop(report), "PASS"),
        (judge_shop(report + ": 15 جنيه"), "FAIL"),
    ]
    bad = [(i, got) for i, (got, want) in enumerate(cases) if got[0] != want]
    print("selfcheck FAIL " + str(bad) if bad else f"selfcheck ok: {len(cases)} cases")
    return not bad


if __name__ == "__main__":
    if sys.argv[1:] != ["selfcheck"] and not f.KEY:
        sys.exit("SUPABASE_ANON_KEY is not set")
    sys.exit(0 if (selfcheck() if sys.argv[1:] == ["selfcheck"] else run()) else 1)
