---
name: product-scroll-3d
description: Build a scroll-driven 3D product or app landing page - one object travels the whole page, opens into layers, reassembles, with its own phone layout. Use for "3D showcase site", scroll storytelling, or a web version of a Zado film. Not for rendered video (motion-film-3d) or small UI animation (motion).
---

# Scroll-driven 3D page

Our own method. Read `threejs` references for the 3D code and `motion` for interface animation.

1. **Material.** Real GLB > simple modelled shape > sequence of rendered frames > still photo. Pick the best one available and say why in a sentence. A page made from our Blender scenes should use rendered frames or an exported GLB.
2. **Script first.** A table with scroll range, what the object does, camera, words shown. Get approval before code.
3. **One timeline.** Scroll progress 0..1 drives everything, as a pure function of progress, so scrolling back replays exactly backwards. No timers inside it. Smooth the progress value, not each object.
4. **Scenes to choose from.** Opening, variants, take apart, look closer, sizes, how it works, comparison, questions, order. Four to six is enough. The object never leaves the page between them.
5. **Take apart.** Move parts along one axis with staggered ranges, label a part only while it is still, bring them back before the next scene.
6. **Phone.** Its own camera and layout, not a squeezed desktop. Cap pixel ratio at 2, compress models, pause drawing off screen.
7. **Fallback.** With reduced motion, no WebGL or a slow device: still images and all the text. Text and the order link live in HTML, never only in the canvas.
8. **Check.** Screenshots at several scroll positions for 390, 768 and 1440 px, backwards as well as forwards, frame time during scroll, one round of fixes. Report what was not tested.

Never invent reviews, customer counts or awards.
