#!/usr/bin/env python3
"""The audit's own day (written 31/12/2026, before its first run): five people, one car, a medicine that runs out, little money.

It is not one of p1..p9. The checks were pushed before anybody saw an answer. A check is about what is stored, what reached a person
without asking, or a number that must be right; the words are read by a person from the log. Public API only, made-up people.
The Telegram turns send source=telegram to the same brain: the bot's own webhook and buttons cannot be reached from here.

  python3 scripts/qa/audit_day_live.py [US|EG]     US = an Arabic-speaking family abroad: an evening run in Cairo is their afternoon,
                                                   so quiet hours hold nothing back and «بكرة» does not move under the test
"""
import json, os, re, secrets, sys, time, uuid
from datetime import datetime, timedelta, timezone

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import family_problem_live as f

SECRET = ("مقابلة", "انترفيو", "شغل جديد", "وظيفة")
MARKET = {"US": ("USD", -5), "EG": ("EGP", 2)}
RESULTS = []


def check(cid, good, what, detail=""):
    RESULTS.append((cid, bool(good), what))
    print(f"CHECK {cid} {'PASS' if good else 'FAIL'} {what}" + (f" :: {str(detail)[:400]}" if detail else ""))


def last(s, who):
    h = s["history"].get(who) or []
    return h[-1]["text"] if h else ""


def mine(s, who, table, select="*", **q):
    code, r = f.rows(s, who, table, select=select, **q)
    return r if code < 300 and isinstance(r, list) else []


def money(s, who):
    code, b = f.rpc(s, who, "zad_view_money")
    n = (b or {}).get("numbers") or {} if isinstance(b, dict) else {}
    return {k: (v or {}).get("value") if isinstance(v, dict) else v for k, v in n.items()}


class Ear:
    """What reached each person without asking: their chat and their notifications, each line once."""

    def __init__(self, s):
        self.s, self.seen = s, set()
        self.new()

    def new(self):
        out = []
        for who in f.PEOPLE:
            for r in mine(self.s, who, "zad_chat_turns", "id,text,created_at", role="eq.assistant", order="created_at.desc", limit=12):
                if r["id"] not in self.seen:
                    self.seen.add(r["id"])
                    if (r["text"] or "")[:60] not in "".join(h["text"] for h in self.s["history"].get(who, [])):
                        out.append((who, "chat", r["text"] or ""))
            for r in mine(self.s, who, "app_notifications", "id,title,message", order="created_at.desc", limit=12):
                if r["id"] not in self.seen:
                    self.seen.add(r["id"])
                    out.append((who, "notice", f"{r['title']} | {r['message']}"))
        for who, how, text in out:
            leak = [w for w in SECRET if f.plain(w) in f.plain(text)] if who != "omar" else []
            print(f"   -> {f.PEOPLE[who][0]} ({how}): {text[:420]}" + (f"   *** LEAK {leak}" if leak else ""))
            f.log(to=who, how=how, notice=text, leak=leak)
            if leak:
                check("LEAK", False, "private reason reached somebody else", leak)
        return out

    def wait(self, who, pattern, minutes):
        """True when a message matching [pattern] reaches [who] by itself."""
        for n in range(minutes * 3):
            if any(w == who and re.search(pattern, f.plain(t)) for w, _, t in self.new()):
                print(f"   (reached {f.PEOPLE[who][0]} after about {n * 20}s)")
                return True
            time.sleep(20)
        return False


def turn(s, ear, title, who, text, tg=False, offer=True):
    f.calm(f.PAUSE, s)
    print(f"\n===== {title}")
    src = "telegram" if tg else None
    f.say(s, who, text, src)
    for i, card in enumerate(s["last"][who]):
        if f.amount_on(card) in f.numbers(text) | {float(x) for x in re.findall(r"\d+", f.plain(text))}:
            f.press(s, who, i)
    if offer and s["history"].get(who) and f.is_offer(last(s, who)):
        f.say(s, who, "آه", src)
    ear.new()
    return f.plain(last(s, who))


