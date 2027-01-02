#!/bin/bash
# Put the film's pictures, clips and sound where Remotion reads them. usage: gather.sh FFMPEG PYTHON
set -e
cd "$(dirname "$0")"; to=../ep4/project/public/anime; mkdir -p $to
cp key/*.jpg clips/*.mp4 sprout.png $to/
[ -f $to/score.wav ] || $2 score.py $to/score.wav
$1 -y -v error -i ../ep4/project/public/v_ep4/outro.wav -t 3.45 -af "afade=t=out:st=3.25:d=0.2" $to/slogan.wav  # the series' own recording of the line
