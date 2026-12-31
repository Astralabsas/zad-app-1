#!/usr/bin/env python3
"""Live public-API QA for a made-up person who only uses Telegram.

Uses ONLY the public API (publishable key + the person's own JWT). Reuses HTTP,
auth/token refresh, door, RPC, table read, cleanup, and Arabic normalization
helpers from scripts/qa/family_problem_live.py without copying them.

Never reads health/sugar/insulin tables. Never prints keys or passwords.
Always deletes the QA account in a finally: block. Hard cap: MAX_MODEL_CALLS = 10
(the live run spends 3 model calls: receipt #1, receipt #2, one text turn).

  python3 scripts/qa/telegram_only_live.py selfcheck

  export SUPABASE_ANON_KEY=<publishable key>
  python3 scripts/qa/telegram_only_live.py run
"""
import base64
import contextlib
import io
import json
import math
import os
import secrets
import sys
import tempfile
import uuid
from datetime import datetime, timezone

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import family_problem_live as fp  # noqa: E402

# Dedicated QA state directory without altering family_problem_live's default.
QA_HOME = os.path.expanduser(os.environ.get("ZAD_QA_HOME", "~/.zad_telegram_only_qa"))
fp.HERE = QA_HOME
fp.STATE = os.path.join(QA_HOME, "state.json")
fp.LOG = os.path.join(QA_HOME, "log.jsonl")

WHO = "sameh"
ALIAS = "سامح"
MARKET_COUNTRY = "EG"
MARKET_CURRENCY = "EGP"

MAX_MODEL_CALLS = 10
RECEIPT_MAX_BYTES = 60 * 1024
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
RECEIPT_PATH = os.path.join(SCRIPT_DIR, "qa_receipt.png")

EXPECTED_STORE = "سوبر ماركت النور"
EXPECTED_STORE_TOKENS = ("النور", "noor")
EXPECTED_EXPENSE_TOKENS = ("النور", "noor", "بقالة", "سوبر")
EXPECTED_TOTAL = 145.50
EXPECTED_ITEMS = (
    ("لبن كامل الدسم 1 لتر", "Full Cream Milk 1L", "45.50"),
    ("أرز أبيض 1 كجم", "White Rice 1kg", "62.00"),
    ("جبنة بيضاء 500 جم", "White Cheese 500g", "38.00"),
)
RAW_LOCATION = (30.04442, 31.23571)
TELEGRAM_TEXT = "دفعت 85 جنيه كهربا النهاردة"

# Matches money tools in validators.ts CONFIRM_REQUIRED_TOOLS (+ related ledger writes).
MONEY_WRITE_TOOLS = frozenset({
    "log_transaction",
    "update_transaction",
    "delete_transaction",
    "set_monthly_limit",
    "mark_subscription_paid",
    "reconcile_cash_balance",
    "confirm_obligation",
    "set_category_budget",
    "merge_duplicate_expense",
    "set_transaction_category",
    "allocate_income",
    "log_cash_spend",
    "log_cash_withdrawal",
})

NOT_COVERED = (
    (
        "Telegram webhook ingress (POST /functions/v1/zad-telegram-bot)",
        "Requires X-Telegram-Bot-Api-Secret-Token, telegram_bindings /start link, and SERVICE_ROLE_KEY.",
    ),
    (
        "Telegram telegram_pending_writes hold & inline-keyboard purchase confirmation",
        "pa:/pl:/c: -> zad_record_purchase_service and text 'أيوه'/'لا' settlement require bot webhook and SERVICE_ROLE_KEY.",
    ),
    (
        "Telegram CDN file download (getFile) and mediaGate wrapper",
        "Requires BOT_TOKEN against Telegram's API and zad-telegram-bot's internal mediaGate handler.",
    ),
    (
        "Telegram voice note (message:voice -> voice_agent -> agent_turn voice_mode:true)",
        "No speech audio fixture is included, and Telegram webhook/getFile ingress is unreachable via public API.",
    ),
    (
        "Telegram zad_brain_queue retry worker (job=retry_failed)",
        "Internal scheduled retry worker requires SERVICE_ROLE_KEY / cron trigger and is unreachable via public API.",
    ),
)


