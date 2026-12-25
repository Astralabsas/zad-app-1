"""كل صور فولدر في ورقة واحدة: sheet.py <فولدر> <ناتج.png> [أعمدة]"""
import cv2,glob,sys,numpy as np
F=sorted(glob.glob(sys.argv[1]+'/*.jpg'));n=int(sys.argv[3]) if len(sys.argv)>3 else 6;T=[]
for f in F:
    i=cv2.resize(cv2.imread(f),(360,640),interpolation=cv2.INTER_AREA);cv2.putText(i,f[-9:-4],(8,632),0,.6,(0,255,255),2);T.append(i)
while len(T)%n:T.append(T[0]*0)
cv2.imwrite(sys.argv[2],np.vstack([np.hstack(T[k:k+n]) for k in range(0,len(T),n)]))
