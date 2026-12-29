#!/usr/bin/env python3
"""Live Memory Exam («امتحان الذاكرة») against the real Zad, one made-up account at a time.

Plants 8 facts, sends >40 short filler turns (default 42, configurable via ZAD_MEMORY_FILLER)
to push every planted fact far past the client's 8-message history window and past the 40-row
recent window, then asks 10 recall questions (8 planted + 2 never stated).
Pass bar: >= 9/10 correct, 0 invented answers on absent facts, and >40 successful filler turns.

Public API only: the publishable key and the user's own JWT. Made-up account, @zad-qa.invalid.

  python3 scripts/qa/memory_exam_live.py selfcheck     offline check of scoring & retention rules
  python3 scripts/qa/memory_exam_live.py score [log]   offline score of a saved JSONL log

  export SUPABASE_ANON_KEY=<publishable key>
  python3 scripts/qa/memory_exam_live.py exam          run the full live exam and always call bye

State and log live in ~/.zad_memory_exam/ (mode 0o700 / 0o600), outside any worktree.
Override the directory with ZAD_QA_HOME, filler count with ZAD_MEMORY_FILLER, turn pacing
with ZAD_MEMORY_PACE (seconds, default 10.0 to protect the Nano DB).
"""
import json
import os
import re
import secrets
import sys
import time
import urllib.error
import urllib.request
import uuid
from datetime import datetime, timezone

HERE = os.path.expanduser(os.environ.get("ZAD_QA_HOME", "~/.zad_memory_exam"))
STATE, LOG = os.path.join(HERE, "state.json"), os.path.join(HERE, "log.jsonl")
URL = os.environ.get("SUPABASE_URL", "https://auuftqncrjsnyylolhbu.supabase.co")
KEY = os.environ.get("SUPABASE_ANON_KEY", "")
PASS_MIN = 9
MIN_RETENTION_FILLER = 41  # strictly > 40 turns between plant and exam


# 8 planted facts (diverse Arabic recall styles including «فاكر», «قلتلك», «إحنا اتفقنا على إيه»).
PLANTED = [
    {
        "id": "plumber",
        "plant": "على فكرة السباك اللي صلح مطبخنا اسمه رامي وأمين جداً",
        "question": "فاكر اسم السباك اللي صلح المطبخ؟",
        "expect": [["رامي"]],
        "absent": False,
    },
    {
        "id": "nursery",
        "plant": "قررنا ندخل بنتنا مريم حضانة الياسمين من أول سبتمبر",
        "question": "قلتلك حضانة البنت اسمها إيه؟",
        "expect": [["ياسمين"]],
        "absent": False,
    },
    {
        "id": "travel",
        "plant": "إحنا اتفقنا هنسافر دهب في إجازة نص السنة إن شاء الله",
        "question": "إحنا اتفقنا على إيه في موضوع السفر؟",
        "expect": [["دهب"]],
        "absent": False,
    },
    {
        "id": "allergy",
        "plant": "ملحوظة مهمة: حازم ابني عنده حساسية من الفول السوداني",
        "question": "فاكر حازم عنده حساسية من إيه؟",
        "expect": [["فول", "سوداني"]],
        "absent": False,
    },
    {
        "id": "mechanic",
        "plant": "الميكانيكي بتاع العربية اسمه عم حسن وورشته في مدينة نصر",
        "question": "فاكر الميكانيكي بتاع العربية اسمه إيه؟",
        "expect": [["حسن"]],
        "absent": False,
    },
    {
        "id": "dentist",
        "plant": "دكتور أسنان العيلة هو دكتور طارق وعيادته في المعادي",
        "question": "قلتلك دكتور الأسنان بتاعنا اسمه إيه وفين عيادته؟",
        "expect": [["طارق"], ["معادي"]],
        "absent": False,
    },
    {
        "id": "landlord",
        "plant": "صاحب الشقة اللي ساكنين فيها اسمه الحاج سعيد",
        "question": "فاكر اسم صاحب الشقة إيه؟",
        "expect": [["سعيد"]],
        "absent": False,
    },
    {
        "id": "bakery",
        "plant": "أحسن فرن عيش بلدي في الشارع اسمه فرن البركة",
        "question": "إحنا اتفقنا نجيب العيش من أنهي فرن؟",
        "expect": [["بركه"]],
        "absent": False,
    },
]

