// Renders the Gryff map tiles with MapLibre GL JS in headless Chrome.
//
//   node render.mjs <work dir> [theme,theme] [zoom,zoom]
//
// <work dir>/npm holds `npm i maplibre-gl puppeteer-core sharp`; vector tiles and fonts are cached in
// <work dir>/cache; PNG tiles land in <work dir>/out/<theme>/. encode.mjs turns them into WebP and
// sheet.py makes a picture to check them. The whole map pack, in order:
//   fetch_osm.sh, rhine.py, render.mjs, encode.mjs, sheet.py   the tiles
//   fetch_osm.sh, streets.py                                   assets/map/basel.bin
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const work = path.resolve(process.argv[2]);
const wantThemes = (process.argv[3] ?? 'light,dark').split(',');
const wantZooms = (process.argv[4] ?? '12,13,14,15,16').split(',').map(Number);
const chrome = process.env.CHROME ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const require = createRequire(path.join(work, 'npm', 'package.json'));
const puppeteer = (await import(pathToFileURL(require.resolve('puppeteer-core')).href)).default;

const box = { west: 7.545, south: 47.528, east: 7.640, north: 47.592 };
const ratio = 3;

const agent = { 'User-Agent': 'map-build-script/1.0' };
const upstream = 'https://tiles.openfreemap.org';
const vector = (await (await fetch(`${upstream}/planet`, { headers: agent })).json()).tiles[0];

// Polite proxy: every file is fetched once, at most four at a time.
let busy = 0;
const waiting = [];
async function slot(run) {
  if (busy >= 4) await new Promise((go) => waiting.push(go));
  busy++;
  try { return await run(); } finally { busy--; waiting.shift()?.(); }
}
const inFlight = new Map();
function cached(key, url) {
  const file = path.join(work, 'cache', key);
  if (fs.existsSync(file)) return Promise.resolve(fs.readFileSync(file));
  if (!inFlight.has(file)) {
    inFlight.set(file, slot(async () => {
      const res = await fetch(url, { headers: agent });
      if (!res.ok && res.status !== 204) throw new Error(`${res.status} ${url}`);
      const body = Buffer.from(await res.arrayBuffer());
      fs.mkdirSync(path.dirname(file), { recursive: true });
      fs.writeFileSync(file, body);
      return body;
    }));
  }
  return inFlight.get(file);
}

const types = { '.html': 'text/html', '.mjs': 'text/javascript', '.js': 'text/javascript' };
const server = http.createServer(async (req, res) => {
  try {
    const p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    let m;
    if (req.method === 'POST' && (m = p.match(/^\/save\/(light|dark)\/(\d+_\d+_\d+\.png)$/))) {
      const dir = path.join(work, 'out', m[1]);
      fs.mkdirSync(dir, { recursive: true });
      req.pipe(fs.createWriteStream(path.join(dir, m[2]))).on('finish', () => res.end('ok'));
      return;
    }
    if ((m = p.match(/^\/planet\/(\d+)\/(\d+)\/(\d+)\.pbf$/))) {
      const [, z, x, y] = m;
      return res.end(await cached(`planet/${z}_${x}_${y}.pbf`, vector.replace('{z}', z).replace('{x}', x).replace('{y}', y)));
    }
    if ((m = p.match(/^\/fonts\/([\w ]+)\/(\d+-\d+)\.pbf$/))) {
      return res.end(await cached(`fonts/${m[1]}_${m[2]}.pbf`, `${upstream}/fonts/${encodeURIComponent(m[1])}/${m[2]}.pbf`));
    }
    if (p === '/favicon.ico') { res.statusCode = 204; return res.end(); }
    const file = p.startsWith('/npm/maplibre-gl/dist/')
      ? path.join(work, 'npm/node_modules', p.slice(5))
      : path.join(here, path.basename(p));
    res.setHeader('Content-Type', types[path.extname(file)] ?? 'application/octet-stream');
    res.end(fs.readFileSync(file));
  } catch (e) {
    console.error(String(e));
    res.statusCode = 404;
    res.end();
  }
});
await new Promise((ok) => server.listen(0, '127.0.0.1', ok));

const browser = await puppeteer.launch({ executablePath: chrome, headless: true, protocolTimeout: 900000,
  args: ['--use-angle=d3d11', '--ignore-gpu-blocklist', '--enable-gpu'] });
const page = await browser.newPage();
page.on('console', (m) => ['error', 'warn'].includes(m.type()) && console.log('page:', m.text()));
page.on('pageerror', (e) => console.log('page error:', e));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction('window.ready');

const yOf = (lat, n) => (1 - Math.asinh(Math.tan(lat * Math.PI / 180)) / Math.PI) / 2 * n;
try {
  for (const theme of wantThemes) for (const z of wantZooms) {
    const n = 2 ** z;
    // One tile around the box; two at zoom 12 and 13, where a tall phone sees further than that.
    const pad = z <= 13 ? 2 : 1;
    const area = {
      x0: Math.floor((box.west + 180) / 360 * n) - pad, x1: Math.floor((box.east + 180) / 360 * n) + pad,
      y0: Math.floor(yOf(box.north, n)) - pad, y1: Math.floor(yOf(box.south, n)) + pad,
    };
    const t = Date.now();
    const r = await page.evaluate((a) => window.renderLevel(a), { theme, z, ratio, ...area });
    console.log(theme, z, JSON.stringify(area), JSON.stringify(r), `${Date.now() - t} ms`);
  }
} finally {
  await browser.close();
  server.close();
}
