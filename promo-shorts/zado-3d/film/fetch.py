# fetch.py DIR : CC0 plants and light from polyhaven.com, each file checked by its md5
import concurrent.futures as cf, hashlib, json, os, sys, urllib.request as u
D = sys.argv[1]; MODELS = {"fern_02": "2k", "moss_01": "2k", "grass_bermuda_01": "2k", "grass_medium_01": "1k", "dandelion_01": "2k", "periwinkle_plant": "2k", "celandine_01": "2k", "flower_gazania": "2k", "rock_moss_set_01": "2k", "shrub_01": "1k"}
def get(url):
    for t in range(4):
        try: return u.urlopen(u.Request(url, headers={"User-Agent": "asset-fetch/1.0"}), timeout=90).read()
        except Exception as e: err = e
    raise err
def save(p, f):
    if not os.path.exists(p):
        b = get(f["url"]); assert hashlib.md5(b).hexdigest() == f["md5"], p; os.makedirs(os.path.dirname(p), exist_ok=True); open(p, "wb").write(b)
jobs = []
for m, r in MODELS.items():
    f = json.loads(get("https://api.polyhaven.com/files/" + m))["blend"][r]["blend"]; jobs.append((f"{D}/{m}/{m}.blend", f)); jobs += [(f"{D}/{m}/{k}", v) for k, v in f["include"].items()]
for p, f in jobs: assert os.path.realpath(p).startswith(os.path.realpath(D) + os.sep), p
jobs.append((f"{D}/meadow.hdr", json.loads(get("https://api.polyhaven.com/files/meadow"))["hdri"]["4k"]["hdr"]))
with cf.ThreadPoolExecutor(8) as e: list(e.map(lambda j: save(*j), jobs))
print(len(jobs), "files", sum(os.path.getsize(p) for p, _ in jobs) // 10**6, "MB")
