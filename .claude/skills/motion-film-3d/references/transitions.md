# Transitions

All in `promo-shorts/zado-3d/shades/edit.py` (branch `promo/zado-shades`). Change shape, colour and direction for each film. Put the cut on a beat and let something survive it, usually the shades.

| Name | What happens | Where |
|---|---|---|
| World split | strings of light drag other worlds in over one body | `split`, `shots.borders` |
| Snap | the strings catch on an object and break | `frame`, shot `shard` |
| Ink splat | solid colour, black, then the drawing tears open | `splat` |
| Tile shatter / build | he breaks into cards, or cards build him | `pieces`, `fly`, `build` |
| Lens sun | a pupil grows into the next spotlight | `sun` |
| Halftone to dot | the picture becomes dots, one dot becomes the next object | `halftone` |
| Dive | radial blur through a ring into the next set | `zoomblur`, shot `dive` |
| Poster flip | a wall of cards turns over from the middle | `poster`, `flips` |
| Typed | the picture turns into characters, a scan line builds the next one | `ascii_`, `born` |
| World in the lens | the next shot plays in the glasses and we fall in | `lensview` |
| Projector | his eyes project the worlds, slides change on the beat | `proj` |
| Lights out | only two eyes stay, then the hit | `dark` |
| Reels and mosaic | slot reels stop on the beat into one body of many worlds, then drop | `slots`, `mosaic`, `drop` |

New one: write a function of frame number and image that is exactly the old shot at its first frame and exactly the new shot at its last.
