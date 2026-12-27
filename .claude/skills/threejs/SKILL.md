---
name: threejs
description: Three.js skills bundled in one (13 guides, WebGL and WebGPU/TSL) — scene setup, cameras, geometry, materials, textures, lighting/shadows, loading glTF models, animation, interaction (raycast, controls, drag), shaders, post-processing (bloom, DOF), asset compression, React Three Fiber, performance. Use whenever building 3D web pages, 3D product showcases, or any three.js / R3F scene.
license: MIT
---

# Three.js — bundle of the 13 cloudai-x/threejs-skills guides

Source: https://github.com/cloudai-x/threejs-skills (MIT). Read only the reference file(s) that match the task, before writing code:

| Task | Read |
|---|---|
| New scene, camera, renderer, tone mapping, resize, render loop, cleanup | `references/threejs-fundamentals.md` |
| Built-in shapes, 3D text, custom vertices, instancing, points/lines | `references/threejs-geometry.md` |
| Materials (PBR, toon, unlit...), blending, node materials | `references/threejs-materials.md` |
| Textures, color space, UVs, cubemaps, render targets | `references/threejs-textures.md` |
| Lights, shadows, HDR environment / image-based lighting | `references/threejs-lighting.md` |
| Loading glTF/GLB, Draco/KTX2, HDR, progress bar | `references/threejs-loaders.md` |
| Compressing/optimizing models (gltf-transform, gltfjsx) | `references/threejs-asset-pipeline.md` |
| Keyframe/skeletal/morph animation, playing glTF clips | `references/threejs-animation.md` |
| Click/hover on objects, OrbitControls, drag, gizmos | `references/threejs-interaction.md` |
| Custom GLSL shaders, TSL | `references/threejs-shaders.md` |
| Bloom, depth of field, AO, glow, color grading | `references/threejs-postprocessing.md` |
| React Three Fiber + drei | `references/threejs-react-three-fiber.md` |
| Slow scene, jank, memory, draw calls | `references/threejs-performance.md` |

A typical 3D product page needs fundamentals + loaders + lighting + materials (+ interaction), then performance as a final check. For scroll-driven 3D motion, combine with the `gsap` skill (ScrollTrigger).
