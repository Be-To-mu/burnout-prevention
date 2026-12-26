// Check finished files: node verify.mjs [files…]  → size, fps, length, loudness, peak, black/frozen spots.
import {execFile, execFileSync} from 'node:child_process';
import {readdirSync} from 'node:fs';
import {promisify} from 'node:util';
const run = promisify(execFile), files = process.argv.slice(2).length ? process.argv.slice(2) : readdirSync('out').filter((f) => f.endsWith('.mp4') && f[0] !== '.').sort().map((f) => 'out/' + f);
let bad = 0;
const check = async (f) => {
  const p = JSON.parse(execFileSync('ffprobe', ['-v', 'error', '-show_streams', '-show_format', '-of', 'json', f], {encoding: 'utf8'})), v = p.streams.find((s) => s.codec_type === 'video'), a = p.streams.find((s) => s.codec_type === 'audio');
  const {stderr} = await run('ffmpeg', ['-hide_banner', '-nostats', '-i', f, '-vf', 'scale=270:-2,freezedetect=n=0.0003:d=1.8', '-af', 'ebur128=peak=true', '-f', 'null', '-'], {maxBuffer: 1e8});
  const I = +stderr.match(/Integrated loudness:\s+I:\s+(-?[\d.]+)/)[1], TP = +stderr.match(/True peak:\s+Peak:\s+(-?[\d.]+)/)[1], fr = [...stderr.matchAll(/freeze_start: ([\d.]+)/g)].map((m) => +(+m[1]).toFixed(1)), dur = +p.format.duration;
  const ok = v.width === 1080 && v.height === 1920 && v.pix_fmt === 'yuv420p' && a && Math.abs(I + 14) < 1.2 && TP <= -0.9 && dur >= 18 && dur <= 40;
  if (!ok) bad++;
  return `${ok ? 'ok ' : 'BAD'} ${f.padEnd(42)} ${v.width}x${v.height} ${eval(v.r_frame_rate)}fps ${v.codec_name}/${a?.codec_name} ${dur.toFixed(1)}s ${(p.format.size / 1e6).toFixed(1)}MB ${I} LUFS ${TP} dBTP${fr.length ? '  still from ' + fr.join(', ') : ''}`;
};
const lines = []; let n = 0;
await Promise.all([0, 1, 2, 3].map(async () => { while (n < files.length) { const i = n++; lines[i] = await check(files[i]); } }));
console.log(lines.join('\n')); if (bad) { console.log(bad + ' file(s) need a look'); process.exit(1); }
