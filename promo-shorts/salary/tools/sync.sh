#!/bin/bash
# نسخة خفيفة من public للرندر: sync.sh <فولدر pub>
S=$(dirname $0)/../public; P=$1; mkdir -p $P/c; for d in app f i s v_ep3; do rsync -a --delete $S/$d/ $P/$d/; done; rsync -a $S/c/3*.mp4 $P/c/
