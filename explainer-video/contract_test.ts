import { assert, assertEquals, assertMatch } from "jsr:@std/assert@^1.0.0";

const ROOT = new URL(".", import.meta.url).pathname;
const REPO_ROOT = new URL("../", import.meta.url).pathname;

async function readText(relPath: string): Promise<string> {
  return await Deno.readTextFile(`${ROOT}${relPath}`);
}

async function readRepoText(relPath: string): Promise<string> {
  return await Deno.readTextFile(`${REPO_ROOT}${relPath}`);
}

function extractScriptBody(html: string): string {
  const matches = [...html.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script>/gi)];
  return matches.map((m) => m[1]).join("\n");
}

function extractStyleBody(html: string): string {
  const matches = [...html.matchAll(/<style\b[^>]*>([\s\S]*?)<\/style>/gi)];
  return matches.map((m) => m[1]).join("\n");
}

function parseAttributes(tag: string): Record<string, string> {
  const attrs: Record<string, string> = {};
  for (const m of tag.matchAll(/([a-zA-Z0-9_-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g)) {
    attrs[m[1]] = m[2] ?? m[3] ?? "";
  }
  return attrs;
}

Deno.test("1. Required project & asset files exist", async () => {
  const required = [
    "SPEC.md",
    "index.html",
    "package.json",
    "render.mjs",
    "assets/fonts/cairo.ttf",
    "assets/logo.svg",
    "compositions/intro-home.html",
    "compositions/room-pantry.html",
    "compositions/room-budget.html",
    "compositions/room-family.html",
    "compositions/room-voice-cta.html",
    "compositions/captions.html",
  ];
  for (const f of required) {
    const stat = await Deno.stat(`${ROOT}${f}`);
    assert(stat.isFile && stat.size > 0, `Expected non-empty file: ${f}`);
  }
  const wfStat = await Deno.stat(`${REPO_ROOT}.github/workflows/explainer-video-render.yml`);
  assert(wfStat.isFile && wfStat.size > 0, "Expected workflow file");
});

Deno.test("2. Root index.html meets HyperFrames contract, RTL, 1920x1080, and duration (30s..75s < 90s)", async () => {
  const html = await readText("index.html");

  assertMatch(html, /<html[^>]*\blang="ar"/);
  assertMatch(html, /<html[^>]*\bdir="rtl"/);

  // Composition variables JSON & Zad brand tokens
  const varsMatch = html.match(/data-composition-variables='([\s\S]*?)'/);
  assert(varsMatch, "Missing data-composition-variables on <html>");
  const vars = JSON.parse(varsMatch[1]) as Array<{ id: string; type: string; default: string }>;
  assert(Array.isArray(vars) && vars.length >= 6, "Expected >= 6 composition variables");
  const varMap = Object.fromEntries(vars.map((v) => [v.id, v.default]));
  assertEquals(varMap.brandEmerald, "#1B4332");
  assertEquals(varMap.brandCanvas, "#F7F6F2");
  assertEquals(varMap.brandInk, "#09090B");

  // Local Cairo font & offline vendor GSAP (no external CDNs)
  assertMatch(html, /url\(["']assets\/fonts\/cairo\.ttf["']\)/);
  assertMatch(html, /src="assets\/vendor\/gsap\.min\.js"/);
  assert(!/https?:\/\//i.test(html), "index.html must not reference external http(s) URLs");

  // Main root element attributes
  const rootMatch = html.match(/<div\b[^>]*\bid="root"[^>]*>/);
  assert(rootMatch, "Missing #root element");
  const rootAttrs = parseAttributes(rootMatch[0]);
  assertEquals(rootAttrs["data-composition-id"], "main");
  assertEquals(rootAttrs["data-width"], "1920");
  assertEquals(rootAttrs["data-height"], "1080");
  const totalDuration = Number(rootAttrs["data-duration"]);
  assert(
    Number.isFinite(totalDuration) && totalDuration > 30 && totalDuration <= 75 && totalDuration < 90,
    `Expected totalDuration in (30, 75], got ${totalDuration}`,
  );

  // Main timeline registration
  const script = extractScriptBody(html);
  assertMatch(script, /gsap\.timeline\(\s*\{\s*paused:\s*true\s*\}\s*\)/);
  assertMatch(script, /window\.__timelines\["main"\]\s*=/);
  assert(!/\.play\s*\(/.test(script), "Must never call .play() on root timeline");

  // Scene hosts
  const hostTags = [...html.matchAll(/<div\b[^>]*\bdata-composition-src="[^"]+"[^>]*>/g)].map((m) =>
    parseAttributes(m[0])
  );
  assertEquals(hostTags.length, 6, "Expected 5 room scenes + 1 captions host");

  const graphicsHosts = hostTags.filter((h) => h["data-track-kind"] === "graphics");
  const captionHosts = hostTags.filter((h) => h["data-track-kind"] === "captions");
  assertEquals(graphicsHosts.length, 5, "Expected 5 graphics room scenes");
  assertEquals(captionHosts.length, 1, "Expected 1 captions host");

  // Contiguous coverage of 5 rooms over [0, totalDuration]
  let cursor = 0;
  for (const h of graphicsHosts) {
    assert(h.class?.split(/\s+/).includes("clip"), `Host ${h.id} must have class="clip"`);
    assertEquals(h.id, h["data-composition-id"], `Host id must match data-composition-id`);
    assert(!h["data-composition-src"].startsWith("/"), "Asset/composition src must not start with /");
    const start = Number(h["data-start"]);
    const dur = Number(h["data-duration"]);
    assertEquals(start, cursor, `Expected contiguous scene ${h.id} starting at ${cursor}`);
    assert(dur > 0, `Scene ${h.id} must have positive duration`);
    cursor += dur;
  }
  assertEquals(cursor, totalDuration, "5 rooms must span exact totalDuration");
});

Deno.test("3. All sub-compositions obey HyperFrames rules, clip validity, deterministic motion, and unique IDs", async () => {
  const indexHtml = await readText("index.html");
  const hostMatches = [...indexHtml.matchAll(/<div\b[^>]*\bdata-composition-src="([^"]+)"[^>]*>/g)];
  const allElementIds = new Set<string>();
  const allGradientIds = new Set<string>();

  for (const m of hostMatches) {
    const hostAttrs = parseAttributes(m[0]);
    const compSrc = m[1];
    const compId = hostAttrs["data-composition-id"];
    const hostDuration = Number(hostAttrs["data-duration"]);
    const html = await readText(compSrc);

    // Must wrap inside <template> and style #root inline
    assertMatch(html, /^\s*<template>[\s\S]*<\/template>\s*$/);
    const style = extractStyleBody(html);
    assertMatch(style, /#root\s*\{/);
    assertMatch(
      html,
      new RegExp(`<div\\b[^>]*id="root"[^>]*data-composition-id="${compId}"`),
      `Missing #root with data-composition-id="${compId}" in ${compSrc}`,
    );

    // Must register window.__timelines[compId] after tweens
    const script = extractScriptBody(html);
    assertMatch(script, /gsap\.timeline\(\s*\{\s*paused:\s*true\s*\}\s*\)/, `${compSrc}: must create paused timeline`);
    const regIdx = script.search(new RegExp(`window\\.__timelines\\["${compId}"\\]\\s*=`));
    assert(regIdx > 0, `${compSrc}: missing window.__timelines["${compId}"] =`);
    const lastTweenIdx = Math.max(script.lastIndexOf("tl.fromTo("), script.lastIndexOf("tl.to("));
    assert(regIdx > lastTweenIdx, `${compSrc}: timeline must be registered after its tweens`);

    // Zero banned non-deterministic / forbidden APIs
    const forbidden = [
      { name: "Date.now()", re: /\bDate\.now\s*\(/ },
      { name: "Math.random()", re: /\bMath\.random\s*\(/ },
      { name: "repeat: -1", re: /repeat\s*:\s*-1\b/ },
      { name: "fetch(", re: /\bfetch\s*\(/ },
      { name: "setTimeout(", re: /\bsetTimeout\s*\(/ },
      { name: "setInterval(", re: /\bsetInterval\s*\(/ },
      { name: "requestAnimationFrame(", re: /\brequestAnimationFrame\s*\(/ },
      { name: "tl.play()", re: /\.play\s*\(/ },
      { name: "tl.from(", re: /\btl\.from\s*\(/ },
      { name: "external URL", re: /https?:\/\//i },
    ];
    for (const rule of forbidden) {
      assert(!rule.re.test(html), `${compSrc} violates rule: ${rule.name}`);
    }

    // Never tween visibility (use autoAlpha on nested layers)
    assert(!/visibility\s*:/i.test(script), `${compSrc}: must not tween visibility in GSAP`);

    // Collect all timed elements & verify class="clip" + bounds + no tween on .clip itself
    const clipIds = new Set<string>();
    for (const tagMatch of html.matchAll(/<[a-z0-9]+\b[^>]*\b(?:data-start|data-duration|class="[^"]*\bclip\b[^"]*")[^>]*>/gi)) {
      const attrs = parseAttributes(tagMatch[0]);
      if (attrs.id === "root") continue;
      assert(attrs.class?.split(/\s+/).includes("clip"), `${compSrc} element #${attrs.id} with timing must have class="clip"`);
      assert(attrs.id, `${compSrc} .clip element must have stable id`);
      const cStart = Number(attrs["data-start"]);
      const cDur = Number(attrs["data-duration"]);
      assert(Number.isFinite(cStart) && cStart >= 0, `${compSrc} #${attrs.id} invalid data-start`);
      assert(Number.isFinite(cDur) && cDur > 0, `${compSrc} #${attrs.id} invalid data-duration`);
      assert(
        cStart + cDur <= hostDuration + 0.001,
        `${compSrc} #${attrs.id} ends at ${cStart + cDur}s > hostDuration ${hostDuration}s`,
      );
      clipIds.add(attrs.id);
    }
    assert(clipIds.size > 0, `${compSrc} must contain at least one .clip element`);

    // Verify GSAP never tweens display/visibility/autoAlpha on a .clip element
    for (const clipId of clipIds) {
      const tweenClipRe = new RegExp(`tl\\.(?:fromTo|to|set)\\(\\s*["']#${clipId}["'][^;]*?(?:display|visibility|autoAlpha)`, "s");
      assert(!tweenClipRe.test(script), `${compSrc}: must not tween display/visibility/autoAlpha on .clip #${clipId}`);
    }

    // Verify CSS does not set transform on GSAP-animated elements
    const gsapTargets = new Set<string>();
    for (const tMatch of script.matchAll(/tl\.(?:fromTo|to|set)\(\s*["']#([a-zA-Z0-9_-]+)["']/g)) {
      gsapTargets.add(tMatch[1]);
    }
    for (const targetId of gsapTargets) {
      const cssBlockRe = new RegExp(`#${targetId}\\s*\\{[^}]*\\btransform\\s*:`, "i");
      assert(!cssBlockRe.test(style), `${compSrc}: CSS transform conflicts with GSAP on #${targetId}`);
    }

    // Verify unique non-root IDs & SVG gradient IDs across compositions
    for (const idMatch of html.matchAll(/\bid="([a-zA-Z0-9_-]+)"/g)) {
      const id = idMatch[1];
      if (id === "root") continue;
      assert(!allElementIds.has(id), `Duplicate element id "${id}" found in ${compSrc}`);
      allElementIds.add(id);
      if (id.includes("-grad")) {
        assert(!allGradientIds.has(id), `Duplicate SVG gradient id "${id}"`);
        allGradientIds.add(id);
      }
    }
  }
});

Deno.test("4. Captions sit inside 80% title-safe box and do not overlap", async () => {
  const captionsHtml = await readText("compositions/captions.html");
  const style = extractStyleBody(captionsHtml);

  // 80% title-safe on 1920x1080: x >= 192, right <= 1728 (right: 192px), bottom >= 108px
  assertMatch(style, /left:\s*192px/);
  assertMatch(style, /right:\s*192px/);
  const bottomMatch = style.match(/bottom:\s*(\d+)px/);
  assert(bottomMatch && Number(bottomMatch[1]) >= 108, "Captions bottom must be >= 108px (inside 80% title-safe)");

  const groups = [...captionsHtml.matchAll(/<div\b[^>]*\bid="cap-\d+"[^>]*>/g)].map((m) =>
    parseAttributes(m[0])
  );
  assert(groups.length >= 12, `Expected >= 12 Arabic caption groups, got ${groups.length}`);

  let prevEnd = 0;
  for (const g of groups) {
    const start = Number(g["data-start"]);
    const dur = Number(g["data-duration"]);
    assert(start >= prevEnd, `Caption ${g.id} overlaps previous caption (${start} < ${prevEnd})`);
    prevEnd = start + dur;
  }
  assert(prevEnd <= 72, `Captions exceed 72s root duration (${prevEnd})`);
});

Deno.test("5. Package, render.mjs, SPEC.md, and cloud workflow YAML match contract", async () => {
  const pkg = JSON.parse(await readText("package.json"));
  assert(pkg.dependencies?.gsap, "package.json must include gsap");
  assert(pkg.dependencies?.["playwright-core"], "package.json must include playwright-core");

  const renderJs = await readText("render.mjs");
  assertMatch(renderJs, /zado-explainer-ar\.mp4/);
  assertMatch(renderJs, /width:\s*1920,\s*height:\s*1080/);
  assertMatch(renderJs, /FPS\s*=\s*30/);
  assertMatch(renderJs, /route\.abort\(\)/); // Zero external network requests during render
  assertMatch(renderJs, /ffmpeg/);

  const spec = await readText("SPEC.md");
  for (const token of ["#1B4332", "#F7F6F2", "#09090B", "intro-home", "room-pantry", "room-budget", "room-family", "room-voice-cta", "2,160"]) {
    assert(spec.includes(token), `SPEC.md missing expected token: ${token}`);
  }

  const workflow = await readRepoText(".github/workflows/explainer-video-render.yml");
  assert(!workflow.includes("\t"), "Workflow YAML must not contain tabs");
  assertMatch(workflow, /\bworkflow_dispatch:/);
  assert(!/\n\s*(push|pull_request):/.test(workflow), "Workflow must be workflow_dispatch (cloud manual) only");
  assertMatch(workflow, /node-version:\s*22/);
  assertMatch(workflow, /ffmpeg/);
  assertMatch(workflow, /playwright-core install --with-deps/);
  assertMatch(workflow, /node render\.mjs/);
  assertMatch(workflow, /ffprobe/);
  assertMatch(workflow, /explainer-video\/out\/zado-explainer-ar\.mp4/);
  assertMatch(workflow, /retention-days:\s*5/);
});
