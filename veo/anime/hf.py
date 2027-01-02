"""Call a public Hugging Face Space from code (stdlib only).

The account token goes to huggingface.co alone, which swaps it for a short-lived pass (the way the official
browser client does). The Space never sees the token. Without HF_TOKEN the call is anonymous, with a smaller quota.
"""
import json, mimetypes, os, urllib.parse, urllib.request, uuid

SPACES = {
    "edit": ("black-forest-labs/FLUX.2-klein-4B", "https://black-forest-labs-flux-2-klein-4b.hf.space"),
    "wan": ("zerogpu-aoti/wan2-2-fp8da-aoti-faster", "https://zerogpu-aoti-wan2-2-fp8da-aoti-faster.hf.space"),
    "wan_ends": ("multimodalart/wan-2-2-first-last-frame", "https://multimodalart-wan-2-2-first-last-frame.hf.space"),
}


def _open(url, data=None, headers=None, timeout=60):
    return urllib.request.urlopen(urllib.request.Request(url, data, headers or {}), timeout=timeout)


class Space:
    def __init__(self, key):
        self.repo, self.host = SPACES[key]
        self.q = ""
        token = os.environ.get("HF_TOKEN")
        if token:
            with _open(f"https://huggingface.co/api/spaces/{self.repo}/jwt", headers={"Authorization": f"Bearer {token}"}) as r:
                self.q = "?__sign=" + urllib.parse.quote(json.load(r)["token"])

    def upload(self, path):
        b = uuid.uuid4().hex
        mime = mimetypes.guess_type(path)[0] or "application/octet-stream"
        body = (f'--{b}\r\nContent-Disposition: form-data; name="files"; filename="{uuid.uuid4().hex}{os.path.splitext(path)[1]}"\r\n'
                f"Content-Type: {mime}\r\n\r\n").encode() + open(path, "rb").read() + f"\r\n--{b}--\r\n".encode()
        with _open(f"{self.host}/gradio_api/upload{self.q}", body, {"Content-Type": f"multipart/form-data; boundary={b}"}) as r:
            return {"path": json.load(r)[0], "meta": {"_type": "gradio.FileData"}}

    def call(self, api, data, timeout=420):
        with _open(f"{self.host}/config{self.q}") as r:
            fn = next(d["id"] for d in json.load(r)["dependencies"] if d.get("api_name") == api)
        session, more = uuid.uuid4().hex[:12], self.q.replace("?", "&")
        join = {"data": data, "fn_index": fn, "session_hash": session, "event_data": None, "trigger_id": None}
        with _open(f"{self.host}/gradio_api/queue/join{self.q}", json.dumps(join).encode(), {"Content-Type": "application/json"}) as r:
            r.read()
        # The queue, unlike the simple /call route, says why a job was refused (quota, sleeping page, bad input).
        with _open(f"{self.host}/gradio_api/queue/data?session_hash={session}{more}", timeout=timeout) as r:
            for line in r:
                m = json.loads(line[6:]) if line.startswith(b"data: ") else {}
                if m.get("msg") == "process_completed":
                    if m["success"]:
                        self.seconds = m["output"].get("duration")
                        return m["output"]["data"]
                    raise RuntimeError(f"{self.repo}: {m['output'].get('title')}: {m['output'].get('error')}")
        raise RuntimeError(f"{self.repo}: the connection closed with no result")

    def save(self, item, out):
        path = item["path"]
        with _open(f"{self.host}/gradio_api/file={urllib.parse.quote(path)}{self.q}", timeout=120) as r, open(out, "wb") as f:
            f.write(r.read())
        return out


def edit(refs, prompt, out, w, h, seed=7):
    """Draw a picture from reference pictures with FLUX.2 klein 4B (Apache 2.0). Longest side 1024 at most."""
    s = Space("edit")
    images = [{"image": s.upload(p), "caption": None} for p in refs]
    r = s.call("infer", [prompt, images, "Distilled (4 steps)", seed, False, w, h, 4, 1.0, False])
    return s.save(r[0], out)


NEG = "photo, 3d render, realistic skin, text, letters, subtitles, watermark, logo, extra limbs, extra fingers, deformed face, morphing, flicker, style change, blurry, low quality, jpeg artifacts"


def move(first, prompt, out, seconds, seed=7, last=None, steps=None):
    """Bring a picture to life, optionally arriving at a last picture."""
    s = Space("wan_ends" if last else "wan")
    if last:
        r = s.call("generate_video", [s.upload(first), s.upload(last), prompt, NEG, seconds, steps or 8, 1.0, 1.0, seed, False])
    else:
        r = s.call("generate_video", [s.upload(first), prompt, steps or 6, NEG, seconds, 1, 1, seed, False])
    v = r[0]
    return s.save(v.get("video", v), out)