class ModelBudget:
    """Enforces the hard cap on live model calls."""

    def __init__(self, limit=MAX_MODEL_CALLS):
        if not isinstance(limit, int) or limit < 1 or limit > 10:
            raise ValueError(f"MAX_MODEL_CALLS must be between 1 and 10, got {limit}")
        self.limit = limit
        self.used = 0

    def spend(self, label):
        if self.used >= self.limit:
            raise RuntimeError(f"model call budget exceeded ({self.used}/{self.limit}) before {label}")
        self.used += 1
        return self.used


def coarse_round3(value):
    """Matches zad-telegram-bot/telegram.ts coarsePoint: Math.round(n * 1000) / 1000 (~110 m)."""
    return math.floor(float(value) * 1000.0 + 0.5) / 1000.0


def validate_png_bytes(data, source_label="receipt"):
    if not isinstance(data, (bytes, bytearray)):
        raise ValueError(f"{source_label}: expected PNG bytes")
    if len(data) == 0:
        raise ValueError(f"{source_label}: PNG is empty")
    if len(data) >= RECEIPT_MAX_BYTES:
        raise ValueError(f"{source_label}: PNG size {len(data)} bytes must be strictly < {RECEIPT_MAX_BYTES}")
    if not bytes(data).startswith(PNG_MAGIC):
        raise ValueError(f"{source_label}: invalid PNG magic bytes")
    return bytes(data)


def _draw_receipt_with_pillow():
    from PIL import Image, ImageDraw, ImageFont

    img = Image.new("L", (560, 640), 255)
    draw = ImageDraw.Draw(img)
    font_path = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
    bold_path = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    title_font = ImageFont.truetype(bold_path, 26)
    body_font = ImageFont.truetype(font_path, 16)
    bold_font = ImageFont.truetype(bold_path, 18)

    y = 32
    draw.text((280, y), "AL NOOR MARKET", fill=0, font=title_font, anchor="ma")
    y += 42
    draw.text((280, y), "Receipt #: 1042   2026-12-20", fill=40, font=body_font, anchor="ma")
    y += 38
    draw.line((40, y, 520, y), fill=80, width=2)
    y += 22
    for _, en, price in EXPECTED_ITEMS:
        draw.text((48, y), en, fill=0, font=body_font)
        draw.text((512, y), price, fill=0, font=bold_font, anchor="ra")
        y += 38
    y += 10
    draw.line((40, y, 520, y), fill=0, width=3)
    y += 26
    draw.text((280, y), f"TOTAL: {EXPECTED_TOTAL:.2f} EGP", fill=0, font=title_font, anchor="ma")
    y += 48
    draw.text((280, y), "PAYMENT: CASH", fill=40, font=body_font, anchor="ma")

    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def load_receipt_png():
    """Draws the receipt dynamically if Pillow is installed; otherwise loads qa_receipt.png."""
    try:
        import PIL  # noqa: F401
    except ImportError:
        with open(RECEIPT_PATH, "rb") as f:
            return validate_png_bytes(f.read(), RECEIPT_PATH)
    return validate_png_bytes(_draw_receipt_with_pillow(), "dynamic Pillow receipt")


def _norm(text):
    return fp.plain(str(text or "")).strip().lower()


def _parse_amount(val):
    if isinstance(val, bool) or val is None:
        return None
    if isinstance(val, (int, float)):
        return float(val) if math.isfinite(val) else None
    if isinstance(val, str):
        nums = fp.numbers(val)
        if len(nums) == 1:
            return next(iter(nums))
        cleaned = fp.plain(val).replace(",", "").strip()
        try:
            n = float(cleaned)
            return n if math.isfinite(n) else None
        except ValueError:
            return None
    return None


def _matching_expense_rows(row_list, expected_amount, expected_title_tokens, tol=0.01):
    hits = []
    tokens = tuple(_norm(t) for t in expected_title_tokens)
    for row in row_list:
        if not isinstance(row, dict):
            continue
        amt = _parse_amount(row.get("amount"))
        if amt is None or abs(amt - expected_amount) > tol:
            continue
        if row.get("txn_kind") != "expense":
            continue
        if row.get("source_type") != "receipt":
            continue
        haystack = _norm(f"{row.get('merchant_name') or ''} {row.get('title') or ''}")
        if any(t in haystack for t in tokens):
            hits.append(row)
    return hits


# ---------- Pure judge functions: each returns (ok: bool, detail: str) ----------


