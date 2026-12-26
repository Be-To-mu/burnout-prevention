// Which button is every fingertip on? node taps.mjs 03 04 ...
import {bundle} from '@remotion/bundler';
import {openBrowser, renderStill, selectComposition} from '@remotion/renderer';
import path from 'node:path';
const browserExecutable = process.env.REMOTION_BROWSER ?? '/opt/pw-browsers/chromium_headless_shell';
const serveUrl = await bundle({entryPoint: path.resolve('src/index.ts')}), envVariables = {TAPCHECK: '1'};
const browsers = await Promise.all([0, 1, 2, 3].map(() => openBrowser('chrome', {browserExecutable})));
const run = async (composition, times, on) => { let n = 0; await Promise.all(browsers.map(async (b) => { while (n < times.length) { const t = times[n++]; await renderStill({composition, serveUrl, envVariables, frame: Math.min(composition.durationInFrames - 1, Math.round(t * composition.fps)), puppeteerInstance: b, browserExecutable, scale: 0.1, logLevel: 'error', onBrowserLog: (l) => on(l.text) }); } })); };
for (const id of process.argv.slice(2)) {
  const composition = await selectComposition({serveUrl, id: 'v' + id, puppeteerInstance: browsers[0], browserExecutable, envVariables}), at = new Set(), hits = new Set();
  await run(composition, Array.from({length: Math.floor(composition.durationInFrames / composition.fps / 2)}, (_, i) => i * 2 + 1), (s) => { const m = s.match(/TAPAT ([\d.]+)/); if (m) at.add(+m[1]); });
  await run(composition, [...at].map((a) => a - 0.025), (s) => { const m = s.match(/TAPHIT (.*)/); if (m) hits.add(m[1]); });
  console.log(`${id}: ${at.size} taps`); [...hits].sort((a, b) => parseFloat(a) - parseFloat(b)).forEach((h) => console.log('  ' + h));
}
await Promise.all(browsers.map((b) => b.close({silent: true})));
