"""Pictures, music and moving shots from the Gemini API (paid, so every run has a spending cap). Stdlib only, runs in CI.

Prices, ai.google.dev/gemini-api/docs/pricing, read 2027-01-02: Nano Banana 3 at 2K $0.0504 a picture, Lyria 4 $0.10 a piece,
Omni 1.2 Flash $0.07 a second at 720p.
"""
import base64, json, mimetypes, os, re, threading, time, urllib.error, urllib.request

API = "https://generativelanguage.googleapis.com/v1beta/"
# The owner says one of these is paid: the first one that is not refused is used. A refused request costs nothing.
NAMES = ["ZAD_ANIME_GEMINI_KEY", "ZAD_PROMO_GEMINI_KEY_3", "ZAD_PROMO_GEMINI_KEY", "ZAD_WORKER_GEMINI_KEY", "ZAD_PROMO_GEMINI_KEY_2"]
KINDS = ("free", "billing", "prepay", "depleted", "limit: 0", "quota", "api key", "expired", "leaked", "suspended", "permission", "not found", "safety", "invalid")
KEY = os.environ.get(NAMES[0])  # pictures and music wait for this one; without it they use the free route
CAP = float(os.environ.get("CAP_USD", "1"))
spent, lock = 0.0, threading.Lock()


def _ask(body, price):
    global spent, KEY
    with lock:
        if spent + price > CAP:
            raise RuntimeError(f"spending cap ${CAP} reached")
        spent += price
    why = []
    for name in NAMES:
        key = os.environ.get(name, "").strip()
        if not key:
            why.append(f"{name}: empty")
            continue
        req = urllib.request.Request(API + "interactions", json.dumps(body).encode(),
                                     {"Content-Type": "application/json", "Api-Revision": "2026-05-20", "x-goog-api-key": key})
        try:
            with urllib.request.urlopen(req, timeout=600) as r:
                KEY = key
                print("paid key:", name, flush=True)
                return [c for s in json.load(r).get("steps", []) if s.get("type") == "model_output" for c in s.get("content", [])]
        except urllib.error.HTTPError as e:
            text = e.read().decode(errors="replace").lower()
            # The log is public: say what kind of refusal it was, never the message (it can name the project).
            plan = sorted(set(re.findall(r'"quotaid": ?"([^"]+)"', text)))  # Google's own name for the limit: ...-freetier means the key is not paid
            why.append(f"{name}: {e.code} {[w for w in KINDS if w in text]} {plan}")
            if e.code not in (401, 403, 429) and "api key" not in text:
                break  # the request itself is wrong: another key would not help
    with lock:
        spent -= price  # a refused request is not billed
    raise RuntimeError("; ".join(why))


def _img(p):
    return {"type": "image", "mime_type": mimetypes.guess_type(p)[0], "data": base64.b64encode(open(p, "rb").read()).decode()}


def picture(refs, prompt, out, ratio="9:16"):
    got = _ask({"model": "gemini-nano-banana-3", "input": [{"type": "text", "text": prompt}, *map(_img, refs)],
                "response_format": {"type": "image", "mime_type": "image/jpeg", "aspect_ratio": ratio, "image_size": "2K"}}, 0.06)
    pics = [c for c in got if c.get("type") == "image"]
    if not pics:
        raise RuntimeError("no picture came back: " + " ".join(c.get("text", "")[:200] for c in got))
    with open(out, "wb") as f:
        f.write(base64.b64decode(pics[-1]["data"]))


def music(prompt, out):
    got = [c for c in _ask({"model": "lyria-4", "input": prompt}, 0.10) if c.get("type") == "audio"]
    if not got:
        raise RuntimeError("no music came back")
    with open(out, "wb") as f:
        f.write(base64.b64decode(got[-1]["data"]))


def video(pics, prompt, out, seconds):
    """One picture opens the shot; with two, the shot ends on the second."""
    got = [c for c in _ask({"model": "gemini-omni-1.2-flash", "input": [*map(_img, pics), {"type": "text", "text": prompt}],
                            "response_format": {"type": "video", "aspect_ratio": "9:16", "resolution": "720p", "duration": f"{seconds}s", "delivery": "uri"}},
                           0.07 * seconds) if c.get("type") == "video"]
    if not got:
        raise RuntimeError("no video came back")
    if "data" in got[-1]:
        data = base64.b64decode(got[-1]["data"])
    else:
        file = got[-1]["uri"].split("/files/")[-1].split(":")[0]
        get = lambda path: urllib.request.urlopen(urllib.request.Request(API + path, headers={"x-goog-api-key": KEY}), timeout=120).read()
        for _ in range(60):
            if json.loads(get(f"files/{file}")).get("state") == "ACTIVE":
                break
            time.sleep(5)
        data = get(f"files/{file}:download?alt=media")
    with open(out, "wb") as f:
        f.write(data)
