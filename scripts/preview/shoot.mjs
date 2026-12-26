/* Screenshots of a built scene, so you can look at your own work.

   node scripts/preview/shoot.mjs <out folder> [--shots shots.json] [--size 1080x1350]

   Needs: npm i three@0.187.0 playwright-core   and Chrome or Chromium.
   shots.json is a list: [{ "name": "hero", "t": 2 }, { "name": "close", "at": [x,y,z], "look": [x,y,z], "fov": 40 }, { "name": "solid", "solid": true }]
   "solid" shows only what players collide with.
   With no list it takes the scene's own camera. */
import { createServer } from 'node:http';
import { readFile, writeFile, access } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { dirname, join, extname, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2), dir = resolve(args[0] ?? 'out');
const opt = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const [w, h] = opt('--size', '1080x1350').split('x').map(Number);
const shots = args.includes('--shots') ? JSON.parse(await readFile(opt('--shots'), 'utf8')) : [{ name: 'preview' }];

// both packages are looked up from the folder you run this in
const from = createRequire(pathToFileURL(join(process.cwd(), 'x.js')));
const { chromium } = from('playwright-core');
const three = dirname(dirname(from.resolve('three')));
const types = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json' };
const server = createServer(async (req, res) => {
  const path = new URL(req.url, 'http://x').pathname;
  const file = path === '/' ? join(here, 'viewer.html') : path.startsWith('/three/') ? join(three, path.slice(7)) : join(dir, path);
  try {
    let body = await readFile(file);
    if (path === '/') body = body.toString().replaceAll(/https:\/\/cdn\.jsdelivr\.net\/npm\/three@[\d.]+/g, '/three');
    res.writeHead(200, { 'content-type': types[extname(file)] ?? (path === '/' ? 'text/html' : 'application/octet-stream') }).end(body);
  } catch { res.writeHead(404).end(); }
}).listen(0);

const candidates = [process.env.CHROME, '/usr/bin/google-chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', 'C:/Program Files/Google/Chrome/Application/chrome.exe'];
let executablePath;
for (const c of candidates) if (c) try { await access(c); executablePath = c; break; } catch {}
const browser = await chromium.launch({ executablePath, args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage({ viewport: { width: w, height: h } });
page.on('console', m => { if (['error', 'warning'].includes(m.type()) && !/GPU stall|GL Driver/.test(m.text())) console.log(m.type(), m.text().slice(0, 600)); });
page.on('pageerror', e => console.log('page error', e.message));
await page.goto(`http://localhost:${server.address().port}/?still`);
await page.waitForFunction(() => window.ready, null, { timeout: 120000 });
for (const s of shots) {
  const info = await page.evaluate(o => window.shot(o), { ...s, w: s.w ?? w, h: s.h ?? h });
  await page.setViewportSize({ width: s.w ?? w, height: s.h ?? h });
  const png = await page.evaluate(o => { window.shot(o); return document.querySelector('canvas').toDataURL('image/png'); }, { ...s, w: s.w ?? w, h: s.h ?? h });
  await writeFile(join(dir, `${s.name}.png`), Buffer.from(png.split(',')[1], 'base64'));
  console.log(`${s.name}.png`, JSON.stringify(info));
}
await browser.close(); server.close();
