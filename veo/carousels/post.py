"""Schedule one carousel through the Buffer CLI and read it back.
Usage: post.py DIR ID tiktok|instagram WHEN      (WHEN = 2027-01-02T19:00:00+03:00, or "now")"""
import json, subprocess, sys
from pathlib import Path
CH = {'tiktok': '6b31a2c5ff36e1dda205fcf4', 'instagram': '6b31cdcaff36e1dda208b42d'}
d, pid, net, when = Path(sys.argv[1]), *sys.argv[2:5]
post = next(p for p in json.loads((Path(__file__).parent / 'posts.json').read_text()) if p['id'] == pid)
buf = lambda *a: json.loads(subprocess.run(['buffer', *a, '--output', 'json'], check=True, stdout=subprocess.PIPE, text=True).stdout)
files = sorted((d / pid).glob('[1-9].jpg'))
assert len(files) == len(post['slides'])
ids = buf('assets', 'upload', *map(str, files))
assert all(a['status'] == 'ready' for a in ids), ids
body = {'channelId': CH[net], 'text': post['cap'], 'schedulingType': 'automatic', 'aiAssisted': True,
        'assets': [{'image': {'id': a['id'], 'metadata': {'altText': f'{s[1]} {s[2]}', 'dimensions': {'width': 1080, 'height': 1350}}}} for a, s in zip(ids, post['slides'])],
        'metadata': {'tiktok': {'isAiGenerated': True, 'isBrandOrganic': True, 'title': post['slides'][0][1]}} if net == 'tiktok'
        else {'instagram': {'type': 'carousel', 'shouldShareToFeed': True, 'isAiGenerated': True}}}
body |= {'mode': 'shareNow'} if when == 'now' else {'mode': 'customScheduled', 'dueAt': when}
f = d / f'{pid}.{net}.json'; f.write_text(json.dumps(body, ensure_ascii=False))
subprocess.run(['buffer', 'posts', 'create', '--input', str(f), '--dry-run'], check=True, stdout=subprocess.DEVNULL)
if '--dry' in sys.argv: sys.exit(print('dry ok', pid, net))
r = buf('posts', 'create', '--input', str(f))
i = (r.get('post') or r)['id']
print(pid, net, buf('posts', 'get', '--id', i, '--fields', 'id,dueAt,status,channelService,error'))
