#!/usr/bin/env bash
# assemble.sh FRAMES_DIR OUT.mp4 : frames (f_0001.png ...) + sound.py + captions + grain -> final mp4
# env: FFMPEG, PYTHON (needs numpy), SIZE=1080x1920, CRF=16
set -euo pipefail
[ $# -eq 2 ] || { echo "usage: $0 FRAMES_DIR OUT.mp4" >&2; exit 2; }
FRAMES=$1 OUT=$2
HERE=$(cd "$(dirname "$0")" && pwd)
FFMPEG=${FFMPEG:-ffmpeg} PYTHON=${PYTHON:-python3} SIZE=${SIZE:-1080x1920} CRF=${CRF:-16}
FONT="$HERE/../fonts/cairo.ttf"
[ -f "$FONT" ] || { echo "missing font: $FONT" >&2; exit 1; }
FILTERS=$("$FFMPEG" -hide_banner -filters)
grep -qE ' ass +V->V' <<<"$FILTERS" || { echo "this ffmpeg has no libass (no 'ass' filter): cannot burn captions" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/fonts"
cp "$FONT" "$TMP/fonts/"

"$PYTHON" "$HERE/sound.py" "$TMP/mix.wav"

# captions + the frame count; every frame up to END must be there
END=$(PYTHONDONTWRITEBYTECODE=1 "$PYTHON" - "$HERE" "$TMP/cap.ass" <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
import sound

WHITE, GOLD = r"{\c&HE2F4FF&}", r"{\c&H4EC1F2&}"   # ASS colours are BGR: warm white, #F2C14E


def ts(t):
    c = round(t * 100)
    return f"{c // 360000}:{c // 6000 % 60:02d}:{c // 100 % 60:02d}.{c % 100:02d}"


head = """[Script Info]
ScriptType: v4.00+
PlayResX: 1080
PlayResY: 1920
WrapStyle: 2
ScaledBorderAndShadow: yes

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Cap,Cairo,150,&H00E2F4FF,&H00E2F4FF,&H30101A08,&H80000000,1,0,0,0,100,100,0,0,1,4,5,2,90,150,480,-1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""
# Encoding -1: libass takes the paragraph direction from the text, so Arabic lays out right to left
lines = sound.word_times()
out = []
for n, (start, stop, words, starts) in enumerate(lines):
    hide = sound.T(sound.SNAP) - 0.05 if n == 0 else sound.T(sound.DROP) + 0.1
    cuts = [start, *starts[1:], stop + 0.15, hide]
    for k, (a, b) in enumerate(zip(cuts, cuts[1:])):
        if b - a < 0.01:
            continue
        text = " ".join((GOLD if i == k else WHITE) + w for i, w in enumerate(words))
        pop = r"{\fad(60,0)\fscx72\fscy72\t(0,110,\fscx107\fscy107)\t(110,190,\fscx100\fscy100)}" if k == 0 else ""
        out.append(f"Dialogue: 0,{ts(a)},{ts(b)},Cap,,0,0,0,,{{\\blur3}}{pop}{text}")
# last beat: the name lands with the shades
pop = r"{\blur3\an2\pos(540,1700)\fs400\bord7\fad(50,0)\fscx60\fscy60\t(0,130,\fscx110\fscy110)\t(130,230,\fscx100\fscy100)}"
out.append(f"Dialogue: 0,{ts(sound.T(sound.DROP) + 0.35)},{ts(sound.END / sound.FPS)},Cap,,0,0,0,,{pop}{GOLD}زاد")
open(sys.argv[2], "w", encoding="utf-8").write(head + "\n".join(out) + "\n")
print(sound.END)
PY
)
for i in $(seq 1 "$END"); do
  f=$(printf '%s/f_%04d.png' "$FRAMES" "$i")
  [ -s "$f" ] || { echo "missing frame: $f" >&2; exit 1; }
done

W=${SIZE%x*} H=${SIZE#*x}
# captions are drawn in RGB (exact colours), after the grain, then one explicit BT.709 conversion
VF="scale=$W:$H:flags=lanczos,format=gbrp,noise=alls=4:allf=t:all_seed=7,format=rgb24"
VF="$VF,ass=filename=$TMP/cap.ass:fontsdir=$TMP/fonts:shaping=complex"
VF="$VF,scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int,format=yuv420p"
VF="$VF,setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=tv"

"$FFMPEG" -hide_banner -loglevel warning -y -framerate 30 -start_number 1 -i "$FRAMES/f_%04d.png" -i "$TMP/mix.wav" \
  -map 0:v -map 1:a -vf "$VF" -frames:v "$END" \
  -c:v libx264 -preset slow -crf "$CRF" -profile:v high -pix_fmt yuv420p \
  -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
  -c:a aac -b:a 256k -ar 48000 -movflags +faststart "$OUT"
echo "ASSEMBLED $OUT ($END frames)"
