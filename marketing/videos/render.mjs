// Render finished MP4s: node render.mjs [ids…]   (no ids = all, in posting order)
// Picture and sound come from Remotion; ffmpeg then sets the loudness phones expect (-14 LUFS, -1.5 dBTP).
import {bundle} from '@remotion/bundler';
import {openBrowser, renderMedia, selectComposition} from '@remotion/renderer';
import {spawnSync, execFileSync} from 'node:child_process';
import {mkdirSync, readFileSync, rmSync, statSync} from 'node:fs';
import path from 'node:path';

const scripts = JSON.parse(readFileSync('scripts.json', 'utf8'));
const ids = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(scripts).filter((k) => k !== '_doc').sort();
const browserExecutable = process.env.REMOTION_BROWSER ?? (process.platform === 'linux' ? '/opt/pw-browsers/chromium_headless_shell' : undefined);
const LUFS = -14, PEAK = -1.5;
mkdirSync('out', {recursive: true});

const serveUrl = await bundle({entryPoint: path.resolve('src/index.ts')});
const browser = await openBrowser('chrome', {browserExecutable});
// DRAFT=1: small, silent, 10 frames a second, to check movement in seconds instead of minutes.
const draft = process.env.DRAFT;
for (const id of ids) {
  const t0 = Date.now(), slug = scripts[id].name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
  const raw = `out/.${id}.raw.mp4`, out = `out/${id}-${slug}.mp4`;
  const composition = await selectComposition({serveUrl, id: 'v' + id, puppeteerInstance: browser, browserExecutable});
  if (draft) { await renderMedia({composition, serveUrl, outputLocation: `out/draft-${id}.mp4`, codec: 'h264', scale: 0.25, everyNthFrame: 6, muted: true, concurrency: Number(process.env.CONCURRENCY ?? 4), puppeteerInstance: browser, browserExecutable, logLevel: 'error'}); console.log(`out/draft-${id}.mp4`); continue; }
  await renderMedia({composition, serveUrl, outputLocation: raw, codec: 'h264', crf: 16, pixelFormat: 'yuv420p', colorSpace: 'bt709', imageFormat: 'jpeg', jpegQuality: 95, audioCodec: 'aac', audioBitrate: '320k', sampleRate: 48000, x264Preset: 'medium', concurrency: Number(process.env.CONCURRENCY ?? 4), puppeteerInstance: browser, browserExecutable, logLevel: 'error'});
  const probe = spawnSync('ffmpeg', ['-hide_banner', '-i', raw, '-af', `loudnorm=I=${LUFS}:TP=${PEAK}:LRA=11:print_format=json`, '-f', 'null', '-'], {encoding: 'utf8'}).stderr;
  const m = JSON.parse(probe.slice(probe.lastIndexOf('{'), probe.lastIndexOf('}') + 1));
  // One fixed gain keeps the mix's own dynamics; the limiter only catches the odd peak.
  const gain = LUFS - Number(m.input_i);
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', raw, '-c:v', 'copy', '-af', `volume=${gain.toFixed(2)}dB,aresample=192000,alimiter=level=0:limit=${(10 ** ((PEAK - 0.5) / 20)).toFixed(4)}:attack=3:release=60,aresample=48000`, '-c:a', 'aac', '-b:a', '256k', '-movflags', '+faststart', out]);
  rmSync(raw);
  console.log(`${out}  ${(composition.durationInFrames / composition.fps).toFixed(1)}s  ${(statSync(out).size / 1e6).toFixed(1)}MB  gain ${gain.toFixed(1)}dB  took ${((Date.now() - t0) / 1000).toFixed(0)}s`);
}
await browser.close({silent: true});
