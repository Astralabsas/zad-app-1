#!/bin/bash
# نزّل أي صورة خلصت ومانزلتش قبل كدا، واعملها خريطة عمق
D=/tmp/claude-1000/s/874870211298/scratchpad; Q=/workspaces/zad-wt/salary/promo-shorts/salary; R="--repo Astralabsas/zad-app-1"; N=""
for r in 51691997703 51693526841 51698860941; do for f in $(gh run view $r $R --json jobs --jq '.jobs[]|select(.name!="plan" and .conclusion=="success")|.name' | grep -oE 'e3_[a-z]+'); do
 [ $r$f = 51691997703e3_board ] && continue; [ $f = e3_phone ] && continue; [ -s $D/in/$f.png ] && continue
 rm -rf $D/fr/$f; gh run download $r $R -n frame-$f -D $D/fr/$f && cp $D/fr/$f/$f.png $D/in/ && N="$N $f"; done; done
[ -n "$N" ] && $D/ve/bin/python $Q/tools/depth.py $D/in $Q/public/ph $N 2>/dev/null; echo "جديد:$N"
[ -n "$N" ] && $D/ve/bin/python -c "
import cv2,sys,numpy as np
cv2.imwrite('$D/f.png',np.hstack([cv2.resize(cv2.imread('$D/in/%s.png'%k),(450,800)) for k in sys.argv[1:]]))" $N
