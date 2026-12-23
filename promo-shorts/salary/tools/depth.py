"""صورة ← JPEG للفيديو + خريطة عمق (Depth Anything V2 Small، Apache-2.0). الاستعمال: depth.py <مجلد الصور> <مجلد public/ph> [أسماء]"""
import sys,os,glob
import numpy as np,onnxruntime as ort
from PIL import Image,ImageFilter
from huggingface_hub import hf_hub_download
a,b,w=sys.argv[1],sys.argv[2],sys.argv[3:];os.makedirs(b,exist_ok=True)
s=ort.InferenceSession(hf_hub_download('onnx-community/depth-anything-v2-small','onnx/model.onnx'))
for f in sorted(glob.glob(a+'/*.png')+glob.glob(a+'/*.jpg')):
    k=os.path.splitext(os.path.basename(f))[0]
    if w and k not in w:continue
    i=Image.open(f).convert('RGB');W,H=i.size;h=14*round(518*max(1,H/W)/14);v=14*round(h*W/H/14)
    x=(np.asarray(i.resize((v,h),3),np.float32)/255-[.485,.456,.406])/[.229,.224,.225]
    d=s.run(None,{s.get_inputs()[0].name:x.transpose(2,0,1)[None].astype(np.float32)})[0][0]
    d=(d-np.percentile(d,1))/(np.percentile(d,99)-np.percentile(d,1));d=Image.fromarray((d.clip(0,1)*255).astype('uint8')).resize((W//2,H//2),3)
    d.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(7)).save(f'{b}/{k}_d.jpg',quality=92);i.save(f'{b}/{k}.jpg',quality=90);print(k,i.size)
