---
name: motion
description: "Animate web UI with the Motion library (motion, motion/react, motion-v, formerly framer-motion): enter and exit, hover and tap, scroll, layout and shared-element transitions, drag, springs, stagger. Use when the user names Motion or framer-motion, or when animating a React or Vue project. Not for GSAP or Three.js pages, or for rendering video."
---

# Motion

Install in the web project, not globally: `npm install motion` (React, JavaScript) or `npm install motion-v` (Vue).

## 1. If the `motion` MCP server is connected

It serves Motion's own skills and docs, always current, so prefer it.

- If a skill named `motion:<name>` fits the request, load it and follow it.
- Otherwise read the resource `motion://skills`, pick the skill that fits, and read its `skill://` file.
- Look up an API with `search-motion-docs` before writing a non-trivial animation. See [docs](references/docs.md).

Some tools and example sources need the paid Motion+ plan. Say so when one is missing; do not reconstruct source you cannot see.

## 2. If it is not connected

Use the local copies below. They are a snapshot from November 2026. For an API they do not cover, check https://motion.dev/docs instead of relying on memory.

| Need | Read |
|---|---|
| Any animation: performance, design, accessibility | [animate](references/animate.md), always first |
| Whether plain CSS is enough | [css-or-motion](references/css-or-motion.md) |
| React / Next.js | [react](references/react.md) |
| Vue | [vue](references/vue.md) |
| Plain JavaScript or HTML | [motion](references/motion.md) |
| Base UI components | [base-ui](references/base-ui.md) |
| framer-motion to motion, or a version upgrade | [upgrade](references/upgrade.md) |

To connect the server in Claude Code: `claude mcp add --transport http --scope user motion https://mcp.motion.dev`. It is free and needs no account.
Do not run `npx motion-ai` when this skill is linked from a skill vault: that installer replaces the `motion` skill folder.

Source: https://github.com/motiondivision/ai-kit commit 293de53 (2026-11-28), MIT according to its package.json and README. SKILL.md is adapted; the references are the originals without frontmatter.