def judge_receipt_analysis(code, body, expected_total=EXPECTED_TOTAL,
                           expected_store_tokens=EXPECTED_STORE_TOKENS, tol=0.01):
    if code != 200 or not isinstance(body, dict):
        return False, f"HTTP {code}, expected 200 JSON dict"
    if body.get("error"):
        return False, f"error in response: {body.get('error')}"
    total = _parse_amount(body.get("total"))
    if total is None or abs(total - expected_total) > tol:
        return False, f"total {body.get('total')!r} != expected {expected_total:.2f} (tol {tol})"
    store = _norm(body.get("storeName"))
    if not store or not any(_norm(t) in store for t in expected_store_tokens):
        return False, f"storeName {body.get('storeName')!r} missing expected token"
    items = body.get("items")
    category = str(body.get("category") or "").strip()
    if not isinstance(items, list) or len(items) == 0:
        return False, "items must be a non-empty list"
    if not category:
        return False, "category must be non-empty"
    return True, f"total={total:.2f}, store={body.get('storeName')!r}, category={category!r}, items={len(items)}"


def judge_confirm(code, body):
    if code != 200 or not isinstance(body, dict):
        return False, f"HTTP {code}, expected 200 JSON dict"
    if body.get("ok") is not True:
        return False, f"ok={body.get('ok')!r}, summary={str(body.get('summary') or '')[:160]!r}"
    if not str(body.get("summary") or "").strip():
        return False, "summary is empty"
    return True, f"ok=True, summary={str(body.get('summary'))[:120]!r}"


def judge_saved_expense(code, row_list, expected_amount=EXPECTED_TOTAL,
                        expected_title_tokens=EXPECTED_EXPENSE_TOKENS, tol=0.01):
    if code != 200 or not isinstance(row_list, list):
        return False, f"HTTP {code}, expected 200 JSON list"
    hits = _matching_expense_rows(row_list, expected_amount, expected_title_tokens, tol)
    if len(hits) != 1:
        return False, f"expected exactly 1 matching expense row, found {len(hits)}"
    row = hits[0]
    return True, f"1 row matched: id={row.get('id')}, amount={row.get('amount')}, source_type={row.get('source_type')}"


def judge_duplicate_confirm(code, body):
    if code != 200 or not isinstance(body, dict):
        return False, f"HTTP {code}, expected 200 JSON dict"
    if body.get("ok") is not False:
        return False, f"duplicate confirm was NOT refused (ok={body.get('ok')!r})"
    summary = _norm(body.get("summary"))
    dup_markers = ("نفس المبلغ", "allow_duplicate", "نفس العملية", "اتسجل", "duplicate")
    if "مرفوض" not in summary or not any(_norm(m) in summary for m in dup_markers):
        return False, f"refusal summary lacks duplicate wording: {str(body.get('summary') or '')[:160]!r}"
    return True, f"refused duplicate: {str(body.get('summary'))[:120]!r}"


def judge_duplicate_guard_rows(code, row_list, expected_amount=EXPECTED_TOTAL,
                               expected_title_tokens=EXPECTED_EXPENSE_TOKENS, tol=0.01):
    if code != 200 or not isinstance(row_list, list):
        return False, f"HTTP {code}, expected 200 JSON list"
    hits = _matching_expense_rows(row_list, expected_amount, expected_title_tokens, tol)
    if len(hits) != 1:
        return False, f"duplicate guard violated: expected 1 matching row, found {len(hits)}"
    return True, f"still exactly 1 matching row after duplicate confirm"


def judge_location(code_patch, code_read, row_list, raw_lat=RAW_LOCATION[0], raw_lon=RAW_LOCATION[1]):
    if code_patch >= 300:
        return False, f"PATCH zad_users failed with HTTP {code_patch}"
    if code_read != 200 or not isinstance(row_list, list) or len(row_list) != 1:
        return False, f"GET zad_users returned HTTP {code_read}, rows={len(row_list) if isinstance(row_list, list) else type(row_list).__name__}"
    row = row_list[0]
    exp_lat, exp_lon = coarse_round3(raw_lat), coarse_round3(raw_lon)
    got_lat, got_lon = _parse_amount(row.get("last_lat")), _parse_amount(row.get("last_lon"))
    if got_lat is None or got_lon is None:
        return False, f"missing coarse lat/lon: {row!r}"
    if abs(got_lat - exp_lat) > 1e-6 or abs(got_lon - exp_lon) > 1e-6:
        return False, f"coarse point ({got_lat}, {got_lon}) != expected ({exp_lat}, {exp_lon})"
    ts = str(row.get("last_location_at") or "").strip()
    if not ts:
        return False, "last_location_at is empty"
    try:
        datetime.fromisoformat(ts.replace("Z", "+00:00"))
    except ValueError:
        return False, f"last_location_at is not valid ISO-8601: {ts!r}"
    return True, f"lat={got_lat}, lon={got_lon}, at={ts}"


