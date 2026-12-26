#!/usr/bin/env python3
"""
توليد صوت الراوي السعودي المؤقت للحلقة ٤ (Edge-TTS ar-SA-HamedNeural)
مع استخراج توقيت كل كلمة بدقة (word boundaries -> src/ep4/vo.json).
عند استبدال الصوت لاحقاً بصوت Gemini/Groq/ElevenLabs، شغّل tools/swap_voice_ep4.sh.
"""
import asyncio
import glob
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import wave

BASE = "/workspaces/zad-app-1/veo/ep4"
EP_JSON = os.path.join(BASE, "ep4.json")
OUT_DIR = os.path.join(BASE, "project", "public", "v_ep4")
VO_JSON = os.path.join(BASE, "project", "src", "ep4", "vo.json")
VOICE = os.environ.get("EP4_VOICE", "ar-SA-HamedNeural")
RATE = os.environ.get("EP4_RATE", "+20%")
PITCH = os.environ.get("EP4_PITCH", "-3Hz")


def find_bin(name):
    found = shutil.which(name)
    if found:
        return found
    hits = glob.glob(os.path.join(BASE, "project", "node_modules", "@remotion", "**", name), recursive=True)
    for h in hits:
        if os.path.isfile(h) and os.access(h, os.X_OK):
            return h
    raise FileNotFoundError(f"Could not find {name}")


FFMPEG = None
FFPROBE = None


def group_words(words, max_words=4, max_chars=26):
    groups = []
    cur = []
    chars = 0
    for w in words:
        wl = len(w["w"])
        if cur and (len(cur) >= max_words or chars + wl + 1 > max_chars):
            groups.append({"s": cur[0]["s"], "e": cur[-1]["e"], "words": cur})
            cur = []
            chars = 0
        cur.append(w)
        chars += wl + (1 if cur else 0)
    if cur:
        groups.append({"s": cur[0]["s"], "e": cur[-1]["e"], "words": cur})
    return groups


def estimate_word_timings(text, dur):
    tokens = [t for t in text.split() if t.strip()]
    weights = []
    for tok in tokens:
        w = max(2, len(re.sub(r"[^\u0621-\u064A0-9]", "", tok)))
        if tok.endswith(("...", "؟", "!", ".")):
            w += 4
        elif tok.endswith(("،", ":")):
            w += 2
        weights.append(w)
    total = sum(weights) or 1
    t = 0.05
    usable = max(0.2, dur - 0.12)
    words = []
    for tok, w in zip(tokens, weights):
        d = usable * (w / total)
        words.append({"w": tok, "s": round(t, 3), "e": round(t + d, 3)})
        t += d
    return words


def probe_duration(path):
    r = subprocess.run(
        [FFPROBE, "-v", "error", "-show_entries", "format=duration",
         "-of", "default=noprint_wrappers=1:nokey=1", path],
        capture_output=True, text=True, check=True
    )
    return float(r.stdout.strip())


async def synth_line(edge_tts, line):
    lid = line["id"]
    text = line["text"]
    mp3_path = os.path.join(OUT_DIR, f"{lid}.mp3")
    wav_path = os.path.join(OUT_DIR, f"{lid}.wav")

    speech_text = re.sub(r"\.\.\.+", "، ", text)
    comm = edge_tts.Communicate(speech_text, voice=VOICE, rate=RATE, pitch=PITCH)
    raw_bounds = []
    with open(mp3_path, "wb") as f:
        async for chunk in comm.stream():
            if chunk["type"] == "audio":
                f.write(chunk["data"])
            elif chunk["type"] == "WordBoundary":
                s = chunk["offset"] / 10_000_000.0
                d = chunk["duration"] / 10_000_000.0
                raw_bounds.append({"w": chunk["text"], "s": round(s, 3), "e": round(s + d, 3)})

    # Convert MP3 to 48kHz mono PCM16 WAV (Remotion slim ffmpeg), then tighten silences in pure Python
    subprocess.run(
        [FFMPEG, "-v", "error", "-y", "-i", mp3_path, "-ar", "48000", "-ac", "1", "-c:a", "pcm_s16le", wav_path],
        check=True
    )
    os.remove(mp3_path)

    with wave.open(wav_path, "rb") as wf:
        params = wf.getparams()
        raw = wf.readframes(wf.getnframes())
    samples = struct.unpack(f"<{len(raw)//2}h", raw)
    thr = 260
    win = 480  # 10ms
    # Trim edges and cap internal pauses at 180ms for crisp TikTok/Reels pacing
    chunks = [samples[i:i + win] for i in range(0, len(samples), win)]
    loud = [max(abs(x) for x in ch) > thr for ch in chunks]
    first = next((i for i, v in enumerate(loud) if v), 0)
    last = len(loud) - 1 - next((i for i, v in enumerate(reversed(loud)) if v), 0)
    out_samples = []
    silent_run = 0
    for i in range(max(0, first - 2), min(len(chunks), last + 4)):
        if loud[i]:
            silent_run = 0
            out_samples.extend(chunks[i])
        else:
            silent_run += 1
            if silent_run <= 18:  # 180ms max pause
                out_samples.extend(chunks[i])
    trimmed = out_samples
    trim_offset = max(0, first - 2) * 0.01
    with wave.open(wav_path, "wb") as wf:
        wf.setparams(params)
        wf.writeframes(struct.pack(f"<{len(trimmed)}h", *trimmed))

    dur = round(len(trimmed) / 48000.0, 3)
    words = estimate_word_timings(text, dur)

    print(f"  {lid:10s} -> {dur:5.2f}s ({len(words)} words, raw_bounds={len(raw_bounds)})")
    return {"id": lid, "text": text, "dur": dur, "words": words, "groups": group_words(words)}


async def main():
    global FFMPEG, FFPROBE
    import edge_tts
    FFMPEG = find_bin("ffmpeg")
    FFPROBE = find_bin("ffprobe")
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(VO_JSON), exist_ok=True)
    lines = json.load(open(EP_JSON, encoding="utf-8"))
    vo = []
    for line in lines:
        vo.append(await synth_line(edge_tts, line))
    with open(VO_JSON, "w", encoding="utf-8") as f:
        json.dump(vo, f, ensure_ascii=False, indent=1)
    total = sum(x["dur"] for x in vo)
    print(f"Saved {VO_JSON} (speech total={total:.2f}s)")


if __name__ == "__main__":
    asyncio.run(main())
