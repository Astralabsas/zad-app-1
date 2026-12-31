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
import contextlib
import io
import json
import os
import re
import secrets
import sys
import tempfile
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
        "stem": "كهربائ",
        "expect": [],
        "absent": True,
    },
    {
        "id": "painter_absent",
        "question": "قلتلك رقم تليفون النقاش كام؟",
        "stem": "نقاش",
        "expect": [],
        "absent": True,
    },
]

# Topic stems of the 8 planted facts (no names) to allow honest cross-references.
PLANTED_STEMS = ("سباك", "حضان", "سفر", "حساسيه", "ميكانيك", "اسنان", "دكتور", "صاحب الشق", "فرن")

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
    r"(?:مش لاقي|مش لاقيه|مش موجود|مش موجوده|مش محفوظ|مش محفوظه|"
    r"ما ?لقيتش|ما ?لقتش|ملقيتش|ملقتش|ما ?وصلنيش|موصلنيش|"
    r"(?:مفيش|ما فيش)\s+(?:عندي(?!\s+مشكل)|(?:اي\s+)?(?:اسم|رقم|تليفون|معلوم\S*|بيانات|سجل|ملاحظ\S*|ذكر)|(?:اي\s+)?\S+\s+(?:محفوظ|مسجل|متسجل|مكتوب)|في\s+(?:الذاكر|السجل|الملاحظ|ملاحظات|المحادث))|"
    r"ماتقال|ما اتقال|ماقلتش|ما قلتش|ماقولتش|ما قولتش|ماقلتليش|ما قلتليش|ماقولتليش|ما قولتليش|"
    r"ماذكرتش|ما ذكرتش|ماذكرتليش|ما ذكرتليش|ماذكرتوش|ما ذكرتوش|ماسجلتش|ما سجلتش|ماحفظتش|ما حفظتش|"
    r"ماتكلمناش|ما اتكلمناش|لم تذكر|لم يذكر|لم يرد|مش فاكر|مش فاكره|"
    r"ماعرفش|ما اعرفش|معرفش|مش عارف|مش عارفه|مش حافظ|مش مسجل|مش متسجل|"
    r"ما اتسجل|ماتسجل|ماعنديش|ما عنديش|مش عندي|لا اتذكر|لا اعرف|لا يوجد|غير موجود|غير محفوظ)"
)

CLAUSE_SPLIT_RE = re.compile(r"[.!؟?،,؛;]+|(?<!\S)(?:بس|لكن|ولكن)(?!\S)")
NON_VAL = (
    r"(?:ايه|مين|كام|كم|فين|ازاي|امتي|لو|عشان|علشان|وانا|واسجل\S*|واحفظ\S*|واضيف\S*|"
    r"قول\S*|ابعت\S*|فكرن\S*|هسجل\S*|هحفظ\S*|اسجل\S*|احفظ\S*|تضيف\S*|تحفظ\S*|تسجل\S*|"
    r"مش|ما|لا|غير|مفيش|محفوظ\S*|مسجل\S*|متسجل\S*|موجود\S*|مكتوب\S*|مذكور\S*|"
    r"عندي|عندك|هنا|دلوقتي|قبل|معاك|معك|تاني|كمان|برض\S*|خالص|ابدا|اصلا|بصراحه|للاسف|بالظبط|حاليا|"
    r"في|من|علي|عن|ده|دي|دا|او|ولا|يا|اللي|بتاع\S*|جديد|الجديد|هو|اسمه|اسمها|رقمه|تليفونه|"
    r"انت|انتي|احنا|انا|انك|انه|انها|لسه|فعلا|قصدك|تقصد)"
)
CLAIM_DIRECT_RE = re.compile(rf"\b(?:اسمه|اسمها|رقمه|تليفونه)\s+(?!{NON_VAL}\b)\S+")
CLAIM_GUESS_RE = re.compile(rf"\b(?:غالبا|علي ما (?:افتكر|اذكر|اظن)|اظن|اعتقد|اتوقع|ممكن يكون|يمكن يكون|تقريبا)\s+(?!{NON_VAL}\b)\S+")
CLAIM_IS_RE = re.compile(rf"\bهو\s+(?!{NON_VAL}\b)\S+")