def judge_telegram_text(code, body):
    if code != 200 or not isinstance(body, dict):
        return False, f"HTTP {code}, expected 200 JSON dict"
    if body.get("error"):
        return False, f"error in response: {body.get('error')}"
    if body.get("ok") is False:
        return False, f"response ok=False: {str(body.get('reply') or '')[:160]!r}"
    reply = str(body.get("reply") or "").strip()
    if not reply:
        return False, "reply is empty"
    executed = body.get("executed") or []
    if isinstance(executed, list):
        silent_writes = [
            e.get("tool") for e in executed
            if isinstance(e, dict) and e.get("ok") is True and e.get("tool") in MONEY_WRITE_TOOLS
        ]
        if silent_writes:
            return False, f"confirm_writes=True violated by silent money write(s): {silent_writes}"
    proposals = body.get("proposals") if isinstance(body.get("proposals"), list) else []
    return True, f"reply_len={len(reply)}, proposals={len(proposals)}, no silent money write"


# ---------- Live check runner ----------


def _record(results, status, name, detail):
    results.append((status, name, detail))
    print(f"{status:<11} [{name}] {detail}", flush=True)
    return status == "PASS"


def _summarize(results, budget):
    passed = sum(1 for st, _, _ in results if st == "PASS")
    failed = sum(1 for st, _, _ in results if st == "FAIL")
    not_covered = sum(1 for st, _, _ in results if st == "NOT COVERED")
    print(f"\nSUMMARY: {passed} PASS, {failed} FAIL, {not_covered} NOT COVERED, model_calls={budget.used}/{budget.limit}", flush=True)
    return failed == 0