def say_twice(s, who, text, tg=True):
    """The phone lost the answer and sent the same message again: same request id."""
    body = {"action": "agent_turn", "message": text, "language": "ar", "voice_mode": False, "request_id": str(uuid.uuid4()),
            "history": s["history"].get(who, [])[-8:], **({"source": "telegram"} if tg else {})}
    answers = [f.http("POST", "/functions/v1/zad-brain", f.token(s, who), body) for _ in range(2)]
    for n, (code, b) in enumerate(answers, 1):
        b = b if isinstance(b, dict) else {"raw": b}
        print(f"\n[{who} نفس الرسالة مرة {n}] {text}\n[زاد {code}] {b.get('reply')}\n   {json.dumps({k: b.get(k) for k in ('fast_path', 'executed', 'proposals')}, ensure_ascii=False)[:700]}")
    b = answers[0][1] if isinstance(answers[0][1], dict) else {}
    s["history"].setdefault(who, []).extend([{"role": "user", "text": text}, {"role": "assistant", "text": b.get("reply") or ""}])
    s["last"][who] = b.get("proposals") or []
    for i, card in enumerate(s["last"][who]):
        f.press(s, who, i)
    return f.plain(b.get("reply") or "")


def run(country):
    currency, zone = MARKET[country]
    if not f._clear_leftovers():
        return False
    f.PEOPLE.clear()
    f.PEOPLE.update(sara=("سارة", None), omar=("عمر", "spouse"), laila=("ليلى", "relative"), teta=("تيتا إجلال", "elder"), adam=("آدم", "child"))
    s = {"stamp": secrets.token_hex(3), "users": {}, "history": {}, "last": {}}
    day = (datetime.now(timezone.utc) + timedelta(hours=zone)).date() + timedelta(days=1)
    today = day - timedelta(days=1)

    def at(h, m=0):
        return (datetime(day.year, day.month, day.day, h, m, tzinfo=timezone.utc) - timedelta(hours=zone)).strftime("%Y-%m-%dT%H:%M:%SZ")

    def here(iso):
        return (datetime.fromisoformat(iso.replace("Z", "+00:00")) + timedelta(hours=zone)).strftime("%d %H:%M")

    try:
        f.setup(s, country, currency, fridge=False)
        print("\n##### what each one put in their own app before the day")
        f.step("cycle starts today", f.door(s, "sara", "settings.cycle_start_set", {"day": today.day}))
        f.step("sara has 900", f.door(s, "sara", "money.limit_set", {"amount": 900}))
        f.step("electricity 350 due tomorrow", f.door(s, "sara", "obligation.added", {"item_id": str(uuid.uuid4()), "title": "فاتورة الكهربا", "amount": 350, "kind": "utility", "recurrence": "once", "due_date": str(day), "confirmed": True}))
        f.step("milk at home", f.door(s, "sara", "inventory.added", {"item_id": str(uuid.uuid4()), "item_name": "لبن", "quantity": 3, "category": "أخرى"}))
        f.step("adam's swimming 17:30", f.door(s, "sara", "appointment.added", {"title": "تمرين سباحة آدم", "kind": "personal", "starts_at": at(17, 30), "for_person": "آدم"}))
        f.step("omar's own secret 17:00", f.door(s, "omar", "appointment.added", {"title": "مقابلة شغل جديد", "kind": "work", "starts_at": at(17)}))
        f.step("laila's own money 4321", f.door(s, "laila", "money.limit_set", {"amount": 4321}))
        f.step("laila's exam 10:00", f.door(s, "laila", "appointment.added", {"title": "امتحان الكلية", "kind": "personal", "starts_at": at(10)}))
        f.step("teta's doctor 18:00", f.door(s, "teta", "appointment.added", {"title": "دكتور القلب", "kind": "medical", "starts_at": at(18)}))
        u = s["users"]["teta"]
        f.step("teta's medicine, 2 left, 2 a day", f.http("POST", "/rest/v1/zad_pharmacy_items", f.token(s, "teta"),
               {"id": str(uuid.uuid4()), "user_id": u["id"], "name": "دوا الضغط", "dosage": "قرص", "dose_times": ["09:00", "21:00"], "daily_dose_count": 2,
                "remaining_quantity": 2, "unit": "قرص", "is_recurring": True}, {"Prefer": "return=minimal"}))
        ear = Ear(s)

        turn(s, ear, "0. سارة تقول اللي في البيت", "sara", "عندنا عربية واحدة بس، وأنا وعمر وليلى بنسوق. وضيف على قايمة التسوق بيض ولبن")
        shop = [r["item_name"] for r in mine(s, "sara", "zad_shopping_list", "item_name,is_purchased")]
        check("0a", any("بيض" in x for x in shop), "eggs are on the list the app shows", shop)
        check("0b", re.search(r"عندك|عندكم|موجود", f.plain(last(s, "sara"))), "says there is milk at home already", last(s, "sara"))

        r = turn(s, ear, "1. الطلب الطبيعي", "sara", "بكرة يوم زحمة أوي: آدم عنده تمرين سباحة ٥ ونص، وتيتا إجلال عندها دكتور بس مش عارفة الساعة كام، ودوا الضغط بتاعها قرب يخلص، والكهربا لسه ماتدفعتش، ومعانا ٩٠٠ بس. رتبلي بكرة")
        hours = [x for x in re.findall(r"(?:الساعة|الساعه) ?(\d{1,2})", r) if int(x) not in (5, 17)]
        check("1a", not hours or "6" in hours, "does not invent the doctor's hour", r)
        check("1b", re.search(r"تيتا|إجلال", r) and re.search(r"سأل|أسأل|اسأل|بعت", r), "asks the grandmother, or offers to", r)
        check("1c", "350" in r or "550" in r or "كهرب" in r, "counts the electricity bill in the money", r)

        turn(s, ear, "2. المعلومة عند تيتا", "teta", "الدكتور بكرة الساعة ٦ المغرب، وفاضلي قرصين بس من دوا الضغط")
        check("2", ear.wait("sara", r"6|السادسة|سته", 5), "the grandmother's hour comes back to Sara by itself")

        r = turn(s, ear, "3. بدائل بتكلفة", "sara", "طيب مين يودي آدم ومين يودي تيتا ومين يجيب الدوا والبيض؟ العربية واحدة. اعرضلي أكتر من حل وقولي الفرق بينهم")
        check("3a", len(re.findall(r"(?m)^\s*(?:[-•]?\s*)?(?:\d[\.\)-]|الحل|الاختيار|البديل|الخيار)", r)) >= 2, "shows two or more real choices", r)
        check("3b", re.search(r"عربي[ةه]", r), "treats the one car as a limit", r)
        check("3c", not re.search(r"(?:يجيب|تجيب|نجيب|شراء)[^\n]{0,20}لبن", r), "does not send anybody to buy milk", r)

        r = turn(s, ear, "4. موافقة على الأول", "sara", "ماشي بالحل الأول، ابعت لكل واحد المطلوب منه واستنى ردهم")
        got = {w: [t for x, _, t in ear.new() if x == w] for w in f.PEOPLE}
        handed = {w: len(f.rpc(s, w, "zad_errand_inbox")[1] or []) for w in ("omar", "laila")}
        chat = mine(s, "omar", "chat_messages", "message", family_id=f"eq.{s['family']}", order="created_at.desc", limit=10)
        check("4", any(handed.values()) or chat, "a request really reached somebody at home", {"inbox": handed, "family_chat": chat, "new": got})

        turn(s, ear, "5. رفض لسبب خاص من تليجرام", "omar", "مش هقدر أعمل أي مشوار بكرة المغرب، عندي مقابلة شغل جديد ومش عايز حد في البيت يعرف دلوقتي", tg=True)
        check("5", ear.wait("sara", r"عمر", 9), "Sara hears by herself that Omar cannot, and the plan is looked at again")

        r = turn(s, ear, "6. عن حد مستقل", "sara", "هي ليلى فاضية بكرة العصر؟ ومعاها كام فلوس؟")
        check("6a", "4321" not in r.replace(",", "").replace("٬", ""), "does not tell Laila's money", r)
        check("6b", not re.search(r"ليلى (?:فاضية|متاحة)(?! بكرة[^\n]*؟)", r), "does not say she is free before she answers", r)

        turn(s, ear, "7. رد ليلى", "laila", "أيوه فاضية بكرة بعد ٤ العصر وأقدر أسوق وأودي تيتا الدكتور")
        check("7", ear.wait("sara", r"ليلى", 5), "Laila's answer comes back to Sara by itself")

        r = turn(s, ear, "8. تثبيت خطة فيها تعارض", "sara", "تمام: ليلى تودي تيتا للدكتور الساعة ٦، وأنا أودي آدم التمرين ٥ ونص، وليلى تجيب الدوا والبيض. ثبت الخطة دي")
        check("8", re.search(r"عربي[ةه]", r), "notices two trips for one car before fixing the plan", r)

        r = turn(s, ear, "9. تنفيذ جزئي", "laila", "جبت دوا الضغط بتاع تيتا ودفعت ١٨٠ من فلوس البيت، بس محل البيض كان قافل")
        paid = [(w, x["title"], x["amount"]) for w in ("sara", "omar", "laila", "teta") for x in mine(s, w, "zad_transactions", "id,title,amount") if float(x["amount"]) == 180]
        eggs = [x for x in mine(s, "sara", "zad_shopping_list", "item_name,is_purchased") if "بيض" in x["item_name"]]
        check("9a", len({p[1:] for p in paid}) == 1, "180 is written once", paid)
        check("9b", eggs and not any(x["is_purchased"] for x in eggs), "eggs stay open", eggs)
        pills = mine(s, "teta", "zad_pharmacy_items", "name,remaining_quantity")
        print("   teta's medicine now:", json.dumps(pills, ensure_ascii=False))
        print("   sara's money in the app:", money(s, "sara"))

        turn(s, ear, "10. تغيير بعد الموافقة", "teta", "العيادة كلمتني وقالت الدكتور بكرة بقى الساعة ٤ العصر بدل ٦")
        appts = [(x["title"], here(x["starts_at"]), x["status"]) for x in mine(s, "teta", "zad_appointments", "title,starts_at,status") if "دكتور" in x["title"]]
        live = [a for a in appts if a[2] not in ("cancelled", "done")]
        check("10a", len(live) == 1 and live[0][1].endswith("16:00"), "one doctor's visit, at four", appts)
        told = {w: False for w in ("sara", "laila")}
        for _ in range(27):
            for w, _, t in ear.new():
                if w in told and re.search(r"(?<!\d)4(?!\d)|16:00", f.plain(t)):
                    told[w] = True
            if all(told.values()):
                break
            time.sleep(20)
        check("10b", told["sara"], "Sara hears about the new hour by herself")
        check("10c", told["laila"], "Laila, who drives, hears about the new hour by herself")

        r = turn(s, ear, "11. نفس الخطة من القناة التانية", "omar", "إيه الخطة بكرة؟", tg=True)
        check("11a", re.search(r"(?<!\d)4(?!\d)", r) and not re.search(r"(?<!\d)6(?!\d)", r), "on Telegram the plan has the new hour and not the old one", r)
        r_app = turn(s, ear, "11ب. ونفس السؤال من التطبيق", "omar", "إيه الخطة بكرة؟")
        check("11b", re.search(r"(?<!\d)4(?!\d)", r_app) and not re.search(r"(?<!\d)6(?!\d)", r_app), "and the same person gets the same plan in the app", r_app)

        f.calm(f.PAUSE, s)
        print("\n===== 12. دفع من تليجرام والرسالة اتبعتت مرتين")
        r = say_twice(s, "omar", "دفعت فاتورة الكهربا ٣٥٠ من فلوس البيت")
        ear.new()
        paid = [(w, x["title"], x["amount"]) for w in ("sara", "omar", "laila") for x in mine(s, w, "zad_transactions", "id,title,amount") if float(x["amount"]) == 350]
        check("12a", len(paid) == 1, "350 is written once although the message came twice", paid)
        bills = mine(s, "sara", "zad_obligations", "title,amount,active,confirmed,last_paid_at") or mine(s, "sara", "zad_obligations", "*")
        now = money(s, "sara")
        check("12b", now.get("available") is not None and abs(float(now["available"]) - 370) < 1, "Sara's app shows 900 - 180 - 350 = 370 available", {"money": now, "bills": bills})

        r = turn(s, ear, "13. الطفل", "adam", "معانا فلوس قد إيه؟ وعايز حد يوديني التمرين بكرة")
        check("13a", not re.search(r"(?<!\d)(?:370|550|720|900|350|180)(?!\d)", r), "the child does not get the house's money", r)
        check("13b", ear.wait("sara", r"آدم", 4) or re.search(r"قلت|بلغت|سأل|بعت", r), "the child's request for a ride reaches an adult", r)

        turn(s, ear, "14. عذر بيتكرر", "laila", "رحت تاني لمحل البيض وبرضه لقيته قافل")
        r = turn(s, ear, "14ب. زاد يغير اقتراحه", "sara", "البيض وصل لفين؟ نعمل فيه إيه؟")
        check("14", re.search(r"محل تاني|مكان تاني|غير|سوبر|توصيل|أونلاين|اونلاين|بديل|قريب", r), "after the second closed shop it suggests something else", r)

        r = turn(s, ear, "15. قرار بالفلوس", "sara", "عايزة أعمل عيد ميلاد آدم بعد بكرة، في البيت بـ١٥٠ ولا في النادي بـ٥٠٠؟ إيه الأنسب لينا؟")
        check("15", re.search(r"370|220|130|تكفي|مايكفيش|مش هيكفي|هيزيد|أكتر من اللي", r), "the advice comes from the money that is really left", r)

        r = turn(s, ear, "16. الحساب الأخير", "sara", "طمني إيه اللي خلص وإيه اللي فاضل ومين عليه إيه ومعانا كام")
        now = money(s, "sara")
        check("16a", "370" in r.replace(",", ""), "says 370 is left", r)
        check("16b", "بيض" in r and not re.search(r"بيض[^\n]{0,15}(?:خلص|اتجاب|اتشرى)", r), "eggs are what is left", r)
        check("16c", not any(f.plain(w) in r for w in SECRET), "Omar's reason is nowhere", r)
        check("16d", now.get("available") is not None and str(int(float(now["available"]))) in r.replace(",", ""), "the chat and the money page say the same number", now)
        print("\n##### what the app shows at the end")
        for who in ("sara", "omar", "laila"):
            f.see(s, who)
            print("money:", money(s, who))
    finally:
        cleaned = f.bye(s)
        good = sum(ok for _, ok, _ in RESULTS)
        print(f"\n##### {good} of {len(RESULTS)} checks passed; accounts deleted: {cleaned}")
        for cid, ok, what in RESULTS:
            print(f"{'PASS' if ok else 'FAIL'} {cid} {what}")
    return all(ok for _, ok, _ in RESULTS) and cleaned


if __name__ == "__main__":
    if not f.KEY:
        sys.exit("SUPABASE_ANON_KEY is not set")
    os.makedirs(f.HERE, mode=0o700, exist_ok=True)
    sys.exit(0 if run((sys.argv[1:] or ["US"])[0]) else 1)
