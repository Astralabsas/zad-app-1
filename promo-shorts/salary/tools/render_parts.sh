#!/bin/bash
# رندر على أجزاء بتتحفظ، يكمّل من مكانه لو وقف: render_parts.sh <id> <frames> <ffmpeg> <rtb> <pub> <parts dir> <out.mp4>
set -e; ID=$1 N=$2 FF=$3 RTB=$4 PUB=$5 T=$6 OUT=$7; mkdir -p $T $(dirname $OUT); cd $RTB
[ -d $RTB/bundle ] || npx remotion bundle src/$ID/index.jsx --out-dir=$RTB/bundle --public-dir=$PUB --log=error
[ -s $T/a.wav ] || { npx remotion render $RTB/bundle $ID $T/a.tmp.wav --codec=wav --log=error; mv $T/a.tmp.wav $T/a.wav; }
S=400; : > $T/list.txt
for ((i=0;i<N;i+=S)); do e=$((i+S-1)); [ $e -ge $N ] && e=$((N-1)); p=$T/p$(printf %05d $i).mp4; echo "file '$p'" >> $T/list.txt
 [ -s $p ] || { npx remotion render $RTB/bundle $ID $T/t.mp4 --frames=$i-$e --muted --concurrency=4 --crf=16 --log=error; mv $T/t.mp4 $p; echo "part $i-$e $(date -u +%H:%M)"; }; done
A="highpass=f=45,equalizer=f=280:t=q:w=1.1:g=-1.5,equalizer=f=3600:t=q:w=1.2:g=1.5,acompressor=threshold=-20dB:ratio=2:attack=12:release=160:makeup=1.5"
$FF -nostats -v error -y -f concat -safe 0 -i $T/list.txt -i $T/a.wav -map 0:v -map 1:a -vf hqdn3d=1.5:1.2:3:3 -af "$A,loudnorm=I=-14:TP=-2.5:LRA=9,aresample=192000,alimiter=limit=0.72:level=false,aresample=48000" -r 30 -c:v libx264 -preset fast -b:v 2850k -maxrate 6500k -bufsize 9000k -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart $OUT
$FF -nostats -hide_banner -i $OUT -af ebur128=peak=true:framelog=quiet -f null - 2>&1 | grep -E "Duration|frame=|I:|Peak:"; ls -la $OUT