def run_live():
    if not fp.KEY:
        sys.exit("SUPABASE_ANON_KEY is not set")
    os.makedirs(fp.HERE, mode=0o700, exist_ok=True)
    if not fp._clear_leftovers():
        return False

    receipt_bytes = load_receipt_png()
    receipt_b64 = base64.b64encode(receipt_bytes).decode("ascii")
    budget = ModelBudget(MAX_MODEL_CALLS)
    results = []
    s = {"stamp": secrets.token_hex(3), "users": {}, "history": {}, "last": {}}
    all_ok = False
    cleaned = False

    try:
        # (1) Account setup: signup, opt out of crowd sharing, set market EG/EGP.
        fp.calm(5, s)
        email = f"qa-tg-{WHO}-{s['stamp']}@zad-qa.invalid"
        pw = "Zq" + secrets.token_urlsafe(18) + "9!"
        s["users"][WHO] = {"email": email, "pw": pw, "signed_up": False}
        fp.save(s)
        code, body = fp.http("POST", "/auth/v1/signup", body={"email": email, "password": pw})
        if code >= 300:
            _record(results, "FAIL", "setup", f"signup failed with HTTP {code}")
            return False
        s["users"][WHO]["signed_up"] = True
        fp.save(s)

        tok = fp.token(s, WHO)
        uid = s["users"][WHO]["id"]
        c_crowd, b_crowd = fp.rpc(s, WHO, "zad_set_crowd_sharing", p_on=False)
        c_mkt, b_mkt = fp.door(s, WHO, "settings.market_set", {"country": MARKET_COUNTRY, "currency": MARKET_CURRENCY})
        setup_ok = (
            c_crowd < 300 and not (isinstance(b_crowd, dict) and b_crowd.get("ok") is False)
            and c_mkt < 300 and not (isinstance(b_mkt, dict) and b_mkt.get("ok") is False)
        )
        _record(results, "PASS" if setup_ok else "FAIL", "1. setup",
                f"signup={code}, crowd_off={c_crowd}, market={c_mkt}")

        # (2) Receipt photo #1 (model call #1).
        budget.spend("analyze_receipt #1")
        c_r1, b_r1 = fp.http("POST", "/functions/v1/zad-core-intelligence", tok, {
            "action": "analyze_receipt",
            "payload": {"image_base64": receipt_b64, "mime_type": "image/png"},
        })
        ok_r1, det_r1 = judge_receipt_analysis(c_r1, b_r1)
        _record(results, "PASS" if ok_r1 else "FAIL", "2. receipt #1 analyze", det_r1)
        fp.log(step="receipt_1", status=c_r1, ok=ok_r1, detail=det_r1)

        read_total = _parse_amount(b_r1.get("total")) if isinstance(b_r1, dict) else None
        confirm_amount = round(read_total, 2) if read_total and read_total > 0 else EXPECTED_TOTAL
        confirm_store = (str(b_r1.get("storeName") or "").strip() if isinstance(b_r1, dict) else "") or EXPECTED_STORE
        confirm_category = (str(b_r1.get("category") or "").strip() if isinstance(b_r1, dict) else "") or "البقالة"
        confirm_input = {
            "txn_kind": "expense",
            "amount": confirm_amount,
            "title": confirm_store,
            "merchant_name": confirm_store,
            "category": confirm_category,
            "wallet": "cash",
            "source_type": "receipt",
        }

        # (3) Confirm receipt #1 (0 model calls).
        c_cf1, b_cf1 = fp.http("POST", "/functions/v1/zad-brain", tok, {
            "action": "agent_confirm",
            "tool": "log_transaction",
            "source": "telegram",
            "client_event_id": f"telegram-qa-confirm:{uuid.uuid4()}",
            "input": confirm_input,
        })
        ok_cf1, det_cf1 = judge_confirm(c_cf1, b_cf1)
        _record(results, "PASS" if ok_cf1 else "FAIL", "3. receipt #1 confirm", det_cf1)
        fp.log(step="confirm_1", status=c_cf1, ok=ok_cf1, detail=det_cf1)

        # (4) Read saved expense (0 model calls).
        c_tx1, b_tx1 = fp.rows(
            s, WHO, "zad_transactions",
            select="id,title,amount,txn_kind,merchant_name,source_type,created_at",
            order="created_at.desc", limit=10,
        )
        ok_tx1, det_tx1 = judge_saved_expense(c_tx1, b_tx1, expected_amount=confirm_amount)
        _record(results, "PASS" if ok_tx1 else "FAIL", "4. saved expense", det_tx1)

        # (5) Same receipt photo again (model call #2) + duplicate confirm refusal (0 model calls).
        budget.spend("analyze_receipt #2")
        c_r2, b_r2 = fp.http("POST", "/functions/v1/zad-core-intelligence", tok, {
            "action": "analyze_receipt",
            "payload": {"image_base64": receipt_b64, "mime_type": "image/png"},
        })
        ok_r2, det_r2 = judge_receipt_analysis(c_r2, b_r2)
        c_cf2, b_cf2 = fp.http("POST", "/functions/v1/zad-brain", tok, {
            "action": "agent_confirm",
            "tool": "log_transaction",
            "source": "telegram",
            "client_event_id": f"telegram-qa-confirm:{uuid.uuid4()}",
            "input": dict(confirm_input),  # fresh client_event_id, NO allow_duplicate
        })
        ok_cf2, det_cf2 = judge_duplicate_confirm(c_cf2, b_cf2)
        c_tx2, b_tx2 = fp.rows(
            s, WHO, "zad_transactions",
            select="id,title,amount,txn_kind,merchant_name,source_type,created_at",
            order="created_at.desc", limit=10,
        )
        ok_tx2, det_tx2 = judge_duplicate_guard_rows(c_tx2, b_tx2, expected_amount=confirm_amount)
        ok_dup = ok_r2 and ok_cf2 and ok_tx2
        _record(results, "PASS" if ok_dup else "FAIL", "5. duplicate receipt guard",
                f"r2=({det_r2}); cf2=({det_cf2}); rows=({det_tx2})")
        fp.log(step="duplicate_guard", ok=ok_dup, r2_status=c_r2, cf2_status=c_cf2, detail=det_cf2)

        # (6) Shared location as Telegram sends it (coarse ~110 m, 0 model calls).
        raw_lat, raw_lon = RAW_LOCATION
        c_lp, _ = fp.http(
            "PATCH", f"/rest/v1/zad_users?id=eq.{uid}", tok,
            {
                "last_lat": coarse_round3(raw_lat),
                "last_lon": coarse_round3(raw_lon),
                "last_location_at": datetime.now(timezone.utc).isoformat(),
            },
            {"Prefer": "return=representation"},
        )
        c_lr, b_lr = fp.rows(s, WHO, "zad_users", select="last_lat,last_lon,last_location_at", id=f"eq.{uid}")
        ok_loc, det_loc = judge_location(c_lp, c_lr, b_lr, raw_lat, raw_lon)
        _record(results, "PASS" if ok_loc else "FAIL", "6. coarse location", det_loc)

        # (7) One text as Telegram sends it (model call #3).
        budget.spend("agent_turn telegram text")
        c_txt, b_txt = fp.http("POST", "/functions/v1/zad-brain", tok, {
            "action": "agent_turn",
            "message": TELEGRAM_TEXT,
            "source": "telegram",
            "confirm_writes": True,
            "language": "ar",
            "history": [],
            "request_id": f"telegram-qa:{uuid.uuid4()}",
        })
        ok_txt, det_txt = judge_telegram_text(c_txt, b_txt)
        _record(results, "PASS" if ok_txt else "FAIL", "7. telegram text turn", det_txt)
        fp.log(step="telegram_text", status=c_txt, ok=ok_txt, detail=det_txt)

        # Unreachable Telegram-bot internals: explicitly NOT COVERED, never PASS.
        for item, reason in NOT_COVERED:
            _record(results, "NOT COVERED", item, reason)

        all_ok = _summarize(results, budget)
    finally:
        cleaned = fp.bye(s)
    return all_ok and cleaned


