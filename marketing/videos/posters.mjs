// Cover images for the posting kit and upload screens: the last clear moment of the hook.
// node posters.mjs [ids…]  → kit/posters/<name>.jpg (1080×1920), taken from the finished files in out/
import {execFileSync} from 'node:child_process';
import {mkdirSync, readFileSync, readdirSync} from 'node:fs';
const timing = JSON.parse(readFileSync('src/timing.json', 'utf8')), ids = process.argv.slice(2), at = {'1.3': 1.2, '6.1': 2.8, '2.3': 1.75, '6.8': 1.0, '4.1': 0.9, '6.6': 3.8, '7.1': 1.9};
mkdirSync('kit/posters', {recursive: true});
for (const f of readdirSync('out').filter((f) => /^\d.*\.mp4$/.test(f))) {
  const id = f.split('-')[0]; if (ids.length && !ids.includes(id)) continue;
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-ss', String(at[id] ?? timing[id].reveal - 0.42), '-i', 'out/' + f, '-frames:v', '1', '-q:v', '3', `kit/posters/${f.replace('.mp4', '.jpg')}`]);
}