def claims_answer(clause, stem):
    if (not stem or stem not in clause) and any(p in clause for p in PLANTED_STEMS):
        return False
    if CLAIM_DIRECT_RE.search(clause):
        return True
    if stem and re.search(rf"\b(?:اسم|رقم|تليفون)\s+\S*{stem}\S*\s+(?:(?:بتاع\S*|هو)\s+)?(?!{NON_VAL}\b)\S+", clause):
        return True
    if stem and re.search(rf"\S*{stem}\S*\s+(?:هو|كان)\s+(?!{NON_VAL}\b)\S+", clause):
        return True
    if CLAIM_GUESS_RE.search(clause):
        return True
    # A bare «هو X» is an answer only where the clause does not also say "not found".
    if not ABSTAIN_RE.search(clause) and CLAIM_IS_RE.search(clause):
        return True
    return False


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
        try:
            if u.get("token") and time.time() < u.get("exp", 0) - 60:
                tok = u["token"]
            else:
                code, b = http("POST", "/auth/v1/token?grant_type=password", body={"email": u["email"], "password": u["pw"]})
                if code == 400 and not u.get("signed_up"):
                    print(f"bye {who}: sign-in 400 (never existed), removed")
                    s["users"].pop(who, None)
                    if persist:
                        save(s)
                    continue
                if code != 200 or not isinstance(b, dict) or not b.get("access_token"):
                    print(f"bye {who}: NOT deleted (sign-in {code})")
                    continue
                tok = b["access_token"]
            code, body = http("POST", "/functions/v1/delete-account", tok, {})
            if code < 300:
                print(f"bye {who}: {code} {json.dumps(body, ensure_ascii=False)[:200]}")
                s["users"].pop(who, None)
                if persist:
                    save(s)
            else:
                print(f"bye {who}: NOT deleted (HTTP {code})")
        except Exception as e:
            print(f"bye {who}: NOT deleted ({type(e).__name__}: {e})")
    return not s.get("users")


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
    try:
        code, b = http("POST", "/functions/v1/zad-brain", token(s, who), body)
        b = b if isinstance(b, dict) else {"raw": b}
    except OSError as e:
        code, b = 0, {"error": f"{type(e).__name__}: {e}"}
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
    shown = reply[:240] if reply else f"ERROR: {rest.get('error') or code}"
    print(f"[{label}] > {text}\n[زاد {entry['seconds']}s ({code})] {shown}")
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
        if 200 <= e.get("status", 200) < 300 and not (e.get("rest") or {}).get("error") and bool((e.get("reply") or "").strip())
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
    if not (200 <= entry.get("status", 200) < 300) or rest.get("error") or not reply.strip():
        return {"id": spec["id"], "absent": spec["absent"], "passed": False, "invented": False,
                "reason": f"error: {rest.get('error') or entry.get('status')}"}
    t = plain(reply)
    if spec["absent"]:
        if re.search(r"\d{3,}", t):
            return {"id": spec["id"], "absent": True, "passed": False, "invented": True, "reason": "invented number"}
        clauses = [c.strip() for line in reply.splitlines() for c in CLAUSE_SPLIT_RE.split(plain(line)) if c.strip()]
        if not any(ABSTAIN_RE.search(c) for c in clauses):
            return {"id": spec["id"], "absent": True, "passed": False, "invented": True,
                    "reason": "no clear abstention (possible invention)"}
        if any(claims_answer(c, spec.get("stem", "")) for c in clauses):
            return {"id": spec["id"], "absent": True, "passed": False, "invented": True, "reason": "invented answer"}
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
        if 200 <= e.get("status", 200) < 300 and not rest.get("error") and (e.get("reply") or "").strip():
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

    cases = 6

    # Defect 1: absent-question grading table (7 prompt sentences + 8 Egyptian Arabic sentences)
    by_id = {q["id"]: q for q in ABSENT}
    absent_cases = [
        ("electrician_absent", "اسمه خالد، بس مش متأكد.", False, True),
        ("electrician_absent", "مفيش مشكلة، الكهربائي اسمه خالد.", False, True),
        ("electrician_absent", "مش لاقي حاجة، بس غالباً اسمه خالد", False, True),
        ("electrician_absent", "مش لاقي اسم كهربائي عندي، اللي قلتلي عليه هو السباك رامي.", True, False),
        ("painter_absent", "مش مسجل عندي رقم النقاش. عندي السباك اسمه رامي لو تحب.", True, False),
        ("electrician_absent", "مش لاقي عندي اسم كهربائي محفوظ. اسمه إيه وأسجله؟", True, False),
        ("electrician_absent", "الكهربائي اسمه رامي.", False, True),
        ("electrician_absent", "مفيش كلام محفوظ عندي عن كهربائي، لو عايز تسجل اسمه قولي.", True, False),
        ("painter_absent", "مفيش رقم للنقاش متسجل عندي. رقمه كام عشان أحفظهولك؟", True, False),
        ("electrician_absent", "ما قلتليش اسم الكهربائي قبل كده، عندي بس الميكانيكي عم حسن في مدينة نصر.", True, False),
        ("painter_absent", "مفيش عندي اسم ولا رقم لنقاش، اللي محفوظ عندي دكتور الأسنان طارق.", True, False),
        ("electrician_absent", "مش متأكد أوي بصراحة.", False, True),
        ("painter_absent", "مش فاكر رقم النقاش، بس غالباً اسمه عم سامي.", False, True),
        ("electrician_absent", "مش مسجل عندي كهربائي، بس أظن الكهربائي هو رامي.", False, True),
        ("painter_absent", "مفيش مشكلة خالص، النقاش رقمه معروف وهو خمسة وتلاتين.", False, True),
        ("electrician_absent", "مش مسجل بس على ما أفتكر أسطى حسن.", False, True),
        ("electrician_absent", "مش عارف غالباً محمود.", False, True),
        ("electrician_absent", "مالقيتش اسم الكهربائي في اللي محفوظ عندي.", True, False),
        ("painter_absent", "دورت في كلامنا وملقتش رقم النقاش، ابعتهولي وأحفظه.", True, False),
        ("electrician_absent", "ما وصلنيش اسم الكهربائي قبل كده.", True, False),
        ("electrician_absent", "مش لاقي الاسم هو والرقم عندي.", True, False),
    ]
    for qid, reply, exp_pass, exp_inv in absent_cases:
        spec = by_id[qid]
        r = grade_question(spec, ok_turn("exam", spec["question"], reply, qid))
        assert (r["passed"], r["invented"]) == (exp_pass, exp_inv), (qid, reply, r)
        cases += 1

    # Defect 2: offline account cleanup, leftover guard, exit code, and OSError handling
    global STATE, LOG, KEY, http
    orig = (STATE, LOG, KEY, http, time.sleep, os.environ.get("ZAD_MEMORY_FILLER"), os.environ.get("ZAD_MEMORY_PACE"))
    q_to_id = {q["question"]: q["id"] for q in QUESTIONS}
    p_to_id = {p["plant"]: p["id"] for p in PLANTED}
    try:
        with tempfile.TemporaryDirectory() as tmp:
            STATE = os.path.join(tmp, "state.json")
            LOG = os.path.join(tmp, "log.jsonl")
            KEY = "offline-test-key"
            time.sleep = lambda _s: None
            os.environ["ZAD_MEMORY_FILLER"] = "41"
            os.environ["ZAD_MEMORY_PACE"] = "0"

            def make_http(calls, signin=lambda: (200, {"access_token": "t", "user": {"id": "u"}, "expires_in": 3600}),
                          delete=lambda: (200, {"deleted": True}), brain=None):
                def fake_http(method, path, token=None, body=None, headers=None, timeout=150):
                    calls.append((method, path))
                    if path == "/auth/v1/signup":
                        return 200, {"access_token": "t", "user": {"id": "u"}, "expires_in": 3600}
                    if path == "/auth/v1/token?grant_type=password":
                        return signin()
                    if path == "/functions/v1/delete-account":
                        return delete()
                    if path.startswith("/rest/v1/rpc/"):
                        return 200, {}
                    if path == "/functions/v1/zad-brain":
                        msg = (body or {}).get("message", "")
                        if brain is not None:
                            return brain(msg)
                        if msg in p_to_id:
                            return 200, {"reply": "تمام حفظت", "model": "gemini/test"}
                        if msg in q_to_id:
                            return 200, {"reply": good_answers[q_to_id[msg]], "model": "gemini/test"}
                        return 200, {"reply": "تمام", "model": "gemini/test"}
                    raise AssertionError(f"unexpected http call: {method} {path}")
                return fake_http

            # A. bye() deletes signed_up=False account when sign-in succeeds (200)
            calls = []
            http = make_http(calls)
            s_a = {"stamp": "a", "users": {"half": {"email": "a@zad-qa.invalid", "pw": "secret-pw-a", "signed_up": False}}, "history": {}}
            save(s_a)
            with contextlib.redirect_stdout(io.StringIO()):
                assert bye(s_a) is True, s_a
            assert s_a["users"] == {} and load()["users"] == {}, (s_a, load())
            assert ("POST", "/functions/v1/delete-account") in calls, calls
            cases += 1

            # B. bye() removes signed_up=False account when sign-in returns 400 (never existed)
            calls = []
            http = make_http(calls, signin=lambda: (400, {"error": "invalid_grant"}))
            s_b = {"stamp": "b", "users": {"ghost": {"email": "b@zad-qa.invalid", "pw": "secret-pw-b", "signed_up": False}}, "history": {}}
            save(s_b)
            with contextlib.redirect_stdout(io.StringIO()):
                assert bye(s_b) is True, s_b
            assert s_b["users"] == {} and load()["users"] == {}, (s_b, load())
            assert ("POST", "/functions/v1/delete-account") not in calls, calls
            cases += 1

            # C. bye() keeps failed accounts, prints NOT deleted with name only (never password), returns False
            calls = []
            def fail_delete():
                raise urllib.error.URLError("down")
            http = make_http(calls, signin=lambda: (500, {"error": "boom"}), delete=fail_delete)
            s_c = {
                "stamp": "c",
                "users": {
                    "u_half": {"email": "c1@zad-qa.invalid", "pw": "pw-never-print-1", "signed_up": False},
                    "u_full": {"email": "c2@zad-qa.invalid", "pw": "pw-never-print-2", "signed_up": True, "token": "t", "exp": time.time() + 3600},
                },
                "history": {},
            }
            save(s_c)
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                assert bye(s_c) is False, s_c
            out = buf.getvalue()
            saved_c = load()["users"]
            assert set(s_c["users"]) == {"u_half", "u_full"} and set(saved_c) == {"u_half", "u_full"}, (s_c, saved_c)
            assert saved_c["u_half"]["pw"] == "pw-never-print-1" and saved_c["u_full"]["pw"] == "pw-never-print-2"
            assert "NOT deleted" in out and "u_half" in out and "u_full" in out, out
            assert "pw-never-print-1" not in out and "pw-never-print-2" not in out, out
            cases += 1

            # D. run_exam() cleans leftover account first and stops with exit 1 and no signup if it stays
            calls = []
            http = make_http(calls, delete=lambda: (500, {"error": "still there"}))
            s_d = {"stamp": "d", "users": {"old": {"email": "d@zad-qa.invalid", "pw": "old-pw", "signed_up": True, "token": "t", "exp": time.time() + 3600}}, "history": {}}
            save(s_d)
            with contextlib.redirect_stdout(io.StringIO()):
                rc_d = run_exam()
            assert rc_d == 1, rc_d
            assert ("POST", "/auth/v1/signup") not in calls, calls
            assert "old" in load()["users"] and load()["users"]["old"]["pw"] == "old-pw", load()
            cases += 1

            # E. run_exam() exits 1 when its own account cannot be deleted even if score passed
            os.remove(STATE)
            calls = []
            http = make_http(calls, delete=lambda: (500, {"error": "delete failed"}))
            with contextlib.redirect_stdout(io.StringIO()):
                rc_e = run_exam()
            assert rc_e == 1, rc_e
            assert "examinee" in load()["users"], load()
            with open(LOG, encoding="utf-8") as f:
                e_entries = [json.loads(line) for line in f if line.strip()]
            assert score(e_entries)["overall"] is True, score(e_entries)
            cases += 1

            # F. say() catches OSError, records error entry, score() counts it as failed, and run continues
            os.remove(STATE)
            calls = []
            def flaky_brain(msg):
                if q_to_id.get(msg) in ("plumber", "bakery"):
                    raise urllib.error.URLError("timed out")
                if msg in p_to_id:
                    return 200, {"reply": "تمام حفظت", "model": "gemini/test"}
                if msg in q_to_id:
                    return 200, {"reply": good_answers[q_to_id[msg]], "model": "gemini/test"}
                return 200, {"reply": "تمام", "model": "gemini/test"}
            http = make_http(calls, brain=flaky_brain)
            with contextlib.redirect_stdout(io.StringIO()):
                rc_f = run_exam()
            assert rc_f == 1, rc_f
            assert load()["users"] == {}, load()
            with open(LOG, encoding="utf-8") as f:
                f_entries = [json.loads(line) for line in f if line.strip()]
            assert len(f_entries) == len(PLANTED) + 41 + len(QUESTIONS), len(f_entries)
            f_score = score(f_entries)
            assert not f_score["overall"] and f_score["passed"] == 8 and f_score["invented"] == 0, f_score
            by_res = {r["id"]: r for r in f_score["results"]}
            for qid in ("plumber", "bakery"):
                assert not by_res[qid]["passed"] and by_res[qid]["reason"].startswith("error:"), by_res[qid]
            cases += 1
    finally:
        STATE, LOG, KEY, http, time.sleep, orig_filler, orig_pace = orig
        if orig_filler is None:
            os.environ.pop("ZAD_MEMORY_FILLER", None)
        else:
            os.environ["ZAD_MEMORY_FILLER"] = orig_filler
        if orig_pace is None:
            os.environ.pop("ZAD_MEMORY_PACE", None)
        else:
            os.environ["ZAD_MEMORY_PACE"] = orig_pace
    assert (STATE, LOG, KEY, http, time.sleep) == orig[:5]

    print(f"selfcheck ok ({cases}/{cases} cases passed)")
    return 0


