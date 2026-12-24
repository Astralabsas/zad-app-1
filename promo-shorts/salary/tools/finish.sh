#!/bin/bash
# رندر حلقة كاملة + ماستر الصوت: finish.sh <id> <ffmpeg> <مجلد rtb> <public> <الناتج.mp4>
set -e; ID=$1 FF=$2 RTB=$3 PUB=$4 OUT=$5; T=$(dirname $OUT); mkdir -p $T; cd $RTB
npx remotion render src/$ID/index.jsx $ID $T/$ID-full.mp4 --public-dir=$PUB --concurrency=4 --crf=16 --log=error
A="highpass=f=45,equalizer=f=280:t=q:w=1.1:g=-1.5,equalizer=f=3600:t=q:w=1.2:g=1.5,acompressor=threshold=-20dB:ratio=2:attack=12:release=160:makeup=1.5"
$FF -nostats -v error -y -i $T/$ID-full.mp4 -vf hqdn3d=1.5:1.2:3:3 -af "$A,loudnorm=I=-14:TP=-2.5:LRA=9,aresample=192000,alimiter=limit=0.72:level=false,aresample=48000" -r 30 -c:v libx264 -preset fast -b:v 2850k -maxrate 6500k -bufsize 9000k -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart $OUT
$FF -nostats -hide_banner -i $OUT -af ebur128=peak=true:framelog=quiet -f null - 2>&1 | grep -E "Duration|frame=|I:|Peak:"; ls -la $OUT
