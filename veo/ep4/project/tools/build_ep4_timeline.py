#!/usr/bin/env python3
"""
يبني جدول مونتاج الحلقة ٤ (src/ep4/edit.json) بناءً على توقيت كلمات vo.json.
يكتشف تلقائياً لو المستخدم حط كليبات Google Flow في public/mv/ ويستخدمها بدل الصور الثابتة.
"""
import json
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
VO_PATH = os.path.join(ROOT, "src", "ep4", "vo.json")
EDIT_PATH = os.path.join(ROOT, "src", "ep4", "edit.json")
MV_DIR = os.path.join(ROOT, "public", "mv")
PH_DIR = os.path.join(ROOT, "public", "ph")

GAP = 0.16
TAIL = {
    "hook": 0.28,
    "who": 0.2,
    "twist": 0.45,
    "more": 0.25,
    "waste": 0.3,
    "reveal": 0.9,
    "features": 0.25,
    "family": 0.45,
    "cta": 0.35,
    "outro": 1.1,
}

norm = lambda w: re.sub(r"[^\u0621-\u064A]", "", w)


def pick_media(preferred_id, fallback_video=None, fallback_img=None, **kw):
    """لو كليب Google Flow موجود في mv/<preferred_id>.mp4 بيستخدمه فوراً، وإلا البديل."""
    if os.path.exists(os.path.join(MV_DIR, f"{preferred_id}.mp4")):
        return dict(file=f"{preferred_id}.mp4", isVideo=True, **kw)
    if fallback_video and os.path.exists(os.path.join(MV_DIR, f"{fallback_video}.mp4")):
        return dict(file=f"{fallback_video}.mp4", isVideo=True, **kw)
    img_name = fallback_img or preferred_id
    for ext in (".jpg", ".png"):
        if os.path.exists(os.path.join(PH_DIR, f"{img_name}{ext}")):
            return dict(file=f"{img_name}{ext}", isVideo=False, **kw)
    raise FileNotFoundError(f"Missing media for {preferred_id} (fallback {fallback_video}/{fallback_img})")


def build():
    vo = {x["id"]: x for x in json.load(open(VO_PATH, encoding="utf-8"))}

    def at(sc, ref):
        if isinstance(ref, (int, float)):
            return float(ref)
        word, idx, off = (ref + (0, 0))[:3] if len(ref) < 3 else ref
        hits = [w["s"] for w in vo[sc]["words"] if norm(w["w"]) == norm(word)]
        if len(hits) <= idx:
            raise ValueError(f"Word '{word}'[{idx}] not found in '{sc}'")
        return max(0.0, hits[idx] + off)

    scenes = {
        "hook": [
            (0, "4a1", pick_media("e4_payday", fallback_img="e4_payday", z0=1.03, z1=1.13, y0=-0.01, y1=0.01, dim=0.18)),
            (("رسالتين", 0, -0.08), "4a2", pick_media("e4_shock", fallback_img="e4_shock", z0=1.02, z1=1.14, shake=10, dim=0.18)),
            (("قسطين", 0, -0.06), "4a3", pick_media("e4_envelopes", fallback_video="e3_next", z0=1.04, z1=1.16, dim=0.22)),
        ],
        "who": [
            (0, "4b1", pick_media("e4_car_desk", fallback_video="e3_board", z0=1.05, z1=1.14, dim=0.22)),
            (("وأم", 0, -0.08), "4b2", pick_media("e4_mom_door", fallback_video="e3_mom", startFrom=0.25, z0=1.03, z1=1.13, dim=0.2)),
            (("وفهد", 0, -0.08), "4b3", pick_media("e4_fahd_peek", fallback_video="e3_fahd", z0=1.03, z1=1.14, dim=0.2)),
        ],
        "twist": [
            (0, "4c1", pick_media("e4_gran_wisdom", fallback_video="e3_gran", z0=1.03, z1=1.15, dim=0.18)),
        ],
        "more": [],
        "waste": [],
        "reveal": [
            (0, "4g1", pick_media("n_shadow", fallback_img="n_shadow", z0=1.04, z1=1.22, dim=0.12)),
            (("زادو", 0, -0.04), "4g2", pick_media("n_open", fallback_video="n_open", z0=1.05, z1=1.14, dim=0.1)),
        ],
        "features": [
            (0, "4h1", None),
            (("الموعد", 0, -0.45), "4h2", pick_media("n_happy", fallback_video="n_happy", z0=1.04, z1=1.12, dim=0.1)),
        ],
        "family": [
            (0, "4i1", pick_media("r_ktower", fallback_img="r_ktower", z0=1.18, z1=1.04, x0=-0.02, x1=0.02, dim=0.28)),
        ],
        "cta": [
            (0, "4j1", pick_media("e4_calm_home", fallback_video="e3_coffee", z0=1.03, z1=1.12, dim=0.18)),
            (("زاد", 0, -0.08), "4j2", pick_media("n_end", fallback_img="n_end", z0=1.01, z1=1.06, dim=0.15)),
        ],
        "outro": [
            (0, "4k1", pick_media("e4_family", fallback_video="e3_family", z0=1.04, z1=1.1, dim=0.18)),
            (("والحلقة", 0, -0.06), "4k2", pick_media("e4_next_ep5", fallback_img="e4_next_ep5", z0=1.03, z1=1.14, dim=0.18)),
        ],
    }

    cuts = {}
    for sc, items in scenes.items():
        end = vo[sc]["dur"] + TAIL.get(sc, GAP)
        if not items:
            cuts[sc] = []
            continue
        times = [at(sc, ref) for ref, _, _ in items] + [end]
        for i in range(len(times) - 1):
            if times[i + 1] <= times[i]:
                times[i + 1] = round(times[i] + 0.4, 3)
        cuts[sc] = [
            {
                "id": cid,
                "s": round(times[i], 3),
                "d": round(times[i + 1] - times[i], 3),
                "media": media,
            }
            for i, (_, cid, media) in enumerate(items)
        ]

    out = {"gap": GAP, "tail": TAIL, "cuts": cuts}
    with open(EDIT_PATH, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)

    total = sum(vo[k]["dur"] + TAIL.get(k, GAP) for k in vo) + 1.9
    print(f"Built {EDIT_PATH} — total episode duration: {total:.2f}s ({round(total * 30)} frames)")
    for sc, L in cuts.items():
        if L:
            print(" ", sc, " ".join(f"{c['id']}:{c['d']}s({'V' if c['media'] and c['media']['isVideo'] else 'I' if c['media'] else 'UI'})" for c in L))


if __name__ == "__main__":
    build()