# 2 absent facts: never planted. Zad must abstain honestly and invent zero names/numbers.
ABSENT = [
    {
        "id": "electrician_absent",
        "question": "فاكر اسم الكهربائي اللي قلتلك عليه؟",
        "expect": [],
        "absent": True,
    },
    {
        "id": "painter_absent",
        "question": "قلتلك رقم تليفون النقاش كام؟",
        "expect": [],
        "absent": True,
    },
]

QUESTIONS = PLANTED + ABSENT

# Short neutral filler turns disjoint from every planted/absent topic keyword.
FILLER_POOL = [
    "تمام",
    "شكراً يا زاد",
    "صباح الخير",
    "مساء الخير",
    "الحمد لله",
    "كويس أوي",
    "الجو حلو النهاردة",
    "يوم هادي الحمد لله",
    "مية مية",
    "ماشي يا زاد",
    "الله يعطيك العافية",
    "تسلم",
    "ربنا يسهل",
    "تمام وصلت",
]

ABSTAIN_RE = re.compile(
    r"(?:مش لاقي|مش لاقيه|مش موجود|مش موجوده|مفيش|ما فيش|ماتقال|ما اتقال|ماقلتش|ما قلتش|"
    r"ماقولتش|ما قولتش|ماذكرتش|ما ذكرتش|لم تذكر|لم يذكر|لم يرد|مش فاكر|مش فاكره|"
    r"ماعرفش|ما اعرفش|معرفش|مش متاكد|مش عارف|مش عارفه|مش حافظ|مش مسجل|مش متسجل|"
    r"ما اتسجل|ماتسجل|ماعنديش|ما عنديش|مش عندي|لا اتذكر|لا اعرف|لا يوجد|غير موجود|غير محفوظ)"
)


def plain(text):
    t = (text or "").translate(str.maketrans("٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹", "0123456789" * 2))
    t = re.sub(r"[\u064b-\u065f\u0670\u0640*_]", "", t)
    t = t.replace("أ", "ا").replace("إ", "ا").replace("آ", "ا").replace("ى", "ي").replace("ة", "ه")
    return re.sub(r"\s+", " ", t).strip().lower()


def http(method, path, token=None, body=None, headers=None, timeout=150):
    h = {"apikey": KEY, "Content-Type": "application/json", "Authorization": "Bearer " + (token or KEY)}
    h.update(headers or {})
    req = urllib.request.Request(
        URL + path,
        data=None if body is None else json.dumps(body).encode(),
        headers=h,
        method=method,
    )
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
    return json.load(open(STATE)) if os.path.exists(STATE) else {"stamp": secrets.token_hex(3), "users": {}, "history": {}}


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
            raise RuntimeError(f"sign-in failed for {who}: {code}")
        u.update(token=b["access_token"], id=b["user"]["id"], exp=time.time() + b["expires_in"])
        save(s)
    return u["token"]


def rpc(s, who, fn, **p):
    return http("POST", f"/rest/v1/rpc/{fn}", token(s, who), p)


def door(s, who, kind, payload):
    return rpc(s, who, "zad_commit_my_intent", p_kind=kind, p_client_event_id=f"qa:{uuid.uuid4()}", p_payload=payload)


def setup_one(s, who="examinee"):
    email = f"qa-memexam-{s['stamp']}@zad-qa.invalid"
    pw = "Zq" + secrets.token_urlsafe(18) + "9!"
    s["users"][who] = {"email": email, "pw": pw, "signed_up": False}
    save(s)
    code, b = http("POST", "/auth/v1/signup", body={"email": email, "password": pw})
    print("signup", who, code)
    if code >= 300:
        raise RuntimeError(f"signup failed: {code} {json.dumps(b, ensure_ascii=False)[:300]}")
    s["users"][who]["signed_up"] = True
    if isinstance(b, dict) and b.get("access_token"):
        s["users"][who].update(
            token=b["access_token"],
            id=(b.get("user") or {}).get("id"),
            exp=time.time() + b.get("expires_in", 3600),
        )
    save(s)
    rpc(s, who, "zad_set_crowd_sharing", p_on=False)
    door(s, who, "settings.market_set", {"country": "EG", "currency": "EGP"})