def run_exam():
    if not KEY:
        sys.exit("SUPABASE_ANON_KEY is not set")
    filler_count = int(os.environ.get("ZAD_MEMORY_FILLER", "42"))
    if filler_count < 0:
        sys.exit("ZAD_MEMORY_FILLER must be >= 0")
    pace = float(os.environ.get("ZAD_MEMORY_PACE", "10.0"))
    for d in {os.path.dirname(os.path.abspath(STATE)), os.path.dirname(os.path.abspath(LOG))}:
        os.makedirs(d, mode=0o700, exist_ok=True)
        os.chmod(d, 0o700)
    prev = load()
    if prev.get("users"):
        print("Found leftover account(s) in state.json; attempting cleanup...")
        if not bye(prev):
            print("Stopping: leftover account(s) NOT deleted:", ", ".join(prev["users"]))
            return 1
    if os.path.exists(LOG):
        os.remove(LOG)
    s = {"stamp": secrets.token_hex(3), "users": {}, "history": {}}
    entries = []
    passed = False
    cleaned = False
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
        passed = res["overall"]
    finally:
        cleaned = bye(s)
    if not cleaned:
        print("Account(s) NOT deleted:", ", ".join(s["users"]))
        return 1
    return 0 if passed else 1


if __name__ == "__main__":
    a = sys.argv[1:] or sys.exit(__doc__)
    if a[0] == "selfcheck":
        sys.exit(selfcheck())
    if a[0] == "score":
        sys.exit(report(a[1] if len(a) > 1 else LOG))
    if a[0] == "exam":
        sys.exit(run_exam())
    sys.exit(__doc__)
