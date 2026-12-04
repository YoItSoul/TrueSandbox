// Joins the frames of a moving picture into one animated WebP that loops, with the site's own
// sharp (site/node_modules). The engine repository's tools/docs_screenshots.sh runs it for an
// example whose picture.json has a "clip".
//
//   node tools/join_clip.mjs <folder of frames, NNNN.png> <picture.webp> <the example's picture.json>

import { createRequire } from 'node:module';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const require = createRequire(new URL('../site/package.json', import.meta.url));
const sharp = require('sharp');

const QUALITY = 70;

const [folder, picture, settings] = process.argv.slice(2);
if (!folder || !picture || !settings) {
	console.error("Usage: node tools/join_clip.mjs <folder of frames> <picture.webp> <the example's picture.json>");
	process.exit(2);
}
const fps = Number(JSON.parse(readFileSync(settings, 'utf8')).clip?.fps ?? 12);
const frames = readdirSync(folder)
	.filter((name) => name.endsWith('.png'))
	.sort()
	.map((name) => join(folder, name));
if (frames.length === 0) {
	console.error(`There are no frames in ${folder}.`);
	process.exit(1);
}
const delay = Math.round(1000 / fps);
await sharp(frames, { join: { animated: true } })
	.webp({ loop: 0, delay: frames.map(() => delay), quality: QUALITY, effort: 6 })
	.toFile(picture);