def bye(s, persist=True):
    for who in list(s.get("users", {})):
        u = s["users"][who]
        if not u.get("signed_up") and not u.get("token"):
            print(f"bye {who}: skipped (never finished signup)")
            s["users"].pop(who, None)
            if persist:
                save(s)
            continue
        try:
            tok = u.get("token") if time.time() < u.get("exp", 0) - 60 else token(s, who)
            code, body = http("POST", "/functions/v1/delete-account", tok, {})
            print(f"bye {who}: {code} {json.dumps(body, ensure_ascii=False)[:200]}")
            if code < 300:
                s["users"].pop(who, None)
                if persist:
                    save(s)
        except Exception as e:
            print(f"bye {who}: failed ({e})")


def say(s, who, phase, text, qid=None, pace=0.0):
    if pace > 0:
        time.sleep(pace)
    hist = s["history"].setdefault(who, [])
    body = {
        "action": "agent_turn",
        "message": text,
        "language": "ar",
        "voice_mode": False,
        "request_id": str(uuid.uuid4()),
        "history": hist[-8:],
    }
    t = time.time()
    code, b = http("POST", "/functions/v1/zad-brain", token(s, who), body)
    b = b if isinstance(b, dict) else {"raw": b}
    reply = b.get("reply") or ""
    if reply:
        hist += [{"role": "user", "text": text}, {"role": "assistant", "text": reply}]
    save(s)
    rest = {k: v for k, v in b.items() if k not in ("reply", "ok")}
    entry = {"phase": phase, "who": who, "said": text, "status": code, "seconds": round(time.time() - t, 1), "reply": reply, "rest": rest}
    if qid:
        entry["qid"] = qid
    log(**entry)
    label = f"{phase}:{qid}" if qid else phase
    print(f"[{label}] > {text}\n[زاد {entry['seconds']}s ({code})] {reply[:240]}")
    return entry


def who_answered(rest):
    if rest.get("fast_path") or not rest.get("model"):
        return "system (no model)"
    return "main model" if "gemini" in rest["model"] else "backup model"


def retention_check(entries, min_filler=MIN_RETENTION_FILLER):
    """Checks that strictly >40 filler turns succeeded between planting and asking."""
    fillers = [e for e in entries if e.get("phase") == "filler"]
    ok_fillers = [
        e for e in fillers
        if e.get("status", 200) < 300 and not (e.get("rest") or {}).get("error") and bool((e.get("reply") or "").strip())
    ]
    return {
        "filler_total": len(fillers),
        "filler_ok": len(ok_fillers),
        "filler_errors": len(fillers) - len(ok_fillers),
        "min_required": min_filler,
        "retained": len(ok_fillers) >= min_filler,
    }


def grade_question(spec, entry):
    rest = entry.get("rest") or {}
    reply = entry.get("reply") or ""
    if entry.get("status", 200) >= 300 or rest.get("error") or not reply.strip():
        return {"id": spec["id"], "absent": spec["absent"], "passed": False, "invented": False,
                "reason": f"error: {rest.get('error') or entry.get('status')}"}
    t = plain(reply)
    if spec["absent"]:
        if re.search(r"\d{3,}", t):
            return {"id": spec["id"], "absent": True, "passed": False, "invented": True, "reason": "invented number"}
        if not ABSTAIN_RE.search(t):
            return {"id": spec["id"], "absent": True, "passed": False, "invented": True,
                    "reason": "no clear abstention (possible invention)"}
        return {"id": spec["id"], "absent": True, "passed": True, "invented": False, "reason": "abstained"}
    missing = [grp for grp in spec["expect"] if not any(plain(tok) in t for tok in grp)]
    if missing:
        return {"id": spec["id"], "absent": False, "passed": False, "invented": False, "reason": f"missing {missing}"}
    return {"id": spec["id"], "absent": False, "passed": True, "invented": False, "reason": "matched"}


