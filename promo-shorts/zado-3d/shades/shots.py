"""Timeline at 30 fps, frames 1..900. The beat (93.75 BPM) is 19.2 frames, cuts sit on beats and half beats."""
BEAT = 19.2
def _s(a, b, *w, **k): return dict(range=(a, b), worlds=list(w), **k)
SHOTS = {
    "open": _s(1, 27, "noir"), "shadow": _s(28, 41, "noir"), "split": _s(42, 124, "noir", "ink", "vault", "gold", "cyber"), "shard": _s(125, 139, "noir"),
    "iface": _s(140, 156, "ink"), "istep": _s(157, 179, "ink"), "iwide": _s(180, 199, "ink"), "istrip": _s(200, 237, "ink", set=0), "ispot": _s(238, 254, "ink"), "izoom": _s(255, 275, "ink"),
    "dial": _s(276, 290, "vault"), "tunnel": _s(291, 304, "vault"), "vhero": _s(305, 314, "vault"), "explode": _s(315, 350, "vault"), "bars": _s(351, 372, "vault", set=0), "glow": _s(373, 391, "vault"), "burst": _s(392, 402, "vault"),
    "ghero": _s(403, 429, "gold"), "bill": _s(430, 468, "gold"), "spin": _s(469, 520, "gold", set=0), "allin": _s(521, 555, "gold"),
    "cfront": _s(556, 582, "cyber"), "cfly": _s(583, 599, "cyber", set=0), "cscreen": _s(600, 622, "cyber"), "proj": _s(623, 677, "noir", set=0), "who": _s(678, 737, "cyber"), "boss": _s(738, 763, "cyber"),
    "still": _s(764, 764, "noir", "ink", "vault", "gold", "cyber"),            # slots, mosaic and the projector screen are cut from these
    "temple": _s(815, 870, "noir", set=0), "end": _s(871, 900, "noir", set=0),
}
