---
name: motion-film-3d
description: Make a 3D motion-graphics film cut to music, in code - character promos, product films, logo stings, kinetic type, TikTok/Reels - with Blender (materials, smoke, glass) or Three.js (fast, graphic). Use for any Zado or Zad promo video, for "make it like this video", or when a rendered film needs a beat map, transitions or a quality check. Not for web page animation (motion, product-scroll-3d) or in-app Flutter motion.
---

# 3D motion film

Our own method, learned while making the 34 s Zado "shades" film. The worked example is `promo-shorts/zado-3d/shades/` on branch `promo/zado-shades`: `shots.py` timeline, `worlds.py` + `stage.py` Blender, `post.py` looks, `edit.py` cut, `sound.py` music, `film.sh` assembly. Read a file there before rewriting what it does.

## Rules that hold every time
- One idea in one sentence, and one thing that never changes on screen while everything else does (for Zado: the shades).
- Cause and effect: each event starts the next. The biggest turn comes at about two thirds. The last beat answers the first.
- Take rhythm, structure and craft from a reference. Write a new story, character, text and music; never reuse its frames or audio.
- Every paused frame reads at thumbnail size: one focal point, three depth layers, no empty third of the frame.
- Few tokens, few rounds. Show the owner something watchable early and stop polishing when they say it is good.

## Steps
1. **Brief.** Message, main character, length, format, text on screen, music. Default: 9:16, 1080x1920, 30 fps. Ask only for what blocks the work.
2. **Reference, if any.** Cut it to frames, log shot ranges, camera move, light, transition, sound event. Work from its frames, not from memory of it.
3. **Beat map.** `scripts/beats.py music.wav --fps 30` gives tempo, beats, hits and loud/quiet stretches as frame numbers. Put every cut and impact in ONE timeline file that both picture and sound read.
4. **Direction.** Offer three clearly different ideas, or go straight on when the owner already chose. Then 3 key frames and about 4 s with sound for approval.
5. **Animatic.** Whole film at 36% size and 10 samples, with sound. Send it. Fix story, framing and legibility here; it costs about a tenth of the final.
6. **Final.** Full size, 16 samples plus denoise, in small chunks that can be repeated alone. Keep the raw passes so a re-cut needs no re-render.
7. **Check, then deliver.** `scripts/check.py film.mp4 --frames 1020 --size 1080x1920 --sheet sheet.png`, look at the sheet and at full-size frames, then give a direct link that was downloaded and compared.

## Which engine
| Need | Use |
|---|---|
| Glass, metal, soft shadow, depth of field, smoke | Blender Cycles |
| Flat, graphic, many quick variants | Three.js (see the `threejs` skill) |
| Comic, neon, halftone looks | Blender passes (normal, light, id) styled in numpy/OpenCV |

**In this repo Blender never runs in the codespace.** Rendering goes to GitHub Actions: `.github/workflows/promo-zado-shades.yml`, started by changing `run.json` on the promo branch. Measured on 20 runners: 36% film 12 min, full film 1 h 20 min.

## Read when needed
- [references/look.md](references/look.md): light, colour, camera, type.
- [references/transitions.md](references/transitions.md): the transitions we have, with their function names.
- [references/errors.md](references/errors.md): symptom, cause, fix. Read before the first render and whenever something looks wrong.