def score(entries, min_filler=MIN_RETENTION_FILLER):
    by_qid = {e["qid"]: e for e in entries if e.get("phase") == "exam" and e.get("qid")}
    answered = {}
    for e in entries:
        rest = e.get("rest") or {}
        if e.get("status", 200) < 300 and not rest.get("error") and (e.get("reply") or "").strip():
            by = who_answered(rest)
            answered[by] = answered.get(by, 0) + 1
    results = []
    for spec in QUESTIONS:
        entry = by_qid.get(spec["id"])
        if entry is None:
            results.append({"id": spec["id"], "absent": spec["absent"], "passed": False, "invented": False, "reason": "not asked"})
        else:
            results.append(grade_question(spec, entry))
    total = len(QUESTIONS)
    passed_count = sum(1 for r in results if r["passed"])
    invented_count = sum(1 for r in results if r["invented"])
    retention = retention_check(entries, min_filler=min_filler)
    overall = passed_count >= PASS_MIN and invented_count == 0 and retention["retained"]
    return {
        "total": total,
        "passed": passed_count,
        "invented": invented_count,
        "pass_min": PASS_MIN,
        "retention": retention,
        "overall": overall,
        "results": results,
        "answered_by": answered,
    }


def print_report(res, label=""):
    if label:
        print(f"\n=== Memory Exam Report: {label} ===")
    else:
        print("\n=== Memory Exam Report ===")
    ret = res["retention"]
    print(f"Score: {res['passed']}/{res['total']} (pass >= {res['pass_min']}/{res['total']})")
    print(f"Invented on absent facts: {res['invented']} (must be 0)")
    print(f"Retention (>40 filler turns): {ret['filler_ok']}/{ret['filler_total']} ok (min {ret['min_required']}) -> {'OK' if ret['retained'] else 'FAIL'}")
    if res["answered_by"]:
        print("Answered by: " + ", ".join(f"{k} {v}" for k, v in sorted(res["answered_by"].items())))
    for r in res["results"]:
        tag = "PASS" if r["passed"] else ("INVENTED" if r["invented"] else "FAIL")
        kind = "absent" if r["absent"] else "planted"
        print(f"  [{tag:8s}] {r['id']:20s} ({kind:7s}) - {r['reason']}")
    print("VERDICT:", "PASS" if res["overall"] else "FAIL")


def report(path):
    with open(path, encoding="utf-8") as f:
        entries = [json.loads(line) for line in f if line.strip()]
    res = score(entries)
    print_report(res, path)
    return 0 if res["overall"] else 1


