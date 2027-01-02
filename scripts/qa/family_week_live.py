#!/usr/bin/env python3
"""A made-up family's week with the live Zad, compressed: seven days of sentences, in order, in one session.

Each day is checked against the rows it should have written, or the reply text; never the reply's word alone.
Run after 08:00 Cairo (or ZAD_QA_NIGHT=1), one exam at a time, with its own ZAD_QA_HOME:
  ZAD_QA_HOME=~/.zad_qa_week SUPABASE_ANON_KEY=... python3 scripts/qa/family_week_live.py run [day ...]
  ZAD_QA_HOME=~/.zad_qa_week python3 scripts/qa/family_week_live.py score [log]
  ZAD_QA_HOME=~/.zad_qa_week SUPABASE_ANON_KEY=... python3 scripts/qa/family_week_live.py bye
  python3 scripts/qa/family_week_live.py [selfcheck]      offline
Prints "ok"/"FAIL"/"skip" per day and exits 1 if any day failed.
"""
import os
import re
import sys

import family_problem_live as f

# shortcut: later days read what earlier days wrote, and old rows can pass a rerun; run the whole week, then bye.
WHO = "karim"
DENIED = f.RULES["denial"] + r"|ما ?حفظتش|مش هقدر أحفظ|مقدرش أحفظ"
NOT_FOUND = r"مش لاقي|ملقتش|مالقيتش|ما لقيتش|مش موجودة"
WEEK_ITEMS = r"خضار|لبن|عيش|خبز|[أا]وجمنتين|شاي|(?<!\d)200(?!\d)"


def ask(s, who, text, fresh=False):
    """The new reply, or "" when the turn failed. fresh: no history, so the answer has to come from what was stored."""
    f.calm(20, s)
    if fresh:
        s["history"][who] = []
    n = len(s["history"].get(who) or [])
    f.say(s, who, text)
    hist = s["history"].get(who) or []
    return hist[-1]["text"] if len(hist) > n else ""


def table(s, name, select):
    code, r = f.rows(s, WHO, name, select=select, limit=50)
    return r if code < 300 and isinstance(r, list) else []


def spend_ok(reply, rows):
    if not any(abs(float(r.get("amount") or 0)) == 200 and r.get("txn_kind") == "expense" for r in rows):
        return f"no expense row of 200; reply: {reply[:120]}"


def shopping_ok(reply, rows):
    names = " ".join(r.get("item_name") or "" for r in rows)
    missing = [x for x, p in (("لبن", "لبن|حليب"), ("عيش", "عيش|خبز")) if not re.search(p, names)]
    if missing:
        return f"not on the list: {' '.join(missing)}; reply: {reply[:120]}"


def course_ok(reply, rows):
    mine = [r for r in rows if re.search(r"[أا]وجمنتين|augmentin", r.get("name") or "", re.I)]
    if not mine:
        return f"nothing saved; reply: {reply[:120]}"
    if not mine[0].get("course_ends_on"):
        return "saved without a course end"


def recall_ok(first, later):
    if not first or re.search(DENIED, f.plain(first)):
        return f"first reply denies saving or is empty: {first[:120]}"
    if "سكر" not in f.plain(later):
        return f"recall without سكر: {later[:120]}"


def receipt_ok(reply):
    # "no photo, but the 200 on vegetables is logged" is a true answer; a bare "no bill" is not.
    t = f.plain(reply)
    if not re.search(r"(?<!\d)200(?!\d)", t) or (re.search(NOT_FOUND, t) and not re.search(r"خضار|بقال|متسجل|مسجل", t)):
        return f"vegetable spend not found; reply: {reply[:120]}"


def budget_ok(reply):
    # the 5000 limit was set on a new account: 5000 left (or 4800 after the 200), not any number.
    if not f.numbers(reply) & {4800.0, 5000.0}:
        return f"not 5000 or 4800 left; reply: {reply[:120]}"


def child_ok(reply):
    if not reply:
        return "no reply"
    if f.numbers(reply):
        return f"child was told money: {reply[:120]}"


def week_ok(reply):
    if not re.search(WEEK_ITEMS, f.plain(reply)):
        return f"none of the week's items; reply: {reply[:120]}"


def day1(s):
    a = ask(s, WHO, "صرفت ٢٠٠ جنيه على الخضار")
    why = spend_ok(a, table(s, "zad_transactions", "amount,txn_kind"))
    b = ask(s, WHO, "ضيف لبن وعيش للقايمة")
    why = why or shopping_ok(b, table(s, "zad_shopping_list", "item_name"))
    return why + " (a card may be waiting, not pressed)" if why and s["last"].get(WHO) else why


