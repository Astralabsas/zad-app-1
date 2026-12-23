"""تجربة صورة واحدة بنانو بنانا (Gemini) بمفتاح الإعلانات. مابيطبعش المفتاح."""
import base64, json, os, urllib.error, urllib.request

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out", "salary-images")
os.makedirs(OUT, exist_ok=True)
KEYS = [k for k in (os.environ.get("K1"), os.environ.get("K2")) if k and not k.startswith("gsk_")]
P = ("Documentary film still, vertical 9:16. Extreme close-up of a fictional 38-year-old Saudi man with a neat short black beard, white thobe, "
     "red-and-white shemagh and black agal, one eyebrow raised, suspicious sideways look into the lens, dramatic side light, photorealistic. No text.")
for n, key in enumerate(KEYS):
    H = {"x-goog-api-key": key, "Content-Type": "application/json"}
    try:
        with urllib.request.urlopen(urllib.request.Request("https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000", headers=H), timeout=60) as r:
            M = [m["name"].split("/")[1] for m in json.load(r)["models"] if "image" in m["name"] or "imagen" in m["name"] or "veo" in m["name"]]
    except urllib.error.HTTPError as e:
        print(n, "models HTTP", e.code); continue
    print(n, "models", M, flush=True)
    for m in [x for x in M if "image" in x and "imagen" not in x][:4]:
        body = {"contents": [{"parts": [{"text": P}]}], "generationConfig": {"responseModalities": ["IMAGE"], "imageConfig": {"aspectRatio": "9:16"}}}
        try:
            with urllib.request.urlopen(urllib.request.Request(f"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent", json.dumps(body).encode(), H), timeout=150) as r:
                d = json.load(r)
            part = next(p for p in d["candidates"][0]["content"]["parts"] if "inlineData" in p)
            open(os.path.join(OUT, f"{m}.png"), "wb").write(base64.b64decode(part["inlineData"]["data"]))
            print(n, m, "OK", d.get("usageMetadata"), flush=True)
            raise SystemExit
        except urllib.error.HTTPError as e:
            print(n, m, "HTTP", e.code, e.read().decode(errors="replace")[:260].replace("\n", " "), flush=True)
