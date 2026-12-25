"""هل المفتاح مجاني ولا مربوط بالدفع؟ سؤال نصي من كلمة واحدة لموديل مالوش طبقة مجانية. مابيطبعش المفتاح."""
import json,os,re,urllib.error,urllib.request
key=os.environ.get("K","").strip();B="https://generativelanguage.googleapis.com/v1beta/"
print("موجود:",bool(key),"| شكل المفتاح:", "Groq" if key.startswith("gsk_") else "Google" if key[:3] in("AIz","AQ.") else "غير معروف")
if not key.startswith(("AIz","AQ.")):raise SystemExit("مش مفتاح جوجل، اتساب")
def call(path,body=None):
    r=urllib.request.Request(B+path,json.dumps(body).encode() if body else None,{"x-goog-api-key":key,"Content-Type":"application/json"})
    try:return 200,json.load(urllib.request.urlopen(r,timeout=40))
    except urllib.error.HTTPError as e:return e.code,e.read().decode(errors="replace")
c,d=call("models?pageSize=200")
print("models",c,[m["name"][7:] for m in d["models"] if re.search("omni|veo|banana|image",m["name"])] if c==200 else d[:300].replace(key,"***"))
c,d=call("models/gemini-3.1-pro-preview:generateContent",{"contents":[{"parts":[{"text":"hi"}]}],"generationConfig":{"maxOutputTokens":1}})
t=json.dumps(d) if c==200 else d.replace(key,"***")
print("probe",c,"|","مدفوع" if c==200 else "مجاني" if re.search("(?i)free.?tier",t) else "مش واضح","|",sorted(set(re.findall(r'"quotaId": "([^"]+)"',t))),t[:500] if c!=200 else "")
