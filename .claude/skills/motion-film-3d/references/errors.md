# Errors we already paid for

| Symptom | Cause | Fix |
|---|---|---|
| Assembly misses frames though every render job passed | `actions/download-artifact` stopped at 100 artifacts | page through the API, as the `film` job does |
| Crash on one late frame | the cut was only tested on some frames | run the whole cut on the animatic before the final |
| Python pool hangs | Python 3.14 starts workers with forkserver | `get_context("fork")` |
| Image fine at 36%, wrong at 100% | sizes in pixels | scale every size by height / 1920, test about ten full-size frames |
| Frame looks foggy after a flash | white added to a dark frame | weak, short flash, tinted |
| White box on a glossy floor | a light mirrored in it | `visible_glossy = False` |
| Text cut at the sides | camera pushed too far | project the corners before rendering |
| Smudge where a body was removed | inpainting | render a clean plate of the empty set |
| Mask thresholds off by world | passes saved through the view transform | save passes Raw, or measure known values |
| Exploded view looks empty | camera too low in 9:16, parts hidden | raise it to about 45 degrees and fill the frame |
