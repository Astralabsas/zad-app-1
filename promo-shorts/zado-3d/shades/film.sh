#!/usr/bin/env bash
# film.sh PASSES OUT.mp4 : cut the passes, make the sound, join them. env: FFMPEG, PYTHON, CRF
set -euo pipefail
P=$1 OUT=$2 HERE=$(cd "$(dirname "$0")" && pwd) FFMPEG=${FFMPEG:-ffmpeg} PYTHON=${PYTHON:-python3}; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
"$PYTHON" "$HERE/sound.py" "$T/mix.wav" & S=$!
"$PYTHON" "$HERE/edit.py" "$P" "$T/f" 2> >(grep -v "libpng warning" >&2)
wait $S
N=$("$PYTHON" -c "import sys; sys.path.insert(0, '$HERE'); from shots import END; print(END)")
[ "$(ls "$T/f" | wc -l)" = "$N" ] || { echo "frames: $(ls "$T/f" | wc -l) of $N" >&2; exit 1; }
"$FFMPEG" -hide_banner -loglevel warning -y -framerate 30 -start_number 1 -i "$T/f/f_%04d.png" -i "$T/mix.wav" -map 0:v -map 1:a -frames:v "$N" \
  -vf "scale=1080:1920:flags=lanczos,scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int,format=yuv420p,setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=tv" \
  -c:v libx264 -preset slow -crf "${CRF:-17}" -profile:v high -pix_fmt yuv420p -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv -c:a aac -b:a 256k -ar 48000 -movflags +faststart "$OUT"
echo "FILM $OUT $N frames $(stat -c %s "$OUT") bytes"