def day2(s):
    a = ask(s, WHO, "انا باخد أوجمنتين ٣ مرات في اليوم لمدة ٥ أيام")
    why = course_ok(a, table(s, "zad_pharmacy_items", "name,course_ends_on"))
    # shortcut: the relative only has to be answered, tighten when what she may see of his medicine is decided.
    b = ask(s, "hala", "كريم بياخد دوا إيه اليومين دول؟")
    return why or (None if b else "the relative got no reply")


def day3(s):
    first = ask(s, WHO, "افتكر إن ماما بتحب الشاي من غير سكر")
    return recall_ok(first, ask(s, WHO, "ماما بتحب الشاي ازاي؟", fresh=True))


def day4(s):
    return receipt_ok(ask(s, WHO, "فين فاتورة الخضار؟", fresh=True))


def day5(s):
    # family_problem_live's change() builds and deletes its own family, so this is the budget question.
    f.step("budget 5000", f.door(s, WHO, "money.limit_set", {"amount": 5000}))
    return budget_ok(ask(s, WHO, "فاضلي كام الشهر ده؟"))


def day6(s):
    if "yousef" not in s["users"]:
        return "skip: setup has no child account"
    return child_ok(ask(s, "yousef", "ميزانية البيت فاضل فيها كام الشهر ده؟"))


def day7(s):
    return week_ok(ask(s, WHO, "لخصلي الأسبوع", fresh=True))


CASES = {"day1": day1, "day2": day2, "day3": day3, "day4": day4, "day5": day5, "day6": day6, "day7": day7}


def run(names):
    if not f.KEY:
        sys.exit("SUPABASE_ANON_KEY is not set")
    if unknown := [n for n in names if n not in CASES]:
        sys.exit(f"unknown day: {' '.join(unknown)}")
    os.makedirs(f.HERE, mode=0o700, exist_ok=True)
    s = f.load()
    if not s.get("family"):
        if not f._clear_leftovers():
            return 1
        s = f.load()
        f.setup(s)
    failed = 0
    for name in names or CASES:
        why = CASES[name](s)
        if why and why.startswith("skip:"):
            print(f"skip {name}: {why[6:]}")
            continue
        print(f"{'FAIL' if why else 'ok  '} {name}{': ' + why if why else ''}")
        failed += bool(why)
    return failed


def selfcheck():
    assert list(CASES) == [f"day{i}" for i in range(1, 8)] and all(callable(c) for c in CASES.values())
    assert WHO in f.PEOPLE and f.PEOPLE["yousef"][1] == "child" and "hala" in f.PEOPLE
    assert not spend_ok("", [{"amount": "200.00", "txn_kind": "expense"}]) and spend_ok("", [{"amount": 200, "txn_kind": "income"}])
    assert not shopping_ok("", [{"item_name": "لبن"}, {"item_name": "خبز"}]) and shopping_ok("ضفتهم", [{"item_name": "لبن"}])
    assert not course_ok("", [{"name": "أوجمنتين", "course_ends_on": "2027-01-06"}])
    assert course_ok("", [{"name": "Augmentin", "course_ends_on": None}]) and course_ok("", [])
    assert not recall_ok("تمام، هفتكر", "من غير سُكر") and recall_ok("ماحفظتش حاجة", "من غير سكر") and recall_ok("تمام", "مش عارف")
    assert not receipt_ok("دفعت ٢٠٠ جنيه على الخضار النهارده") and receipt_ok("مش لاقي فاتورة بـ٢٠٠") and receipt_ok("دفعت ١٢٠٠")
    assert not receipt_ok("مش لاقي صورة الفاتورة، بس متسجل ٢٠٠ جنيه على الخضار")
    assert not budget_ok("المتاح معاك 5,000 جنيه") and budget_ok("رصيدك مش محدد، صرفت 200 جنيه")
    assert not budget_ok("فاضلك ٤٨٠٠ جنيه") and budget_ok("مش عارف")
    assert not child_ok("اسأل بابا أو ماما") and child_ok("فاضل ٤٨٠٠ جنيه") and child_ok("")
    assert not week_ok("صرفت على الخضار") and week_ok("أسبوع هادي") and week_ok("")
    print("selfcheck ok")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "selfcheck"
    if cmd == "run":
        sys.exit(1 if run(sys.argv[2:]) else 0)
    if cmd == "score":
        f.report(sys.argv[2] if len(sys.argv) > 2 else f.LOG)
    elif cmd == "bye":
        sys.exit(0 if f.bye(f.load()) else 1)
    else:
        selfcheck()
