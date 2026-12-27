"""Timeline at 30 fps, frames 1..1020. The beat (93.75 BPM) is 19.2 frames, cuts sit on beats and half beats."""
BEAT, END = 19.2, 1020
EV = {"noir": -.25, "vault": -.15, "gold": -.15, "home": -.1}      # stops, on top of the lights; a shot can add its own with ev=
def _s(a, b, *w, **k): return dict(range=(a, b), worlds=list(w), **k)
SHOTS = {
    "open": _s(1, 27, "noir"), "shadow": _s(28, 41, "noir"), "split": _s(42, 124, "noir", "ink", "vault", "gold", "cyber"), "shard": _s(125, 139, "noir"),
    "iface": _s(140, 156, "ink"), "istep": _s(157, 179, "ink"), "iwide": _s(180, 199, "ink"), "istrip": _s(200, 237, "ink", set=0), "ispot": _s(238, 254, "ink"), "izoom": _s(255, 275, "ink"),
    "dial": _s(276, 290, "vault", ev=-.35), "tunnel": _s(291, 304, "vault"), "vhero": _s(305, 314, "vault"), "explode": _s(315, 350, "vault"), "dive": _s(351, 360, "vault"), "bars": _s(360, 376, "vault", set=0), "glow": _s(377, 391, "vault"), "burst": _s(392, 402, "vault"),
    "ghero": _s(403, 429, "gold"), "bill": _s(430, 468, "gold"), "spin": _s(469, 520, "gold", set=0), "allin": _s(521, 555, "gold"),
    "cfront": _s(556, 582, "cyber"), "cfly": _s(583, 600, "cyber", set=0), "cscreen": _s(600, 622, "cyber"), "proj": _s(623, 677, "noir", set=0), "who": _s(678, 737, "cyber"), "boss": _s(738, 766, "cyber"),
    "still": _s(764, 764, "noir", "ink", "vault", "gold", "cyber"),            # slots, mosaic and the projector screen are cut from these
    "lift": _s(815, 822, "noir", set=0), "temple": _s(823, 870, "noir", set=0), "end": _s(871, 900, "noir", set=0), "card": _s(901, 1020, "home"),
}
# four worlds on one body: where the borders between the slices stand (fractions of the width)
W5 = ["ink", "vault", "noir", "gold", "cyber"]
SPLIT = [(42, (0, 0, 1, 1)), (50, (0, 0, 1, 1)), (59, (.38, .38, 1, 1)), (69, (.30, .44, .72, 1)), (80, (.27, .50, .52, .77)), (92, (.25, .49, .49, .75)), (99, (.70, .84, .84, .97)), (106, (.03, .10, .10, .22)), (113, (.25, .49, .49, .75)), (119, (.49, .50, .50, .51)), (124, (0, 0, 1, 1))]
def borders(f):
    for (a, p), (b, q) in zip(SPLIT, SPLIT[1:]):
        if f <= b: t = max(0, (f - a) / (b - a)); t = t * t * (3 - 2 * t); return [x + (y - x) * t for x, y in zip(p, q)]
    return list(SPLIT[-1][1])
def slice_of(w, f):   # (left, right) of a world's slice, with room for the bends and the glow
    b = [0, *borders(f), 1]; i = W5.index(w); g = [borders(q) for q in (max(42, f - 5), f, min(124, f + 2))]
    lo = 0 if i == 0 else min(q[i - 1] for q in g); hi = 1 if i == 4 else max(q[i] for q in g)
    return (max(0, lo - .14), min(1, hi + .14)) if hi - lo > .004 else None
