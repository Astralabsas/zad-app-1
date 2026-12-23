"""نقط اليابسة الحقيقية للكورة الأرضية من Natural Earth (ملكية عامة). python tools/land.py"""
import json,math,os,urllib.request
U='https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_110m_land.geojson'
g=json.load(urllib.request.urlopen(U,timeout=40));P=[]
for f in g['features']:
    G=f['geometry'];P+=[r[0] for r in(G['coordinates'] if G['type']=='MultiPolygon' else [G['coordinates']])]
B=[(min(x for x,_ in p),max(x for x,_ in p),min(y for _,y in p),max(y for _,y in p)) for p in P]
def land(x,y):
    for p,(a,b,c,d) in zip(P,B):
        if not(a<=x<=b and c<=y<=d):continue
        k=False;j=len(p)-1
        for i in range(len(p)):
            (x1,y1),(x2,y2)=p[i],p[j]
            if (y1>y)!=(y2>y) and x<(x2-x1)*(y-y1)/(y2-y1)+x1:k=not k
            j=i
        if k:return True
    return False
N=2600;o=[]
for n in range(N):
    la=math.asin(1-2*(n+.5)/N);lo=(n*2.399963+math.pi)%(2*math.pi)-math.pi
    if la>-1.05 and land(math.degrees(lo),math.degrees(la)):o.append([round(la,3),round(lo,3)])
json.dump(o,open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','src','land.json'),'w'));print(len(o),'نقطة')
