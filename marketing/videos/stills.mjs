// Contact sheet for checking: node stills.mjs <out.png> 6.1@0,1.2,3.9 1.1@0,2 ...
import {bundle} from '@remotion/bundler';
import {openBrowser, renderStill, selectComposition} from '@remotion/renderer';
import {execFileSync} from 'node:child_process';
import {mkdtempSync} from 'node:fs';
import {tmpdir} from 'node:os';
import path from 'node:path';
const browserExecutable = process.env.REMOTION_BROWSER ?? '/opt/pw-browsers/chromium_headless_shell';
const [out, ...specs] = process.argv.slice(2), dir = mkdtempSync(path.join(tmpdir(), 'st-'));
const serveUrl = await bundle({entryPoint: path.resolve('src/index.ts')});
const jobs = [];
for (const s of specs) { const [id, ts] = s.split('@'); for (const t of ts.split(',')) jobs.push([id, +t]); }
const comps = {};
const browsers = await Promise.all([0, 1, 2, 3].map(() => openBrowser('chrome', {browserExecutable})));
for (const id of new Set(jobs.map((j) => j[0]))) comps[id] = await selectComposition({serveUrl, id: 'v' + id.replace('.', '-'), puppeteerInstance: browsers[0], browserExecutable});
const files = jobs.map((_, i) => path.join(dir, String(i).padStart(3, '0') + '.png'));
let next = 0;
await Promise.all(browsers.map(async (b) => { while (next < jobs.length) { const i = next++, [id, t] = jobs[i], c = comps[id]; await renderStill({composition: c, serveUrl, output: files[i], frame: Math.min(c.durationInFrames - 1, Math.round(t * c.fps)), puppeteerInstance: b, browserExecutable, scale: Number(process.env.SCALE ?? 0.35), logLevel: 'error'}); } }));
await Promise.all(browsers.map((b) => b.close({silent: true})));
const cols = Math.min(Number(process.env.COLS ?? 6), files.length), rows = Math.ceil(files.length / cols);
execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', '1', '-i', path.join(dir, '%03d.png'), '-vf', `tile=${cols}x${rows}:padding=8:color=0x888888`, '-frames:v', '1', out]);
console.log(out, files.length, 'frames');
