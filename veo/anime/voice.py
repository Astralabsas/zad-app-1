"""Character voices for the anime short, one file per line and voice. Runs in CI only."""
import base64, json, os, subprocess, time, urllib.error, urllib.request
here = os.path.dirname(os.path.abspath(__file__)); os.makedirs("out", exist_ok=True)
keys = [v for v in (os.environ.get("K1"), os.environ.get("K2")) if v]
missing = []
todo = json.load(open(here + "/lines.json"))
for l in [x for x in todo if x.get("redo")] or todo:   # "redo": N records only those lines, as take N
    got = 0
    for v in l["voices"]:
        body = json.dumps({"contents": [{"role": "user", "parts": [{"text": l["text"], "speech_metadata": {"style": l["style"]}}]}],
            "generationConfig": {"responseModalities": ["AUDIO"], "speechConfig": {"voiceConfig": {"voice": v}}}}).encode()
        for n in range(6):
            try:
                r = urllib.request.urlopen(urllib.request.Request("https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash-tts:generateContent",
                    body, {"x-goog-api-key": keys[n % len(keys)], "Content-Type": "application/json"}), timeout=120)
                p = json.loads(r.read())["candidates"][0]["content"]["parts"][0]["inlineData"]; raw = base64.b64decode(p["data"])
                pcm = [] if raw[:4] == b"RIFF" or "wav" in p.get("mimeType", "") else ["-f", "s16le", "-ar", "24000", "-ac", "1"]
                f = f"out/{l['id']}-{v}{l.get('redo', '')}.wav"
                subprocess.run(["ffmpeg", "-v", "error", "-y", *pcm, "-i", "-", "-ar", "48000", "-ac", "1", f], input=raw, check=True)
                print("ok", f, flush=True); got += 1; break
            except urllib.error.HTTPError as e:
                print(l["id"], v, e.code, e.read().decode(errors="replace")[:200], flush=True); time.sleep(12)
            except (KeyError, IndexError) as e:
                print(l["id"], v, "empty answer", repr(e), flush=True); time.sleep(5)
    if not got: missing.append(l["id"])
if missing: raise SystemExit(f"no voice for {missing}")
