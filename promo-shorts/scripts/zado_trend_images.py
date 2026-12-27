"""صور «بذرة وحدة… أربع عوالم» بنانو بنانا (Gemini)، وشيت زادو مرجع لكل صورة. مابيطبعش المفتاح."""
import base64, json, os, urllib.error, urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "out", "zado-trend")
os.makedirs(OUT, exist_ok=True)
KEYS = [k for k in (os.environ.get("K1"), os.environ.get("K2")) if k and not k.startswith("gsk_")]
SHEET = base64.b64encode(open(os.path.join(ROOT, "zado-trend", "ref", "zado_sheet.jpg"), "rb").read()).decode()
ZADO = ("The hero is ZADO from the attached character sheet. Keep him exactly on model: the same egg-shaped body, mint green #7AE3B6, "
        "matte soft finish, the two-leaf sprout on top, blush cheeks, stubby arms and legs, kind face. "
        "Cinematic premium 3D animated-film render, vertical 9:16, dramatic lighting, shallow depth of field. No text, no letters, no logos, no watermark.")
SHOTS = {
    "k1_eyes": "Extreme close-up of Zado's face filling the frame, eyes just opening, deep emerald #1B734E darkness, a thin warm rim light, tiny dust in the air.",
    "k2_najd": "Black-and-white ink comic-book world: a Najdi mud-brick old town at night under heavy rain, halftone and bold ink lines, Zado standing small in the alley, his sprout the only spot of green.",
    "k3_jeddah": "Old Jeddah Al-Balad at golden hour: carved wooden roshan windows, warm gold light, receipts and riyal-coloured paper notes swirling around Zado like a storm he calmly stands in.",
    "k4_riyadh": "Futuristic Riyadh at night in neon: Zado rebuilt as a glowing cyan #A6F5D9 hologram made of floating app-screen wireframes, budget cards and calendar tiles orbiting him, skyline behind.",
    "k5_storm": "A towering desert sandstorm wall at dusk, Zado standing firm in front of it, his sprout glowing bright and starting to grow taller, sand streaks around him.",
    "k6_tree": "After the storm, sunrise: Zado's sprout has grown into a big gentle tree sheltering a warm Saudi family house, Zado small at the foot of the tree, hopeful light.",
    "k7_sprout": "Macro detail shot of Zado's two sprout leaves with dew drops, the curve of his mint head below, black background, one soft key light, jewel-like detail.",
}
only = set(filter(None, os.environ.get("ONLY", "").split(",")))
for key in KEYS:
    H = {"x-goog-api-key": key, "Content-Type": "application/json"}
    try:
        with urllib.request.urlopen(urllib.request.Request("https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000", headers=H), timeout=60) as r:
            M = [m["name"].split("/")[1] for m in json.load(r)["models"] if "image" in m["name"] and "imagen" not in m["name"]]
    except urllib.error.HTTPError as e:
        print("models HTTP", e.code); continue
    print("models", M, flush=True)
    for sid, txt in SHOTS.items():
        if (only and sid not in only) or os.path.exists(os.path.join(OUT, sid + ".png")):
            continue
        body = {"contents": [{"parts": [{"inlineData": {"mimeType": "image/jpeg", "data": SHEET}}, {"text": ZADO + " " + txt}]}],
                "generationConfig": {"responseModalities": ["IMAGE"], "imageConfig": {"aspectRatio": "9:16"}}}
        for m in sorted(M, key=lambda x: ("3.1" not in x, x)):
            try:
                with urllib.request.urlopen(urllib.request.Request(f"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent", json.dumps(body).encode(), H), timeout=180) as r:
                    d = json.load(r)
                part = next(p for p in d["candidates"][0]["content"]["parts"] if "inlineData" in p)
                open(os.path.join(OUT, sid + ".png"), "wb").write(base64.b64decode(part["inlineData"]["data"]))
                print(sid, "OK", m, flush=True)
                break
            except (urllib.error.HTTPError, StopIteration, KeyError) as e:
                print(sid, m, "fail", getattr(e, "code", type(e).__name__), (e.read().decode(errors="replace")[:220].replace("\n", " ") if hasattr(e, "read") else ""), flush=True)
missing = [s for s in SHOTS if not os.path.exists(os.path.join(OUT, s + ".png"))]
print("missing", missing)
if len(missing) == len(SHOTS):
    raise SystemExit("no image came back")
