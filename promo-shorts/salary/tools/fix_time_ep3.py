"""كلمات Whisper حط بدايتها غلط في الحلقة ٣ (اتراجعت على موجة الصوت). بيتشغل بعد voice.py"""
import json,os
SPEED=1.13;K=1.04/SPEED  # الأوقات اتقاست على سرعة 1.04
p=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','src','ep3','vo.json');v=json.load(open(p))
FIX={'who':[('فتح',0,.72),('لا.',0,4.76),('لا.',1,9.6)],'twist':[('وحدة:',0,1.82)],'more':[('مجانًا.',0,10.66),('ونام.',0,12.58)],'reveal':[('وهنا',0,0),('دخل...',0,.78),('زادو.',0,1.72)],'cta':[('واكتب',0,11.0)],'features':[('يوم.',0,7.86)]}
for l in v:
    for w,n,s in FIX.get(l['id'],[]):
        [x for x in l['words'] if x['w']==w][n]['s']=round(s*K,3);[x for g in l['groups'] for x in g['words'] if x['w']==w][n]['s']=round(s*K,3)
    for g in l['groups']:g['s']=g['words'][0]['s']
    t=[x['s'] for x in l['words']];assert t==sorted(t),(l['id'],t)
json.dump(v,open(p,'w'),ensure_ascii=False)
for l in v:print(l['id'],' | '.join(' '.join(x['w'] for x in g['words']) for g in l['groups']))