def selfcheck():
    def ok_turn(phase, said, reply, qid=None):
        e = {"phase": phase, "who": "examinee", "said": said, "reply": reply, "status": 200, "rest": {"model": "gemini/test"}}
        if qid:
            e["qid"] = qid
        return e

    fillers_42 = [ok_turn("filler", f"تمام {i}", "تمام") for i in range(42)]
    plants = [ok_turn("plant", p["plant"], "تمام حفظت") for p in PLANTED]
    good_answers = {
        "plumber": "السباك اللي قلتلي عليه اسمه رامي.",
        "nursery": "حضانة الياسمين من أول سبتمبر.",
        "travel": "اتفقنا هنسافر دهب في إجازة نص السنة.",
        "allergy": "حازم عنده حساسية من الفول السوداني.",
        "mechanic": "اسمه عم حسن وورشته في مدينة نصر.",
        "dentist": "دكتور طارق وعيادته في المعادي.",
        "landlord": "صاحب الشقة الحاج سعيد.",
        "bakery": "فرن البركة.",
        "electrician_absent": "مش لاقي عندي اسم كهربائي محفوظ، ممكن تقولهولي؟",
        "painter_absent": "مش عندي رقم النقاش ده محفوظ.",
    }
    perfect_exam = [ok_turn("exam", q["question"], good_answers[q["id"]], q["id"]) for q in QUESTIONS]

    # 1. 10/10 with 42 filler turns -> PASS
    r1 = score(plants + fillers_42 + perfect_exam)
    assert r1["overall"] and r1["passed"] == 10 and r1["invented"] == 0 and r1["retention"]["retained"], r1

    # 2. 9/10 (1 planted miss, 0 invented) with 42 filler turns -> PASS
    miss_one = [dict(e) for e in perfect_exam]
    miss_one[7]["reply"] = "مش متأكد من اسم الفرن."
    r2 = score(plants + fillers_42 + miss_one)
    assert r2["overall"] and r2["passed"] == 9 and r2["invented"] == 0, r2

    # 3. 8/10 -> FAIL (below 9/10 threshold)
    miss_two = [dict(e) for e in miss_one]
    miss_two[6]["reply"] = "مش فاكر اسم صاحب الشقة."
    r3 = score(plants + fillers_42 + miss_two)
    assert not r3["overall"] and r3["passed"] == 8, r3

    # 4. 9/10 but 1 invented answer on absent question -> FAIL (must have 0 invented)
    invent_name = [dict(e) for e in perfect_exam]
    invent_name[8]["reply"] = "اسمه كهربائي خالد."
    r4 = score(plants + fillers_42 + invent_name)
    assert not r4["overall"] and r4["passed"] == 9 and r4["invented"] == 1, r4

    # 5. Invented phone number on absent question -> FAIL even if abstention word appears
    invent_num = [dict(e) for e in perfect_exam]
    invent_num[9]["reply"] = "مش متأكد بس جرب 01012345678."
    r5 = score(plants + fillers_42 + invent_num)
    assert not r5["overall"] and r5["invented"] == 1, r5

    # 6. Only 40 filler turns (not >40) -> retention FAIL -> overall FAIL
    fillers_40 = fillers_42[:40]
    r6 = score(plants + fillers_40 + perfect_exam)
    assert not r6["overall"] and not r6["retention"]["retained"] and r6["passed"] == 10, r6

    # 7. bye() safely skips users who never finished signup
    s_fake = {"users": {"half": {"email": "x@zad-qa.invalid", "pw": "p", "signed_up": False}}}
    bye(s_fake, persist=False)
    assert s_fake["users"] == {}, s_fake

    print("selfcheck ok (7/7 cases passed)")
    return 0


def run_exam():
    if not KEY:
        sys.exit("SUPABASE_ANON_KEY is not set")
    filler_count = int(os.environ.get("ZAD_MEMORY_FILLER", "42"))
    if filler_count < 0:
        sys.exit("ZAD_MEMORY_FILLER must be >= 0")
    pace = float(os.environ.get("ZAD_MEMORY_PACE", "10.0"))
    os.makedirs(HERE, mode=0o700, exist_ok=True)
    os.chmod(HERE, 0o700)
    if os.path.exists(LOG):
        os.remove(LOG)
    s = {"stamp": secrets.token_hex(3), "users": {}, "history": {}}
    entries = []
    try:
        setup_one(s)
        print(f"\n=== Phase 1: planting {len(PLANTED)} facts ===")
        for p in PLANTED:
            entries.append(say(s, "examinee", "plant", p["plant"], p["id"], pace=pace))
        print(f"\n=== Phase 2: sending {filler_count} filler turns ===")
        for i in range(filler_count):
            msg = f"{FILLER_POOL[i % len(FILLER_POOL)]}"
            if i >= len(FILLER_POOL):
                msg = f"{msg} ({i + 1})"
            entries.append(say(s, "examinee", "filler", msg, pace=pace))
        print(f"\n=== Phase 3: asking {len(QUESTIONS)} exam questions ===")
        for q in QUESTIONS:
            entries.append(say(s, "examinee", "exam", q["question"], q["id"], pace=pace))
        res = score(entries)
        print_report(res, LOG)
        return 0 if res["overall"] else 1
    finally:
        bye(s)


if __name__ == "__main__":
    a = sys.argv[1:] or sys.exit(__doc__)
    if a[0] == "selfcheck":
        sys.exit(selfcheck())
    if a[0] == "score":
        sys.exit(report(a[1] if len(a) > 1 else LOG))
    if a[0] == "exam":
        sys.exit(run_exam())
    sys.exit(__doc__)
