"""Pictures and music from the Gemini API (paid, so every run has a spending cap). Stdlib only, runs in CI.

Prices, ai.google.dev/gemini-api/docs/pricing, read 2027-01-02: Nano Banana 3 at 2K $0.0504 a picture, Lyria 4 $0.10 a piece.
"""
import base64, json, mimetypes, os, threading, urllib.error, urllib.request

KEY = os.environ.get("GEMINI_PRO_KEY")
CAP = float(os.environ.get("CAP_USD", "1"))
spent, lock = 0.0, threading.Lock()


def _ask(body, price):
    global spent
    with lock:
        if spent + price > CAP:
            raise RuntimeError(f"spending cap ${CAP} reached")
        spent += price
    req = urllib.request.Request("https://generativelanguage.googleapis.com/v1beta/interactions", json.dumps(body).encode(),
                                 {"Content-Type": "application/json", "Api-Revision": "2026-05-20", "x-goog-api-key": KEY})
    try:
        with urllib.request.urlopen(req, timeout=300) as r:
            return [c for s in json.load(r).get("steps", []) if s.get("type") == "model_output" for c in s.get("content", [])]
    except urllib.error.HTTPError as e:
        text = e.read().decode(errors="replace").lower()
        with lock:
            spent -= price  # a refused request is not billed
        # The log is public: say what kind of refusal it was, never the message (it can name the project).
        raise RuntimeError(f"Gemini {e.code} {[w for w in ('free', 'billing', 'limit: 0', 'quota', 'api key', 'not found', 'safety', 'invalid') if w in text]}") from None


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
