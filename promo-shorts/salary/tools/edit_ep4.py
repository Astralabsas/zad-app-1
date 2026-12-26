"""مونتاج الحلقة ٤ «أقساط أبو فهد»: EP=ep4 python tools/edit.py
M = لقطة متحركة لو public/mv/<id>.mp4 موجود، وإلا الصورة الثابتة public/ph/<id>.jpg بكاميرا العمق،
    وإلا بديل مؤقت من لقطات المسلسل لحين اكتمال رندر الصور على GitHub Actions."""
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MV = os.path.join(ROOT, 'public', 'mv')
PH = os.path.join(ROOT, 'public', 'ph')


def table(S, A):
    P = dict(ease='punch')
    Z = dict(open=1)

    def M(src, a=(.5, .5, 1.02), b=(.5, .5, 1.12), at=0, fb=None, **k):
        for cand in (src, fb):
            if not cand:
                continue
            if os.path.exists(f'{MV}/{cand}.mp4'):
                return dict({'mv': cand, 'at': at, 'from': list(a), 'to': list(b)},
                            **{x: y for x, y in k.items() if x != 'pan'})
            if os.path.exists(f'{PH}/{cand}.jpg'):
                return S(cand, (a[0], a[1], max(1.04, a[2])), (b[0], b[1], b[2] + .08), **k)
        return S(src, a, b, **k)

    R = lambda src, a, b, **k: S(src, a, b, open=1, k=.22, **k)

    E = {
        'hook': [
            (0, '4a1', M('dad_salary', (.52, .42, 1.12), (.54, .38, 1.32), pan=[.02, 0], **Z)),
            (('وقبل', 0, -.05), '4a2', M('e4_alerts', (.5, .45, 1.06), (.5, .42, 1.28), fb='e3_face', **Z)),
            (('قسطين', 0, -.05), '4a3', M('e3_next', (.5, .52, 1.08), (.5, .55, 1.24), **Z)),
            (('طيب', 0, -.05), '4a4', M('e4_alerts', (.5, .4, 1.22), (.5, .38, 1.42), fb='dad_wallet', **Z)),
        ],
        'who': [
            (0, '4b1', M('e4_car', (.5, .48, 1.04), (.52, .45, 1.22), fb='dad_salary', **Z)),
            (('بس', 1, -.05), '4b2', M('e4_ac', (.5, .48, 1.04), (.48, .44, 1.22), fb='e3_night', **Z)),
        ],
        'twist': [
            (0, '4c1', M('e4_argue', (.56, .48, 1.06), (.48, .46, 1.2), fb='e3_mom', **Z)),
            (('وفهد', 0, -.05), '4c2', M('e3_fahd', (.5, .48, 1.04), (.5, .42, 1.2), **Z)),
            (('والجدة', 0, -.05), '4c3', M('e3_gran', (.5, .48, 1.02), (.5, .45, 1.24), **Z)),
        ],
        'more': [
            (0, '4d1', M('e3_night', (.5, .48, 1.04), (.5, .44, 1.22), **Z)),
            (('اشترى', 0, -.05), '4d2', M('e4_feast', (.5, .48, 1.04), (.52, .46, 1.2), fb='crowd', **Z)),
            (('لين', 0, -.05), '4d3', R('r_fahdrd', (.6, .5, 1.32), (.52, .45, 1.06), pan=[.04, 0], gain=.75)),
            (('وارتطم', 0, -.05), '4d4', M('e3_next', (.5, .52, 1.15), (.5, .55, 1.36), **Z, **P)),
        ],
        'father': [
            (0, '4e1', M('e3_mirror', (.5, .5, 1.04), (.62, .48, 1.38), **Z)),
        ],
        'waste': [
            (0, '4f1', R('r_kafdday', (.5, .62, 1.38), (.5, .4, 1.06), pan=[0, .03], gain=.75)),
            (('القروض', 0, -.06), None, None),
        ],
        'reveal': [
            (0, '4g0', M('n_shadow', (.5, .5, 1.02), (.5, .58, 1.38), **Z)),
            (('زادو', 0, 0), '4g1', M('n_open', (.5, .52, 1.32), (.5, .5, 1.06), **Z, **P)),
        ],
        'features': [
            (0, None, None),
            (('من', 1, -.04), '4h1', M('n_happy', (.5, .52, 1.28), (.5, .5, 1.08), **Z)),
        ],
        'family': [
            (0, '4i1', R('r_ktower', (.46, .58, 1.48), (.5, .44, 1.04), pan=[.02, .02])),
        ],
        'cta': [
            (0, '4j1', M('e4_calm', (.5, .48, 1.04), (.5, .45, 1.18), fb='e3_coffee', **Z)),
            (('زاد', 0, -.08), '4j2', S('n_end', (.5, .5, 1.0), (.5, .5, 1.05), ease='lin', k=.1, open=1)),
        ],
        'outro': [
            (0, '4k1', M('e3_family', (.5, .42, 1.14), (.49, .42, 1.1), **Z)),
            (('والحلقة', 0, -.05), '4k2', M('e4_next', (.5, .52, 1.08), (.5, .55, 1.22), fb='e3_board', **Z)),
        ],
    }

    tails = {'cta': .35, 'outro': 1.0, 'father': .75, 'family': .55, 'twist': .35, 'reveal': 1.1}
    extra = {'4st': R('r_kafd', (.5, .36, 1.45), (.5, .34, 1.65), gain=.4) | {'dur': 2.4}}
    return E, tails, extra
