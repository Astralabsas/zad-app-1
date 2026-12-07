// يصوّر صفحة الحلقة فريم فريم. node render.mjs eg|sa full|stills
import {createServer} from 'node:http';
import {readFile, mkdir} from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium} from 'playwright-core';

const here = path.dirname(fileURLToPath(import.meta.url));
const modules = path.join(here, 'node_modules');
const [d, mode] = process.argv.slice(2);
const types = {'.js': 'text/javascript', '.html': 'text/html', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.ttf': 'font/ttf'};
const server = createServer(async (req, res) => {
  try {
    const url = decodeURIComponent(req.url.split('?')[0]);
    const file = url.startsWith('/lib/') ? path.join(modules, path.normalize(url.slice(4))) : path.join(here, path.normalize(url));
    res.setHeader('content-type', types[path.extname(file)] || 'application/octet-stream');
    res.end(await readFile(file));
  } catch {
    res.statusCode = 404;
    res.end();
  }
});
await new Promise(ok => server.listen(0, '127.0.0.1', ok));
const browser = await chromium.launch({args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist']});
const page = await browser.newPage({viewport: {width: 1080, height: 1920}});
let broken = null;
page.on('pageerror', e => (broken = e.message));
await page.goto(`http://127.0.0.1:${server.address().port}/index.html?d=${d}`);
await page.waitForFunction(() => window.ready, null, {timeout: 120000}).catch(e => {
  throw new Error(broken || e.message);
});
const timeline = JSON.parse(await readFile(path.join(here, 'work', `timeline-${d}.json`)));
const out = path.join(here, 'work', `frames-${d}`);
await mkdir(out, {recursive: true});
const shot = async (t, name) => {
  await page.evaluate(t => window.frame(t), t);
  await page.screenshot({path: path.join(out, name), type: 'jpeg', quality: 90});
};
if (mode === 'stills') {
  for (const [i, s] of timeline.segments.entries()) await shot(s.start + s.dur * 0.7, `still-${String(i).padStart(2, '0')}.jpg`);
} else {
  const n = Math.floor(timeline.total * timeline.fps);
  for (let i = 0; i < n; i++) {
    await shot(i / timeline.fps, `${String(i).padStart(5, '0')}.jpg`);
    if (i % 100 === 0) console.log(`frame ${i}/${n}`);
  }
}
if (broken) throw new Error(broken);
await browser.close();
server.close();
