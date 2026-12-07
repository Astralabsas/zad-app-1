#!/usr/bin/env bash
# مؤثرات أصلية متولّدة بـffmpeg، من غير أي ملفات من برّه.
set -euo pipefail
cd "$(dirname "$0")/../public/sfx"
g() { ffmpeg -loglevel error -y -f lavfi -i "$1" -af "$2" -ar 44100 "$3"; }
g "anoisesrc=d=0.45:c=pink:a=0.5" "highpass=f=500,lowpass=f=3500,afade=t=in:d=0.2,afade=t=out:st=0.2:d=0.25" whoosh.wav
g "aevalsrc=sin(2*PI*(420+2600*t)*t):d=0.12" "afade=t=out:st=0.03:d=0.09,volume=0.5" pop.wav
g "aevalsrc=(sin(2*PI*880*t)+0.5*sin(2*PI*1320*t))*exp(-4*t):d=0.9" "volume=0.35" ding.wav
g "aevalsrc=sin(2*PI*70*t)*exp(-9*t):d=0.5" "volume=1.4" thud.wav
g "anoisesrc=d=0.09:c=white:a=0.4" "highpass=f=2500,afade=t=out:st=0.02:d=0.07" shutter.wav
