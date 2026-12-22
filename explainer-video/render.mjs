import { createServer } from 'node:http';
import { mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright-core';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const MODULES = path.join(HERE, 'node_modules');
const WORK = path.join(HERE, 'work');
const FRAMES = path.join(WORK, 'frames');
const OUT_DIR = path.join(HERE, 'out');
const OUT_MP4 = path.join(OUT_DIR, 'zado-explainer-ar.mp4');
const FPS = 30;

// The father's voice over each room (Gemini TTS, assets/voice): file and the
// second it starts. The chimes stay under it, quieter.
const NARRATION = [
  ['01_intro.wav', 0.8],
  ['02_house.wav', 12.6],
  ['03_money.wav', 27.6],
  ['04_family.wav', 42.6],
  ['05_voice.wav', 57.8],
];

function narrationFilter() {
  const voices = NARRATION.map(
    ([, at], i) =>
      `[${i + 2}:a]aresample=44100,pan=stereo|c0=c0|c1=c0,adelay=${Math.round(at * 1000)}:all=1,volume=1.6[v${i}]`,
  );
  const inputs = NARRATION.map((_, i) => `[v${i}]`).join('');
  return [
    '[1:a]volume=0.35[bed]',
    ...voices,
    `[bed]${inputs}amix=inputs=${NARRATION.length + 1}:duration=first:normalize=0[a]`,
  ].join(';');
}

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.ttf': 'font/ttf',
  '.woff2': 'font/woff2',
};

function resolveLocalFile(urlPath) {
  const clean = path.posix.normalize(urlPath.split('?')[0]);
  if (clean === '/' || clean === '') {
    return path.join(HERE, 'index.html');
  }
  if (clean === '/assets/vendor/gsap.min.js') {
    return path.join(MODULES, 'gsap', 'dist', 'gsap.min.js');
  }
  const rel = clean.replace(/^\/+/, '');
  const resolved = path.resolve(HERE, rel);
  if (!resolved.startsWith(HERE + path.sep)) {
    return null;
  }
  return resolved;
}

/**
 * Generates a deterministic 44.1 kHz stereo WAV with warm pentatonic chimes
 * on room transitions and beat accents so the explainer has subtle sound
 * without any external audio network fetches.
 */
async function buildDeterministicAudioWav(wavPath, durationSec) {
  const sampleRate = 44100;
  const numChannels = 2;
  const numFrames = Math.ceil(durationSec * sampleRate);
  const pcm = new Int16Array(numFrames * numChannels);

  // C-major pentatonic chimes (Hz) aligned with scene & beat timestamps
  const cues = [
    [0.25, 523.25, 0.55, 0.16],
    [4.25, 659.25, 0.65, 0.18],
    [12.15, 587.33, 0.6, 0.16],
    [14.3, 783.99, 0.5, 0.14],
    [19.6, 659.25, 0.6, 0.15],
    [27.15, 523.25, 0.6, 0.16],
    [29.4, 659.25, 0.5, 0.14],
    [34.2, 783.99, 0.65, 0.17],
    [42.15, 587.33, 0.6, 0.16],
    [48.3, 880.0, 0.7, 0.16],
    [57.15, 659.25, 0.65, 0.17],
    [60.1, 783.99, 0.55, 0.15],
    [64.3, 1046.5, 0.85, 0.18],
  ];

  for (const [startSec, freq, durSec, amp] of cues) {
    const startIdx = Math.floor(startSec * sampleRate);
    const lenIdx = Math.floor(durSec * sampleRate);
    for (let i = 0; i < lenIdx && startIdx + i < numFrames; i++) {
      const t = i / sampleRate;
      const env = Math.min(1, t / 0.015) * Math.exp(-5.2 * t);
      const val =
        (Math.sin(2 * Math.PI * freq * t) * 0.72 +
          Math.sin(2 * Math.PI * freq * 2 * t) * 0.28) *
        env *
        amp;
      const sample = Math.round(val * 32767);
      const idx = (startIdx + i) * numChannels;
      pcm[idx] = Math.max(-32768, Math.min(32767, pcm[idx] + sample));
      pcm[idx + 1] = Math.max(-32768, Math.min(32767, pcm[idx + 1] + sample));
    }
  }

  const dataByteLen = pcm.length * 2;
  const header = Buffer.alloc(44);
  header.write('RIFF', 0);
  header.writeUInt32LE(36 + dataByteLen, 4);
  header.write('WAVE', 8);
  header.write('fmt ', 12);
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20);
  header.writeUInt16LE(numChannels, 22);
  header.writeUInt32LE(sampleRate, 24);
  header.writeUInt32LE(sampleRate * numChannels * 2, 28);
  header.writeUInt16LE(numChannels * 2, 32);
  header.writeUInt16LE(16, 34);
  header.write('data', 36);
  header.writeUInt32LE(dataByteLen, 40);

  await writeFile(wavPath, Buffer.concat([header, Buffer.from(pcm.buffer)]));
}

