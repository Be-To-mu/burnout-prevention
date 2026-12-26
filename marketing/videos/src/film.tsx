import React, {useContext} from 'react';
import {C, Fill, DISPLAY, TmCtx, clamp, curly, ease, go, lerp, useVid} from './lib';
import {Shot} from './app';

/** The spoken line on screen, one caption at a time, word by word. */
export const Caps: React.FC<{hi?: string[]; color?: string | ((t: number) => string); mark?: string | ((t: number) => string); size?: number; y?: number; skip?: number[]; big?: number[]}> = ({hi = [], color = C.ink, mark = C.olive, size = 80, y = 232, skip = [], big = []}) => {
  const {t, tm} = useVid(), ls = tm.lines, first = ls.findIndex((l) => !l.hook);
  let i = -1; for (let j = first; j < ls.length; j++) if (t >= ls[j].words[0][1] - 0.1) i = j;
  if (i < 0 || skip.includes(i)) return null;
  const l = ls[i], nextAt = ls[i + 1]?.words[0][1] ?? 1e9, end = l.words[l.words.length - 1][2], quiet = nextAt - end > 0.95 ? end + 0.75 : nextAt - 0.24, o = go(t, quiet, 0.14, ease.lin), long = l.words.map((w) => w[0]).join(' ').length > 50, S = size * (big.includes(i) ? 1.42 : long ? 0.92 : 1);
  const cl = typeof color === 'function' ? color(t) : color, mk = typeof mark === 'function' ? mark(t) : mark, norm = (s: string) => s.toLowerCase().replace(/[^a-z0-9'-]/g, '').replace(/^'|'$/g, '');
  return (
    <div style={{position: 'absolute', zIndex: 30, left: 80, top: y, width: 920, fontFamily: DISPLAY, fontWeight: 520, fontSize: S, lineHeight: 1.04, letterSpacing: '-0.022em', color: cl, opacity: 1 - o, transform: `translateY(${-18 * o}px)`, textWrap: 'balance'} as React.CSSProperties}>
      {l.words.map(([w, a, b], j) => { const k = go(t, a - 0.08, 0.24), m = hi.includes(norm(w)) ? go(t, a, Math.max(0.2, b - a), ease.inOut) : 0; return (
        <React.Fragment key={j}><span style={{display: 'inline-block', position: 'relative', opacity: k, transform: `translateY(${(1 - k) * S * 0.36}px)`}}>
          {m > 0 && <span style={{position: 'absolute', left: -S * 0.07, right: -S * 0.07, top: '16%', bottom: '4%', background: mk, borderRadius: S * 0.1, transform: `scaleX(${m})`, transformOrigin: 'left'}} />}<span style={{position: 'relative'}}>{curly(w)}</span></span>{' '}</React.Fragment>); })}
    </div>
  );
};
/** Everything the camera films. It fades out under the caption, so close-ups never collide with the words. */
export const Stage: React.FC<React.PropsWithChildren<{top?: number; o?: number}>> = ({top = 438, o = 1, children}) => <Fill s={{maskImage: `linear-gradient(transparent ${top}px, #000 ${top + 56}px)`, opacity: o}}>{children}</Fill>;
/** Camera spot that shows the phone from its top edge, just under the caption. */
export const wide = (t: number, z = 2.02, d?: number): Shot => ({t, y: (1010 - 478) / z - 12, z, d});
/** Children see the clock start at `from`. Lets one scene be dropped anywhere in a longer film. */
export const Local: React.FC<React.PropsWithChildren<{from: number}>> = ({from, children}) => { const v = useContext(TmCtx); return <TmCtx.Provider value={{...v, by: v.by + from}}>{children}</TmCtx.Provider>; };
/** A soft change of background between two moments. */
export const tint = (t: number, stops: [number, string][], mix: (a: string, b: string, k: number) => string, d = 0.5) => { let c = stops[0][1]; for (let i = 1; i < stops.length; i++) { const k = go(t, stops[i][0], d, ease.inOut); if (k > 0) c = k >= 1 ? stops[i][1] : mix(stops[i - 1][1], stops[i][1], k); } return c; };
export {clamp, lerp};
