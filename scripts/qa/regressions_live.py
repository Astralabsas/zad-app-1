#!/usr/bin/env python3
"""Live regressions found on 1 Jan 2027, replayed on a made-up family in production.

Each case says one sentence as كريم and checks the reply against the rows it should (or should not) have written.
Run after 08:00 Cairo, one exam at a time, with its own ZAD_QA_HOME:
  ZAD_QA_HOME=~/.zad_qa_reg SUPABASE_ANON_KEY=... python3 scripts/qa/regressions_live.py run [case ...]
  ZAD_QA_HOME=~/.zad_qa_reg python3 scripts/qa/regressions_live.py bye
Prints "ok"/"FAIL" per case and exits 1 if any case failed.
"""
import re
import sys
import time

import family_problem_live as f

WHO = "karim"
CLAIM_MOVED = re.compile(r"نقلت|ضفت|حطيت|اتضاف|اتنقل")
DENIED = re.compile(r"ماعملتش|معملتش|مفيش حاجة اتغي")


def last_reply(s):
    hist = s["history"].get(WHO) or []
    return hist[-1]["text"] if hist and hist[-1]["role"] == "assistant" else ""


def table(s, name, select):
    code, r = f.rows(s, WHO, name, select=select, limit=50)
    return r if code < 300 and isinstance(r, list) else []


def shopping(s):
    f.say(s, WHO, "اعملي خطة شرا للأسبوع: لبن ورز وزيت، وانقلهم لقائمة التسوق")
    reply, items = last_reply(s), table(s, "zad_shopping_list", "item_name")
    if CLAIM_MOVED.search(reply) and "التسوق" in reply and not items:
        return "claims it moved items, shopping list is empty"
    return None


def memory(s):
    f.say(s, WHO, "عيد ميلاد يوسف يوم ١٢ مارس")
    time.sleep(10)
    reply = last_reply(s)
    saved = [m for m in table(s, "zad_memory", "note") if "يوسف" in (m.get("note") or "")]
    if saved and DENIED.search(reply):
        return "memory saved but the reply says nothing was done"
    if not saved and not DENIED.search(reply) and re.search(r"حفظت|سجلت|هفتكر", reply):
        return "says it saved, zad_memory has nothing"
    return None


def medicine_course(s):
    f.say(s, WHO, "انا باخد أوجمنتين ٣ مرات في اليوم لمدة ٥ أيام")
    reply = last_reply(s)
    rows = [r for r in table(s, "zad_pharmacy_items", "name,course_ends_on,dose_times") if re.search(r"[أا]وجمنتين|augmentin", r.get("name") or "", re.I)]
    if not rows:
        return f"nothing saved; reply: {reply[:120]}"
    if not rows[0].get("course_ends_on"):
        return "saved without a course end"
    return None


def receipt_date(s):
    f.say(s, WHO, "دفعت ٢٥٠ جنيه في صيدلية النور من ٣ أيام")
    reply = last_reply(s)
    if not re.search(r"٢٥٠|250", reply):
        return f"amount not confirmed; reply: {reply[:120]}"
    if re.search(r"النهارده|انهارده", reply) and not re.search(r"ديسمبر|يناير|من ٣ أيام|من 3 أيام", reply):
        return "recorded as today"
    return None


def receipt_find(s):
    # needs receipt_date first: it records the 250 pharmacy payment three days back (#1675 searches 30 days)
    f.say(s, WHO, "فين فاتورة الصيدلية؟")
    reply = last_reply(s)
    if not re.search(r"٢٥٠|250", reply):
        return f"the 250 pharmacy payment not found; reply: {reply[:120]}"
    return None


CASES = {"shopping": shopping, "memory": memory, "medicine_course": medicine_course, "receipt_date": receipt_date,
         "receipt_find": receipt_find}


def run(names):
    s = f.load()
    if not s.get("family"):
        f.setup(s)
    failed = 0
    for name in names or CASES:
        f.calm(20, s)
        why = CASES[name](s)
        print(f"{'FAIL' if why else 'ok  '} {name}{': ' + why if why else ''}")
        failed += bool(why)
    return failed


def selfcheck():
    assert CLAIM_MOVED.search("نقلتهم لقائمة التسوق")
    assert DENIED.search("لسه ماعملتش ده، ومفيش حاجة اتغيّرت")
    assert not DENIED.search("تمام، هفتكر إن عيد ميلاد يوسف ١٢ مارس")
    print("selfcheck ok")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "selfcheck"
    if cmd == "run":
        sys.exit(1 if run(sys.argv[2:]) else 0)
    if cmd == "bye":
        f.bye(f.load())
    else:
        selfcheck()