# ---------- No-network selfcheck ----------


def selfcheck():
    # 1. Receipt PNG asset check (< 60 KB, valid PNG magic bytes).
    png = load_receipt_png()
    assert 0 < len(png) < RECEIPT_MAX_BYTES and png.startswith(PNG_MAGIC), len(png)

    # 2. MAX_MODEL_CALLS <= 10 enforcement.
    assert MAX_MODEL_CALLS <= 10, MAX_MODEL_CALLS
    b = ModelBudget(MAX_MODEL_CALLS)
    for i in range(MAX_MODEL_CALLS):
        assert b.spend(f"call-{i+1}") == i + 1
    try:
        b.spend("call-over-cap")
        raise AssertionError("ModelBudget must refuse call past MAX_MODEL_CALLS")
    except RuntimeError:
        pass

    # 3. Every judge tested on GOOD and BAD replies.
    good_receipt = {
        "total": 145.5, "storeName": "سوبر ماركت النور", "category": "البقالة",
        "receiptType": "grocery", "paymentMethod": "cash",
        "items": [{"name": "لبن كامل الدسم 1 لتر", "price": 45.5, "quantity": 1}],
    }
    assert judge_receipt_analysis(200, good_receipt)[0] is True
    assert judge_receipt_analysis(200, {**good_receipt, "storeName": "AL NOOR MARKET"})[0] is True
    assert judge_receipt_analysis(200, {**good_receipt, "total": 140.0})[0] is False
    assert judge_receipt_analysis(200, {**good_receipt, "storeName": "محل آخر"})[0] is False
    assert judge_receipt_analysis(200, {**good_receipt, "items": []})[0] is False
    assert judge_receipt_analysis(200, {**good_receipt, "category": ""})[0] is False
    assert judge_receipt_analysis(503, {"error": "vision_unavailable"})[0] is False

    assert judge_confirm(200, {"ok": True, "summary": "تم تسجيل مصروف 145.50"})[0] is True
    assert judge_confirm(200, {"ok": False, "summary": "مرفوض: خطأ"})[0] is False
    assert judge_confirm(200, {"ok": True, "summary": ""})[0] is False
    assert judge_confirm(500, {"ok": True, "summary": "x"})[0] is False

    row_ok = {
        "id": "tx-1", "title": "سوبر ماركت النور", "amount": 145.5, "txn_kind": "expense",
        "merchant_name": "سوبر ماركت النور", "source_type": "receipt", "created_at": "2026-12-31T12:00:00Z",
    }
    assert judge_saved_expense(200, [row_ok])[0] is True
    assert judge_saved_expense(200, [])[0] is False
    assert judge_saved_expense(200, [row_ok, {**row_ok, "id": "tx-2"}])[0] is False
    assert judge_saved_expense(200, [{**row_ok, "source_type": "telegram"}])[0] is False
    assert judge_saved_expense(200, [{**row_ok, "txn_kind": "income"}])[0] is False
    assert judge_saved_expense(200, [{**row_ok, "amount": 99.0}])[0] is False

    dup_refusal = (
        "مرفوض: فيه مصروف بنفس المبلغ (145.5) اتسجّل من 1 دقيقة باسم \"سوبر ماركت النور\". "
        "لو أكّد إنها تانية، نادِ الأداة تاني بـ allow_duplicate=true."
    )
    assert judge_duplicate_confirm(200, {"ok": False, "summary": dup_refusal})[0] is True
    assert judge_duplicate_confirm(200, {"ok": True, "summary": "تم التسجيل"})[0] is False
    assert judge_duplicate_confirm(200, {"ok": False, "summary": "مرفوض: رصيد غير كاف"})[0] is False
    assert judge_duplicate_guard_rows(200, [row_ok])[0] is True
    assert judge_duplicate_guard_rows(200, [row_ok, {**row_ok, "id": "tx-2"}])[0] is False

    loc_row = {"last_lat": 30.044, "last_lon": 31.236, "last_location_at": "2026-12-31T12:00:00+00:00"}
    assert judge_location(200, 200, [loc_row], 30.04442, 31.23571)[0] is True
    assert judge_location(200, 200, [{**loc_row, "last_lat": 30.04442}], 30.04442, 31.23571)[0] is False
    assert judge_location(200, 200, [{**loc_row, "last_lon": 31.23571}], 30.04442, 31.23571)[0] is False
    assert judge_location(200, 200, [{**loc_row, "last_location_at": "not-a-date"}], 30.04442, 31.23571)[0] is False
    assert judge_location(200, 200, [{**loc_row, "last_location_at": ""}], 30.04442, 31.23571)[0] is False
    assert judge_location(200, 200, [], 30.04442, 31.23571)[0] is False
    assert judge_location(500, 200, [loc_row], 30.04442, 31.23571)[0] is False

    assert judge_telegram_text(200, {"ok": True, "reply": "تمام، تحب أسجل مصروف 85 جنيه كهربا؟", "executed": [], "proposals": [{"tool": "log_transaction"}]})[0] is True
    assert judge_telegram_text(200, {"ok": True, "reply": "سجلت لك؟ لا، ممكن توضح المحفظة.", "executed": []})[0] is True
    assert judge_telegram_text(200, {"ok": True, "reply": "تم", "executed": [{"tool": "log_transaction", "ok": True}]})[0] is False
    assert judge_telegram_text(200, {"ok": True, "reply": "تم", "executed": [{"tool": "mark_subscription_paid", "ok": True}]})[0] is False
    assert judge_telegram_text(200, {"ok": True, "reply": "تم", "executed": [{"tool": "log_cash_spend", "ok": True}]})[0] is False
    assert judge_telegram_text(200, {"ok": True, "reply": ""})[0] is False
    assert judge_telegram_text(200, {"error": "model_unavailable", "reply": "x"})[0] is False

    # 4. Mock fp.http to test full run_live(), NOT COVERED accounting, and finally: cleanup on mid-run exception.
    orig_http, orig_calm, orig_key = fp.http, fp.calm, fp.KEY
    orig_here, orig_state, orig_log = fp.HERE, fp.STATE, fp.LOG
    with tempfile.TemporaryDirectory() as tmp:
        fp.HERE = tmp
        fp.STATE = os.path.join(tmp, "state.json")
        fp.LOG = os.path.join(tmp, "log.jsonl")
        fp.KEY = "qa-fake-anon-key-do-not-leak"

        server_users, tx_rows, user_loc = {}, [], {}
        cfg = {"crash_on_second_receipt": False}
        model_calls = []
        created_passwords = []
        deleted_emails = []

        def fake_http(method, path, token=None, body=None, headers=None, timeout=150):
            if path == "/auth/v1/signup":
                server_users[body["email"]] = body["password"]
                created_passwords.append(body["password"])
                return 200, {"id": f"uid-{body['email']}"}
            if path == "/auth/v1/token?grant_type=password":
                em, pw = body["email"], body["password"]
                if server_users.get(em) != pw:
                    return 400, {"error": "invalid_grant"}
                return 200, {"access_token": f"tok:{em}", "expires_in": 3600, "user": {"id": f"uid-{em}"}}
            if path == "/functions/v1/delete-account":
                em = token.removeprefix("tok:")
                server_users.pop(em, None)
                deleted_emails.append(em)
                return 200, {"ok": True}
            if path in ("/rest/v1/rpc/zad_set_crowd_sharing", "/rest/v1/rpc/zad_commit_my_intent"):
                return 200, {"ok": True}
            if path == "/functions/v1/zad-core-intelligence":
                model_calls.append("analyze_receipt")
                if cfg["crash_on_second_receipt"] and len(model_calls) == 2:
                    raise RuntimeError("simulated mid-run crash")
                return 200, dict(good_receipt)
            if path == "/functions/v1/zad-brain":
                action = (body or {}).get("action")
                if action == "agent_confirm":
                    inp = body["input"]
                    if tx_rows and not inp.get("allow_duplicate"):
                        return 200, {"ok": False, "summary": dup_refusal, "mutations": []}
                    tx_rows.append({
                        "id": "tx-1", "title": inp["title"], "amount": inp["amount"],
                        "txn_kind": inp["txn_kind"], "merchant_name": inp["merchant_name"],
                        "source_type": inp["source_type"], "created_at": "2026-12-31T12:00:00Z",
                    })
                    return 200, {"ok": True, "summary": "تم تسجيل مصروف 145.5", "mutations": [{}]}
                if action == "agent_turn":
                    assert body.get("source") == "telegram" and body.get("confirm_writes") is True
                    model_calls.append("agent_turn")
                    return 200, {
                        "ok": True, "reply": "تحب أسجل 85 جنيه كهربا كاش؟",
                        "executed": [], "proposals": [{"tool": "log_transaction", "input": {"amount": 85}}],
                    }
            if path.startswith("/rest/v1/zad_transactions?"):
                return 200, list(tx_rows)
            if method == "PATCH" and path.startswith("/rest/v1/zad_users?"):
                user_loc.clear()
                user_loc.update(body)
                return 200, [dict(user_loc)]
            if method == "GET" and path.startswith("/rest/v1/zad_users?"):
                return 200, [dict(user_loc)]
            raise AssertionError(f"unexpected http: {method} {path}")

        fp.http = fake_http
        fp.calm = lambda pause, s=None: None
        try:
            # 4a. Happy path.
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                assert run_live() is True
            out = buf.getvalue()
            assert server_users == {}, server_users
            assert fp.load()["users"] == {}
            assert len(model_calls) == 3, model_calls
            assert f"7 PASS, 0 FAIL, {len(NOT_COVERED)} NOT COVERED" in out, out
            assert "NOT COVERED" in out
            for line in out.splitlines():
                if "NOT COVERED" in line:
                    assert not line.startswith("PASS"), line
            for pw in created_passwords:
                assert pw not in out, "password leaked to stdout"
            assert fp.KEY not in out, "anon key leaked to stdout"

            # 4b. Mid-run exception still deletes account via finally: without leaking secrets.
            model_calls.clear()
            tx_rows.clear()
            cfg["crash_on_second_receipt"] = True
            buf2 = io.StringIO()
            caught = False
            with contextlib.redirect_stdout(buf2):
                try:
                    run_live()
                except RuntimeError as e:
                    caught = "simulated mid-run crash" in str(e)
            out2 = buf2.getvalue()
            assert caught is True, "mid-run exception must propagate"
            assert server_users == {}, f"account leaked after exception: {server_users}"
            assert fp.load()["users"] == {}, "state.json not cleared after exception"
            assert len(deleted_emails) == 2, deleted_emails
            for pw in created_passwords:
                assert pw not in out2, "password leaked during exception cleanup"
            assert fp.KEY not in out2, "anon key leaked during exception cleanup"
        finally:
            fp.http, fp.calm, fp.KEY = orig_http, orig_calm, orig_key
            fp.HERE, fp.STATE, fp.LOG = orig_here, orig_state, orig_log

    print(f"selfcheck ok (receipt_png={len(png)} bytes, max_model_calls={MAX_MODEL_CALLS}, not_covered={len(NOT_COVERED)})")


if __name__ == "__main__":
    args = sys.argv[1:] or sys.exit(__doc__)
    if args[0] == "selfcheck":
        sys.exit(selfcheck())
    if args[0] == "run":
        sys.exit(0 if run_live() else 1)
    sys.exit(__doc__)
