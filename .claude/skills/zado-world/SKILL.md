---
name: zado-world
description: Build Zado's family world (زادو وإخواته) - Blender scenes, characters, materials, lighting, and the scroll website made from them. Use for any Zad visual that shows the characters or their home - website worlds, stills, store pictures, calm films, "زي ديزني / جيبلي", "عالم زادو". Not for fast promo cuts to music (motion-film-3d) or UI animation (motion).
---

# Zado's world

One calm place where a family lives, not a set of ads. The owner's words: a world like a Ghibli or Disney film, peaceful and safe, somebody cooking, somebody in the orchard, a quiet visual experience.

The working scene is `promo-shorts/zado-3d/film/world.py`, rendered by `.github/workflows/promo-zado-film.yml`. Extend it, do not start a new one.

## What the owner rejected, so never again
| Rejected | Why it failed | Do instead |
|---|---|---|
| Real fur, wet glass eyes with an iris | "Why is it so scary": a real animal's skin on a cartoon face | Smooth soft body, drawn eyes |
| Bare plastic shapes on empty ground | Looks like a toy advert | Real plants, thousands of small parts, layers to the horizon |
| Sunglasses, suit, attitude | Not our Zado | The app's own Zado |
| One character posing | No life | Everyone busy with something |
| Dark green body, red cheeks | Heavy, reads as bruises | Mint body, pale pink cheeks |

**Rule: rich world, simple character.** Detail and real light go to the place. The faces stay simple.

## The family (source: `companion_catalog.dart`; never invent a sibling)
Same rounded body for all. Colour, build and what sits on the head tell them apart.

| Name | Body / shade | Build w,h | Head | Nature, usual job |
|---|---|---|---|---|
| زادو Zado | #37C98E / #0B6B4E | 1, 1 | two-leaf sprout | the host, greets you |
| فلة Fella | #FFC2D6 / #D9467E | 1, 1 | jasmine flower | gentle, cooks |
| فلفول Felfool | #EE4634 / #9F1D12 | .92, 1.1 | curled pepper stem | lively, gardens |
| توتة Toota | #9A6BFF / #4C2A9E | 1, 1 | beret | cheeky, swings, draws |
| معمول Maamoul | #E9C28E / #A77B3F | 1.12, .88 | sugar cap, glasses | the elder, sits by the door |
| بسبوس Basbous | #F2B23E / #B7791F | 1.1, .92 | syrup and pistachio | round and kind, table and bread |
| مشمش Mishmish | #FF9B52 / #C2541B | 1, 1 | one leaf | warm, hugs, naps |

Also: فانوس (Ramadan), تمرة, رمانة, غيمة. Children at .7 to .85 scale.

- **Face:** black arc eyes (happy) or small black ovals with two white dots. Thin brows, small open smile with a tongue. No iris, no teeth, no lashes. Cheeks are painted into the body colour, never a stuck-on disc.
- **Pose:** turn a working character at most about 15 degrees from the lens so both eyes show. The tool sits beside the face, never over it. Hands touch the thing they use.
- **Feet show:** grass is short around everybody.

## Materials
Colours below are sRGB; Blender 4.2, Principled.
- **Body:** roughness .52, subsurface .22, sheen .35, coat .12 at roughness .3. Lighter belly, slightly darker underneath, as vertex colour.
- **Leaves and grass:** always part translucent (.35 to .45), two greens drifting into each other, never one flat green.
- **Roof, stones, wood:** many hand-laid pieces, each with its own shade and a small tilt. Straight lines bend a little.
- **Enamel, ceramic, water:** the only shiny things. A few per picture.
- **Lamps and fire:** emission 2 to 5. Above that they turn white and lose their colour.
- **Real plants:** Poly Haven CC0 through `fetch.py`, checked by hash. Check each asset's size before placing it: gazania is modelled 8 times too big and mossy rocks 6 times. Never enlarge a shrub into a tree, its leaves become giant; build crowns from thousands of small leaves on soft clumps.

## Light
| Hour | Sun | Sky | Use |
|---|---|---|---|
| Morning (default) | warm white #FFE6C0, from the left, in front, soft edge 2.5° | pale to clear blue, soft clouds | home, garden |
| Golden hour | low, behind them, #FFCB82 | cream to peach | family table |
| Lantern night | faint blue moon | deep blue, stars | goodbye, download |

Shade is a colour (blue-green), never black. Fill light opposite the sun, faintly pink. AgX view, Medium High Contrast, saturation about 1.05. If the grass looks neon, it is wrong.

## Composition
1. Three layers in every picture: something near the lens, the family, a far horizon with trees and clouds.
2. At least five living things: steam, water, butterfly, smoke, swing, leaves.
3. One warm heart, usually the lit windows or the fire.
4. Nothing may stand between the lens and a face. No bare foreground: water, flowers or a path.
5. Focus holds every face in the group. Strong blur only in close-ups.
6. Calm: slow camera, no cuts, no flashes, nothing jumps at the viewer.

## Movement
Body breathes 2% over 3 to 4 s. Blink every 3 to 6 s, never all together. Everything loops at a different length. Cause and effect: he waters, a flower opens, the butterfly leaves. Use `motion` for text, `rossark-motion-skill` for acting.

## The website
One continuous slow flight through the same world, moved by the finger. The film is rendered in Blender, so a phone shows full quality without drawing 3D.

1. **Path:** pond, Zado greets → the pot (kitchen) → the vegetable bed (money grows) → the porch with Maamoul (medicine) → everyone at the table at sunset (family) → the house at night (download). One world, no cuts.
2. **Playback:** short video per part, a key frame at least every 8 frames so it scrubs smoothly, smaller version for phones, load the next part ahead. Separate phone and desktop framing, never a crop.
3. **Words and buttons are real HTML** over quiet areas of the picture, Arabic, right to left. Copy comes from the existing `website/app` sections; never invent numbers or reviews.
4. **Light live layer only:** pollen, a character that answers a tap. Sound off until asked for.
5. **Fallback:** reduced motion, data saver or a failed video gets still pictures with all the text.
6. Read `product-scroll-3d` for the timeline and checks, and `website/AGENTS.md` before any Next code.

## How to work
1. Still picture → owner approves → 10 moving seconds → approves → whole flight → site. Never skip a gate, never merge to `main` without being asked (it deploys).
2. Render only on GitHub Actions: 60% size and 64 samples for drafts, one job per view in parallel. Full size only for an approved picture.
3. After every render open every picture and check: is any face hidden, cut or frightening? anything the wrong size? empty areas? neon or burnt colours? still calm? Fix before showing.
4. Say what is wrong with a picture before the owner has to.