async function main() {
  const stillsOnly = process.argv.includes('--stills');
  await rm(FRAMES, { recursive: true, force: true });
  await mkdir(FRAMES, { recursive: true });
  await mkdir(OUT_DIR, { recursive: true });

  const server = createServer(async (req, res) => {
    try {
      const urlPath = decodeURIComponent((req.url || '/').split('?')[0]);
      const file = resolveLocalFile(urlPath);
      if (!file) {
        res.statusCode = 403;
        res.end();
        return;
      }
      const data = await readFile(file);
      const ext = path.extname(file).toLowerCase();
      res.setHeader('content-type', MIME_TYPES[ext] || 'application/octet-stream');
      res.end(data);
    } catch {
      res.statusCode = 404;
      res.end();
    }
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const port = server.address().port;
  const origin = `http://127.0.0.1:${port}`;

  const browser = await chromium.launch({
    headless: true,
    args: [
      '--use-gl=angle',
      '--use-angle=swiftshader',
      '--enable-unsafe-swiftshader',
      '--ignore-gpu-blocklist',
    ],
  });

  try {
    const page = await browser.newPage({ viewport: { width: 1920, height: 1080 } });
    const errors = [];
    page.on('pageerror', (err) => errors.push(`pageerror: ${err.message}`));
    page.on('console', (msg) => {
      if (msg.type() === 'error') errors.push(`console.error: ${msg.text()}`);
    });

    // Enforce zero external network fetches during render
    await page.route('**/*', (route) => {
      const url = route.request().url();
      if (
        url.startsWith(origin) ||
        url.startsWith('data:') ||
        url.startsWith('blob:')
      ) {
        return route.continue();
      }
      errors.push(`blocked external request: ${url}`);
      return route.abort();
    });

    await page.goto(`${origin}/index.html`, { waitUntil: 'networkidle' });

    const totalDuration = await page.evaluate(async () => {
      await document.fonts.ready;
      if (typeof gsap === 'undefined') {
        throw new Error('GSAP failed to load');
      }

      const rootVarsRaw = document.documentElement.getAttribute('data-composition-variables');
      const vars = {};
      if (rootVarsRaw) {
        for (const item of JSON.parse(rootVarsRaw)) {
          vars[item.id] = item.default;
          if (item.type === 'color') {
            document.documentElement.style.setProperty(`--${item.id}`, item.default);
          }
        }
      }

      const hosts = [...document.querySelectorAll('[data-composition-src]')];
      for (const host of hosts) {
        const hostId = host.getAttribute('data-composition-id') || host.id;
        const src = host.getAttribute('data-composition-src');
        const resp = await fetch(src);
        if (!resp.ok) throw new Error(`Failed to fetch composition: ${src}`);
        const html = await resp.text();
        const doc = new DOMParser().parseFromString(html, 'text/html');
        const tpl = doc.querySelector('template');
        if (!tpl) throw new Error(`Missing <template> in ${src}`);

        const frag = tpl.content.cloneNode(true);
        const styles = [...frag.querySelectorAll('style')];
        for (const st of styles) {
          st.textContent = st.textContent.replaceAll(
            '#root',
            `#${hostId} > [data-composition-id="${hostId}"]`,
          );
          document.head.appendChild(st);
        }

        const scripts = [...frag.querySelectorAll('script')];
        for (const sc of scripts) sc.remove();

        host.appendChild(frag);

        // Apply data-var-text bindings
        for (const el of host.querySelectorAll('[data-var-text]')) {
          const key = el.getAttribute('data-var-text');
          if (key && vars[key] !== undefined) el.textContent = vars[key];
        }

        // Execute sub-composition script cleanly
        for (const sc of scripts) {
          const fn = new Function(sc.textContent);
          fn();
        }

        if (!window.__timelines || !window.__timelines[hostId]) {
          throw new Error(`Missing timeline registration for ${hostId}`);
        }
      }

      // Decode any SVG/img assets before rendering
      await Promise.all(
        [...document.querySelectorAll('img')].map((img) =>
          img.decode().catch(() => {}),
        ),
      );

      window.__seekTo = (t) => {
        const mainTl = window.__timelines['main'];
        if (mainTl) mainTl.time(t, false);

        for (const host of hosts) {
          const id = host.getAttribute('data-composition-id') || host.id;
          const start = Number(host.dataset.start || 0);
          const duration = Number(host.dataset.duration || 0);
          const active = t >= start && t < start + duration;
          host.style.display = active ? 'block' : 'none';
          if (!active) continue;

          const localT = t - start;
          const tl = window.__timelines[id];
          if (tl) tl.time(localT, false);

          const clips = [...host.querySelectorAll('.clip')];
          for (const clip of clips) {
            const cStart = Number(clip.dataset.start || 0);
            const cDur = Number(clip.dataset.duration || 0);
            const visible = localT >= cStart && localT < cStart + cDur;
            clip.style.visibility = visible ? 'visible' : 'hidden';
          }
        }
      };

      window.__seekTo(0);
      const mainRoot = document.getElementById('root');
      return Number(mainRoot.getAttribute('data-duration') || 72);
    });

    if (errors.length > 0) {
      throw new Error(`Render errors:\n${errors.join('\n')}`);
    }

    const totalFrames = Math.round(totalDuration * FPS);
    if (stillsOnly) {
      const sampleTimes = [1.5, 6.0, 15.0, 22.5, 32.0, 38.0, 48.0, 54.0, 61.0, 68.0];
      for (let i = 0; i < sampleTimes.length; i++) {
        await page.evaluate((t) => window.__seekTo(t), sampleTimes[i]);
        await page.screenshot({
          path: path.join(FRAMES, `still-${String(i).padStart(2, '0')}.jpg`),
          type: 'jpeg',
          quality: 92,
        });
      }
      console.log(`Captured ${sampleTimes.length} still frames in ${FRAMES}`);
      return;
    }

    console.log(`Rendering ${totalFrames} frames (${totalDuration}s @ ${FPS}fps)...`);
    for (let i = 0; i < totalFrames; i++) {
      const t = i / FPS;
      await page.evaluate((timeSec) => window.__seekTo(timeSec), t);
      await page.screenshot({
        path: path.join(FRAMES, `${String(i).padStart(5, '0')}.jpg`),
        type: 'jpeg',
        quality: 92,
      });
      if (i % 150 === 0 || i === totalFrames - 1) {
        console.log(`Frame ${i + 1}/${totalFrames} (t=${t.toFixed(2)}s)`);
      }
    }

    if (errors.length > 0) {
      throw new Error(`Runtime errors during frame capture:\n${errors.join('\n')}`);
    }

    const audioWav = path.join(WORK, 'audio.wav');
    await buildDeterministicAudioWav(audioWav, totalDuration);

    const ff = spawnSync(
      'ffmpeg',
      [
        '-loglevel',
        'error',
        '-y',
        '-framerate',
        String(FPS),
        '-i',
        path.join(FRAMES, '%05d.jpg'),
        '-i',
        audioWav,
        ...NARRATION.flatMap(([file]) => ['-i', path.join(HERE, 'assets', 'voice', file)]),
        '-filter_complex',
        narrationFilter(),
        '-map',
        '0:v',
        '-map',
        '[a]',
        '-c:v',
        'libx264',
        '-pix_fmt',
        'yuv420p',
        '-crf',
        '18',
        '-c:a',
        'aac',
        '-b:a',
        '160k',
        '-t',
        String(totalDuration),
        '-movflags',
        '+faststart',
        OUT_MP4,
      ],
      { stdio: 'inherit' },
    );

    if (ff.status !== 0) {
      throw new Error(`ffmpeg exited with status ${ff.status}`);
    }

    console.log(`Rendered ${OUT_MP4} successfully.`);
  } finally {
    await browser.close();
    server.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
