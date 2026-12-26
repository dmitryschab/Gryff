// Turns the PNG tiles of render.mjs into WebP:  node encode.mjs <work dir> <assets/map>
//
// Lossy WebP can tint a flat colour a little, and differently from tile to tile, which shows as a seam
// in a long street. So every tile starts at the given quality and goes up until its flat colours hold.
// Needs `npm i sharp` in <work dir>/npm.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const [work, out] = process.argv.slice(2).map((p) => path.resolve(p));
const sharp = createRequire(path.join(work, 'npm', 'package.json'))('sharp');

// quality to start with, and how far the average of a flat colour may move (of 255). A small tint
// cannot be seen on the light map, on the dark one it can. Both together must stay under 28 MB.
const themes = { light: { from: 76, limit: 5 }, dark: { from: 74, limit: 2.8 } };
const most = 95;

async function encode(src, dst, { from, limit }) {
  const png = sharp(src).removeAlpha();
  const raw = await png.clone().raw().toBuffer();
  const pixels = raw.length / 3;
  const code = (i) => (raw[i] << 16) | (raw[i + 1] << 8) | raw[i + 2];
  const seen = new Map();
  for (let i = 0; i < raw.length; i += 3) seen.set(code(i), (seen.get(code(i)) ?? 0) + 1);
  const flat = new Map([...seen].filter(([, n]) => n > pixels * 0.008).map(([c]) => [c, [0, 0, 0, 0]]));

  for (let quality = from; ; quality += 3) {
    const webp = await png.clone().webp({ quality, effort: 6, preset: 'icon', smartSubsample: true }).toBuffer();
    const now = await sharp(webp).removeAlpha().raw().toBuffer();
    for (const t of flat.values()) t.fill(0);
    for (let i = 0; i < raw.length; i += 3) {
      const t = flat.get(code(i));
      if (!t) continue;
      for (let c = 0; c < 3; c++) t[c] += now[i + c] - raw[i + c];
      t[3]++;
    }
    const moved = Math.max(0, ...[...flat.values()].flatMap((t) => t.slice(0, 3).map((s) => Math.abs(s / t[3]))));
    if (moved <= limit || quality + 3 > most) {
      fs.writeFileSync(dst, webp);
      return { size: webp.length, quality, moved };
    }
  }
}

let total = 0;
for (const [theme, how] of Object.entries(themes)) {
  const src = path.join(work, 'out', theme), dst = path.join(out, theme);
  fs.mkdirSync(dst, { recursive: true });
  const queue = fs.readdirSync(src).filter((f) => f.endsWith('.png')), done = [];
  await Promise.all(Array.from({ length: 10 }, async () => {
    for (let f; (f = queue.pop());) done.push(await encode(path.join(src, f), path.join(dst, f.replace('.png', '.webp')), how));
  }));
  const size = done.reduce((s, d) => s + d.size, 0);
  total += size;
  console.log(`${theme}: ${done.length} tiles, ${(size / 1e6).toFixed(2)} MB, mean quality`
    + ` ${(done.reduce((s, d) => s + d.quality, 0) / done.length).toFixed(1)}, largest colour shift ${Math.max(...done.map((d) => d.moved)).toFixed(1)}`);
}
console.log(`together ${(total / 1e6).toFixed(2)} MB`);
