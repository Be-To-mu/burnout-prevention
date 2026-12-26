import React from 'react';
import {ArrowDown, ArrowRight, ArrowUpRight, CalendarBlank, CaretRight, CheckCircle, ClockCounterClockwise, Drop, GearSix, Heart, Heartbeat, Leaf, Moon, MoonStars, Plus, SunHorizon, User, UserCircle, Users, X} from '@phosphor-icons/react';
import {Img, staticFile} from 'remotion';
import data from './app-data.json';
import {ActIcon, ActId, CATALOG} from './glyph';
import {C, SANS, APPSERIF, clamp, go, lerp, mix, useVid} from './lib';
import {Stones} from './brand';

/**
 * The app's screens, rebuilt view by view from App/Views/*.swift in iOS points (iPhone 18 Pro, 402 × 874).
 * Copy, order, spacing, type sizes and colours follow the SwiftUI code. Everything they show comes from
 * app-data.json, which the app's own BurnoutCore calculated from an invented calendar (see appdata/).
 */
export const W = 402, H = 874;
export const D = data;
export type Peak = {t: number; text: string};
export type Row = {title: string; a: string; b: string; new?: boolean};
const num: React.CSSProperties = {fontVariantNumeric: 'tabular-nums'};
export const T: React.FC<React.PropsWithChildren<{size: number; w?: number; c?: string; s?: React.CSSProperties}>> = ({size, w = 400, c, s, children}) => <div style={{fontSize: size, fontWeight: w, color: c, lineHeight: size >= 20 ? 1.2 : 1.29, letterSpacing: size >= 20 ? '-0.02em' : '-0.012em', ...s}}>{children}</div>;
export const Serif: React.FC<React.PropsWithChildren<{size: number; w?: number; c?: string; s?: React.CSSProperties}>> = ({size, w = 500, c = C.ink, s, children}) => <div style={{fontFamily: APPSERIF, fontWeight: w, fontSize: size, letterSpacing: '-0.025em', lineHeight: 1.16, color: c, fontVariationSettings: `'opsz' ${Math.min(60, size * 1.2)}`, ...s}}>{children}</div>;
export const Card: React.FC<React.PropsWithChildren<{s?: React.CSSProperties; r?: number; gap?: number; pad?: number}>> = ({s, r = 22, gap = 12, pad = 17, children}) => <div style={{background: C.card, boxShadow: `inset 0 0 0 0.7px ${C.line}`, borderRadius: r, padding: pad, display: 'flex', flexDirection: 'column', gap, ...s}}>{children}</div>;
export const Pill: React.FC<{label: React.ReactNode; quiet?: boolean; press?: number; s?: React.CSSProperties}> = ({label, quiet, press = 0, s}) => (
  <div style={{alignSelf: 'flex-start', display: 'inline-flex', alignItems: 'center', minHeight: 44, padding: '0 16px', borderRadius: 22, background: quiet ? C.pale : C.moss, color: quiet ? C.moss : C.platinum, fontWeight: 600, fontSize: 15, letterSpacing: '-0.012em', transform: `scale(${1 - 0.05 * press})`, filter: press ? `brightness(${1 + press * (quiet ? -0.1 : 0.4)})` : undefined, whiteSpace: 'nowrap', ...s}}>{label}</div>
);
const Rule: React.FC<{l?: number}> = ({l = 0}) => <div style={{height: 0.7, background: C.line, marginLeft: l}} />;
export const Section: React.FC<{text: string; right?: React.ReactNode; s?: React.CSSProperties}> = ({text, right, s}) => <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', ...s}}><Serif size={24}>{text}</Serif>{right}</div>;
export const Page: React.FC<{text: string}> = ({text}) => <Serif size={38} s={{letterSpacing: '-0.03em', lineHeight: 1.18}}>{text}</Serif>;
const Badge: React.FC = () => <T size={12} w={500} c={C.calm} s={{display: 'flex', alignItems: 'center', gap: 5}}><i style={{width: 5, height: 5, borderRadius: 5, background: C.calm}} />Apple Health</T>;

// ---------- device ----------
const Bar: React.FC<{dark?: boolean; time: string}> = ({dark, time}) => {
  const c = dark ? '#fff' : C.ink;
  return (
    <div style={{position: 'absolute', left: 0, right: 0, top: 0, height: 54, color: c, fontWeight: 600, fontSize: 17, zIndex: 30, fontFamily: SANS}}>
      <div style={{position: 'absolute', left: 51, top: 21, ...num}}>{time}</div>
      <svg style={{position: 'absolute', right: 34, top: 25}} width={68} height={14} viewBox="0 0 68 14" fill={c}>
        {[0, 1, 2, 3].map((i) => <rect key={i} x={i * 4.7} y={9 - i * 2.8} width={3} height={4 + i * 2.8} rx={1} />)}
        <path d="M29 3.2c2.9 0 5.5 1.1 7.4 3l1.3-1.4A12.4 12.4 0 0 0 29 1.2c-3.4 0-6.4 1.3-8.700 3.600l1.300 1.400a10.500 10.500 0 0 1 7.400-3zM29 7.400c1.700 0 3.200.700 4.400 1.700l1.300-1.400a8.400 8.400 0 0 0-11.400 0l1.300 1.400A6.500 6.500 0 0 1 29 7.400zM29 13l2.600-2.700a3.700 3.700 0 0 0-5.200 0z" />
        <rect x={43} y={1} width={21} height={11.500} rx={3.500} fill="none" stroke={c} opacity={0.4} /><rect x={44.700} y={2.700} width={15} height={8} rx={2} /><rect x={65} y={5} width={1.600} height={4} rx={0.800} opacity={0.5} />
      </svg>
    </div>
  );
};
/** A camera move: at `t`, point (x, y) of the screen sits at the middle of the picture area, z video pixels per point. */
export type Shot = {t: number; x?: number; y: number; z: number; /** seconds the move takes, ending at t */ d?: number; r?: number};
const smooth = (k: number) => k * k * k * (k * (6 * k - 15) + 10);
export const camAt = (t: number, shots: Shot[]) => {
  let c = {...shots[0], x: shots[0].x ?? W / 2, r: shots[0].r ?? 0};
  for (const s of shots.slice(1)) { const d = s.d ?? 0.9, k = smooth(clamp((t - s.t + d) / d)); c = {...c, x: lerp(c.x, s.x ?? W / 2, k), y: lerp(c.y, s.y, k), z: lerp(c.z, s.z, k), r: lerp(c.r, s.r ?? 0, k)}; }
  return c;
};
/** The phone, filmed. cx, cy: where on the video the camera point lands. */
export const Device: React.FC<React.PropsWithChildren<{shots: Shot[]; cy?: number; cx?: number; dark?: boolean; time?: string; bg?: string; o?: number; dy?: number; dx?: number; over?: React.ReactNode; bar?: boolean; screen?: React.CSSProperties; tilt?: number}>> = ({shots, cy = 1130, cx = 540, dark, time = '17:40', bg = C.platinum, o = 1, dy = 0, dx = 0, over, bar = true, screen, tilt = 0, children}) => {
  const {t} = useVid(), c = camAt(t, shots);
  return (
    <div style={{position: 'absolute', left: 0, top: 0, width: W, height: H, opacity: o, transformOrigin: '0 0', transform: `translate(${cx - c.x * c.z + dx}px, ${cy - c.y * c.z + dy}px) scale(${c.z}) rotate(${c.r + tilt}deg)`}}>
      {[[-14.5, 168, 32], [-14.5, 226, 60], [-14.5, 298, 60]].map(([x, y, h], i) => <div key={i} style={{position: 'absolute', left: x, top: y, width: 4, height: h, background: '#3b3e34', borderRadius: 2}} />)}
      <div style={{position: 'absolute', right: -14.5, top: 250, width: 4, height: 96, background: '#3b3e34', borderRadius: 2}} />
      <div style={{position: 'absolute', inset: -12, borderRadius: 72, background: 'linear-gradient(135deg,#5b5f52,#23261d 22%,#16180f 78%,#4a4e42)', boxShadow: '0 30px 60px rgba(34,37,28,.24), 0 8px 18px rgba(34,37,28,.16)'}} />
      <div style={{position: 'absolute', inset: -9, borderRadius: 69, background: '#0c0d09'}} />
      <div style={{position: 'absolute', inset: 0, borderRadius: 60, overflow: 'hidden', background: bg, fontFamily: SANS, color: C.ink, ...screen}}>
        {children}
        {bar && <Bar dark={dark} time={time} />}
        <div style={{position: 'absolute', left: W / 2 - 62, top: 14, width: 124, height: 37, borderRadius: 20, background: '#0c0d09', zIndex: 31}} />
        <div style={{position: 'absolute', left: W / 2 - 70, bottom: 8, width: 140, height: 5, borderRadius: 3, background: dark ? 'rgba(255,255,255,.75)' : C.ink, zIndex: 31}} />
        {over}
      </div>
    </div>
  );
};
/** The three tabs of BurnoutApp.swift. */
export const Tabs: React.FC<{on: 0 | 1 | 2; press?: number; badge?: number}> = ({on, press = 0, badge = 3}) => (
  <div style={{position: 'absolute', left: (W - 292) / 2, bottom: 25, width: 292, height: 62, borderRadius: 31, background: 'rgba(253,253,248,.86)', backdropFilter: 'blur(14px)', boxShadow: '0 6px 22px rgba(34,37,28,.14), inset 0 0 0 0.7px rgba(255,255,255,.9), 0 0 0 0.500px rgba(34,37,28,.06)', display: 'flex', padding: 4, boxSizing: 'border-box', zIndex: 20}}>
    {([['Doula', SunHorizon], ['Relax', Leaf], ['Profile', UserCircle]] as const).map(([l, I], i) => (
      <div key={l} style={{flex: 1, borderRadius: 27, background: i === on ? 'rgba(55,71,41,.09)' : undefined, color: i === on ? C.moss : C.ink, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 1, position: 'relative', transform: i === on ? `scale(${1 - 0.06 * press})` : undefined}}>
        <I size={25} weight={i === on ? 'fill' : 'regular'} /><span style={{fontSize: 10, fontWeight: 600}}>{l}</span>
        {i === 2 && badge > 0 && <span style={{position: 'absolute', left: 51, top: 3, minWidth: 17, height: 17, borderRadius: 9, background: '#E5483B', color: '#fff', fontSize: 11.500, fontWeight: 600, display: 'grid', placeItems: 'center'}}>{badge}</span>}
      </div>
    ))}
  </div>
);
/** A tab page: scrolls under the status bar and fades out behind the tabs, as tabScrollBackground() does. */
export const Scroll: React.FC<React.PropsWithChildren<{y?: number; tab?: 0 | 1 | 2; top?: number; press?: number; badge?: number}>> = ({y = 0, tab, top = 73, press, badge, children}) => (
  <div style={{position: 'absolute', inset: 0}}>
    <div style={{position: 'absolute', left: 0, right: 0, top: top - y, padding: '0 20px'}}>{children}</div>
    <div style={{position: 'absolute', left: 0, right: 0, top: 0, height: 62, background: `linear-gradient(${C.platinum} 84%, rgba(249,248,242,0))`, opacity: clamp(y / 12)}} />
    {tab !== undefined && <><div style={{position: 'absolute', left: 0, right: 0, bottom: 0, height: 96, background: `linear-gradient(rgba(249,248,242,0), ${C.platinum} 60%)`}} /><Tabs on={tab} press={press} badge={badge} /></>}
  </div>
);
/** 0→1→0 around a tap. */
export const pressAt = (t: number, at: number) => (t < at - 0.09 ? 0 : t < at ? (t - at + 0.09) / 0.09 : clamp(1 - (t - at) / 0.16));
/** A fingertip, in screen points. */
export const Tap: React.FC<{at: number; x: number; y: number; /** Label of the button, for the check in taps.mjs */ on?: string; from?: [number, number]; dark?: boolean; drag?: [number, number, number]}> = ({at, x, y, on, from = [70, 150], dark, drag}) => {
  const {t} = useVid(), hold = drag ? drag[2] : 0, ref = React.useRef<HTMLDivElement>(null), check = (globalThis as unknown as {process?: {env: Record<string, string | undefined>}}).process?.env.TAPCHECK;
  // taps.mjs asks every fingertip what it is touching.
  React.useLayoutEffect(() => {
    if (!check) return;
    if (!ref.current) return void console.log(`TAPAT ${at.toFixed(3)}`);
    if (Math.abs(t - at + 0.025) >= 0.012) return void console.log(`TAPAT ${at.toFixed(3)}`);
    const box = ref.current.getBoundingClientRect(), z = box.width / (40 * (1.12 - 0.26 * pressAt(t, at))), cx = box.left + box.width / 2, cy = box.top + box.height / 2;
    const solid = [...document.querySelectorAll('div')].filter((e) => !e.contains(ref.current) && !ref.current!.parentElement!.contains(e) && e.textContent && getComputedStyle(e).backgroundColor !== 'rgba(0, 0, 0, 0)').map((e) => ({text: e.textContent!, r: e.getBoundingClientRect()}));
    const under = solid.filter(({r}) => r.left < cx && r.right > cx && r.top < cy && r.bottom > cy).pop(), want = on ? solid.filter(({text}) => text.startsWith(on)).sort((p, q) => p.text.length - q.text.length)[0] : under;
    const mid = want && `${Math.round(x + (want.r.left + want.r.width / 2 - cx) / z)}, ${Math.round(y + (want.r.top + want.r.height / 2 - cy) / z)}`;
    console.log(`TAPHIT ${at.toFixed(2)} s: ${under && want && under.text === want.text ? 'ok  ' : 'MISS'} finger ${Math.round(x)}, ${Math.round(y)} on “${under?.text.slice(0, 30)}”${on ? `, wants “${on}” with its centre at ${mid ?? 'nowhere'}` : ''}`);
  });
  if (t < at - 0.62 || t > at + 0.5 + hold) return null;
  const k = go(t, at - 0.6, 0.5), p = drag ? clamp((t - at + 0.09) / 0.09) * (1 - go(t, at + hold, 0.16)) : pressAt(t, at), o = go(t, at - 0.6, 0.2) * (1 - go(t, at + hold + 0.18, 0.25)), ring = go(t, at, 0.45), c = dark ? 'rgba(255,255,255,.42)' : 'rgba(34,37,28,.30)';
  const g = drag ? smooth(clamp((t - at) / hold)) : 0, px = x + from[0] * (1 - k) + (drag ? drag[0] * g : 0), py = y + from[1] * (1 - k) + (drag ? drag[1] * g : 0);
  return (
    <div style={{position: 'absolute', left: px, top: py, zIndex: 60}}>
      {t > at && !drag && <div style={{position: 'absolute', width: 40, height: 40, left: -20, top: -20, borderRadius: 40, border: `2px solid ${c}`, opacity: 1 - ring, transform: `scale(${1 + ring * 1.3})`}} />}
      <div ref={ref} style={{position: 'absolute', width: 40, height: 40, left: -20, top: -20, borderRadius: 40, background: c, border: '1.300px solid rgba(255,255,255,.85)', opacity: o, transform: `scale(${1.12 - 0.26 * p})`, boxShadow: '0 4px 14px rgba(0,0,0,.18)'}} />
    </div>
  );
};

// ---------- the home graph (HomeTimelineCard and TimelineGraph in HomeTimelineView.swift) ----------
const STEP = 300, NOW = D.now, START = D.start, [LO, HI] = D.scale as [number, number], LV = D.levels as (number | null)[];
const utc = (t: number) => new Date(t * 1000), hh = (t: number) => utc(t).getUTCHours(), two = (n: number) => String(n).padStart(2, '0');
export const clock = (t: number) => `${two(hh(t))}:${two(utc(t).getUTCMinutes())}`;
const DAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'], dayTick = (t: number) => `${DAYS[utc(t).getUTCDay()]} ${utc(t).getUTCDate()}`;
const averaged = (from: number, to: number, bucket: number) => {
  const size = Math.max(STEP, Math.round(bucket / STEP) * STEP), out: {t: number; l: number | null}[] = [];
  for (let k = Math.floor(from / size) * size; k < to; k += size) {
    let sum = 0, n = 0;
    for (let i = Math.ceil((k - START) / STEP); START + i * STEP < k + size; i++) { const v = LV[i]; if (v != null) { sum += v; n++; } }
    out.push({t: k, l: n ? sum / n : null});
  }
  return {size, out};
};
export type ChartStyle = 'line' | 'contours' | 'bars';
const GAP: Record<ChartStyle, number> = {line: 3, contours: 3, bars: 6.5}, INSET = 36, TICKS = 26;
const TINT = [C.most, C.stress, C.attention], GW = 330, GH = 340;
/** Height of a level inside the plot. */
const levelY = (l: number, h = GH) => INSET + ((HI - clamp(l, LO, HI)) / (HI - LO)) * (h - TICKS - INSET - 6);
/** Fill between the line and "your usual", in steps that match the three peak categories. */
const STEPS: [number, number, string, number][] = [[0, 0.7, C.attention, 0.28], [0.7, 1, C.attention, 0.46], [1, 1.645, C.stress, 0.68], [1.645, 3, C.most, 0.82], [-0.7, 0, C.oxygen, 0.16], [-1, -0.7, C.oxygen, 0.26], [-1.645, -1, C.oxygen, 0.38], [-3, -1.645, C.oxygen, 0.49]];
const unknown = (() => { const out: [number, number][] = []; [...D.states].forEach((s, i) => { if (s !== 'u') return; const a = START + i * STEP, l = out[out.length - 1]; if (l && l[1] >= a) l[1] = a + STEP; else out.push([a, a + STEP]); }); return out; })();
export type GraphProps = {w?: number; h?: number; end?: number; span?: number; style?: ChartStyle; /** seconds: hide the line after this moment */ upTo?: number; pick?: number | null; pickK?: number; lit?: 'meetings' | 'active' | 'peaks' | 'recovery' | null; k?: number; peaksK?: number; /** Bring out one side: 1 = stress, -1 = recovery */ side?: number};
export const Graph: React.FC<GraphProps> = ({w = GW, h = GH, end = NOW, span = 86400, style = 'line', upTo = 1e12, pick = null, pickK = 1, lit = null, k = 0, peaksK = 1, side = 0}) => {
  const id = React.useId().replace(/\W/g, ''), line = style === 'line';
  const from = end - span, ph = h - TICKS, X = (t: number) => ((t - from) / span) * w, Y = (l: number) => levelY(l, h), zero = Y(0), dim = 1 - 0.65 * k;
  const {size, out: pts} = averaged(from - 6000, Math.min(end + 6000, NOW), Math.max(STEP, span / (w / GAP[style]))), half = size / 2, step = (size / span) * w;
  const band = (a: number, b: number) => ({x: Math.max(0, X(a)), width: Math.max(0, Math.min(w, X(b)) - Math.max(0, X(a)))});
  const seen = ([a, b]: number[]) => b > from && a < end;
  // Averages, but a short peak keeps its real height.
  const S = pts.map((p) => (p.l == null ? null : {x: X(p.t + half), y: Y(p.l)}));
  const peaks = D.peaks.filter((p) => p.t >= from && p.t < end), idx = (t: number) => { let i = -1; pts.forEach((p, j) => { if (p.t <= t) i = j; }); return i; };
  const marks = peaks.flatMap((p) => { const i = idx(p.t), s = S[i]; if (!s) return []; s.y = Math.min(s.y, Y(p.level)); return [{p, x: clamp(s.x, 4, w - 4), y: Y(p.level)}]; }).filter((m) => m.p.t < upTo - 900);
  const focus = marks.find((m) => m.p.t === pick) ?? marks.reduce<(typeof marks)[0] | null>((a, m) => (!a || m.p.level > a.p.level ? m : a), null);
  let path = '', area = '';
  for (let i = 0; i < S.length; i++) {
    if (!S[i]) continue; let j = i; while (S[j + 1]) j++;
    const a = S[i]!, z = S[j]!; let d = `M${a.x - step / 2} ${a.y}L${a.x} ${a.y}`;
    for (let q = i; q < j; q++) { const p = S[q]!, n = S[q + 1]!, dx = (n.x - p.x) / 3; d += `C${p.x + dx} ${p.y} ${n.x - dx} ${n.y} ${n.x} ${n.y}`; }
    d += `L${z.x + step / 2} ${z.y}`; path += d; area += `${d}L${z.x + step / 2} ${zero}L${a.x - step / 2} ${zero}Z`; i = j;
  }
  // Never drawn across movement or a missing reading, and only up to `upTo` while it draws itself.
  const stop = Math.min(w, X(upTo)), holes = [...unknown, ...(D.active as [number, number][])].filter(seen).map(([a, b]) => band(a, b)).sort((a, b) => a.x - b.x), keep: [number, number][] = [];
  let cur = 0; for (const o of holes) { if (o.x > cur) keep.push([cur, o.x]); cur = Math.max(cur, o.x + o.width); } keep.push([cur, w]);
  const top = Y(1.65), bottom = Y(-1.2), at = (l: number) => (Y(l) - top) / (bottom - top);
  const stops: [number, string][] = [[0, C.stress], [at(0.85), line ? mix(C.moss, C.stress, 0.5) : C.attention], [at(0), line ? C.moss : C.calm], [at(-0.75), C.oxygen], [1, C.oxygen]];
  const hours = span <= 60 * 3600, every = span <= 30 * 3600 ? 3 : 6, days: number[] = [], ticks: [number, string][] = [], older = from > START + 60;
  for (let d = Math.floor(from / 86400) * 86400; d < end; d += 86400) { if (d > from) days.push(d); if (!hours) ticks.push([d + 43200, dayTick(d).toUpperCase()]); }
  if (hours) for (let t = Math.ceil(from / 3600) * 3600; t < end; t += 3600) if (hh(t) % every === 0) ticks.push([t, hh(t) === 0 ? dayTick(t) : `${two(hh(t))}:00`]);
  let left = older ? 19 : 0;
  const shown = ticks.filter(([t, s]) => { const tw = s.length * 6.1, x = X(t); if (x - tw / 2 < left || x + tw / 2 > w) return false; left = x + tw / 2 + 3; return true; });
  const picked = pick == null ? null : D.meetings.find((m) => m.a <= pick && pick < m.b), tipT = Math.min(end, NOW, upTo), tipI = idx(tipT - 1), tip = S[tipI], up = 1 - 0.72 * Math.max(0, -side), down = 1 - 0.72 * Math.max(0, side);
  const time = (() => {
    if (!focus) return null;
    const text = clock(focus.p.t), tw = 33, th = 15, tint = TINT[focus.p.tier];
    if (!line) { const bw = tw + 16, bh = th + 7, bx = clamp(focus.x - bw / 2, 0, w - bw), by = Math.max(0, focus.y - 12 - bh), ax = clamp(focus.x, bx + 8, bx + bw - 8); return <g><path d={`M${ax} ${by + bh - 2}L${focus.x} ${focus.y}`} stroke={C.stress} /><rect x={bx} y={by} width={bw} height={bh} rx={7} fill={C.stress} /><text x={bx + bw / 2} y={by + bh / 2 + 4.300} textAnchor="middle" fontSize={12} fontWeight={600} fill={C.card} style={num}>{text}</text></g>; }
    const ty = Math.max(0, focus.y - th - 5), crowded = (x: number) => S.some((s) => s && s.x >= x - 5 && s.x <= x + tw + 5 && s.y <= ty + th + 5 && s.x <= stop);
    const x = [focus.x + 9, focus.x - tw - 9].find((c) => c >= 0 && c + tw <= w && !crowded(c));
    if (x !== undefined) return <text x={x} y={ty + 11.500} fontSize={12} fontWeight={600} fill={tint} style={num}>{text}</text>;
    const bx = clamp(focus.x - tw / 2, 0, w - tw), by = Math.max(0, ty - 6);
    return <g><rect x={bx - 3} y={by - 1} width={tw + 6} height={th + 2} rx={3} fill={C.card} opacity={0.94} /><text x={bx} y={by + 11.500} fontSize={12} fontWeight={600} fill={tint} style={num}>{text}</text></g>;
  })();
  return (
    <svg width={w} height={h} style={{display: 'block', overflow: 'hidden'}} fontFamily={SANS}>
      <defs>
        <linearGradient id={id + 'g'} gradientUnits="userSpaceOnUse" x1={0} x2={0} y1={top} y2={bottom}>{stops.map(([o, c], i) => <stop key={i} offset={o} stopColor={c} />)}</linearGradient>
        <clipPath id={id + 'c'}>{keep.map(([a, b], i) => b > a && a < stop && <rect key={i} x={a} width={Math.min(b, stop) - a} height={ph} />)}</clipPath>
        <clipPath id={id + 'a'}><path d={area} /></clipPath>
        <clipPath id={id + 'u'}><rect width={w} height={zero} /></clipPath><clipPath id={id + 'd'}><rect y={zero} width={w} height={ph} /></clipPath>
        <pattern id={id + 'h'} width={7} height={7} patternUnits="userSpaceOnUse"><path d="M0 7L7 0" stroke={C.granite} strokeOpacity={0.35} strokeWidth={0.7} /></pattern>
      </defs>
      {D.asleep.filter(seen).map(([a, b]) => <rect key={a} {...band(a, b)} height={ph} fill={C.sleep} opacity={line ? 0.065 : 0.11} />)}
      {lit === 'recovery' && k > 0 && [...D.states].map((s, i) => (s === 'r' && START + (i + 1) * STEP > from && START + i * STEP < end ? <rect key={i} {...band(START + i * STEP, START + (i + 1) * STEP)} height={ph} fill={C.oxygen} opacity={0.3 * k} shapeRendering="crispEdges" /> : null))}
      {D.meetings.filter((m) => seen([m.a, m.b])).map((m) => <rect key={m.a} {...band(m.a, m.b)} height={ph} rx={3} fill={lit === 'meetings' ? mix(C.pale, C.calm, 0.45 * k) : C.pale} />)}
      {D.active.filter(seen).map(([a, b]) => { const r = band(a, b); return <g key={a}><rect {...r} height={ph} fill={C.granite} opacity={lit === 'active' ? 0.16 + 0.34 * k : 0.16} />{span <= 36 * 3600 && r.width > 34 && <text x={r.x + r.width / 2} y={14} textAnchor="middle" fontSize={11} fontWeight={500} fill={C.muted}>Active</text>}</g>; })}
      {unknown.filter(seen).map(([a, b]) => <rect key={a} {...band(a, b)} height={ph} fill={`url(#${id}h)`} />)}
      <line x2={w} y1={zero} y2={zero} stroke={C.moss} strokeOpacity={line ? 0.42 : 0.18} strokeWidth={line ? 0.9 : 0.7} strokeDasharray={line ? undefined : '3 4'} />
      {days.map((d) => <line key={d} x1={X(d)} x2={X(d)} y2={ph} stroke={C.line} />)}
      {older && <text x={0} y={h - TICKS / 2 + 4} fontSize={11} fontWeight={500} fill={C.muted}>←</text>}
      {shown.map(([t, s]) => <text key={t} x={X(t)} y={h - TICKS / 2 + 4} textAnchor="middle" fontSize={11} fill={C.muted} style={num}>{s}</text>)}
      {D.nights.filter(seen).map(([a, b]) => { const r = band(a, b); return r.width > 14 && <g key={a} transform={`translate(${r.x + r.width / 2 - 6} ${(line ? zero - TICKS * 0.65 : TICKS / 2) - 6})`} opacity={0.85}><Moon size={12} weight="fill" color={C.sleep} /></g>; })}
      {picked && <rect x={band(picked.a, picked.b).x + 0.5} y={0.5} width={Math.max(0, band(picked.a, picked.b).width - 1)} height={ph - 1} rx={3} fill="none" stroke={C.calm} strokeOpacity={0.7 * pickK} strokeWidth={1.2} />}
      <g clipPath={`url(#${id}c)`} opacity={dim}>
        {([['u', up], ['d', down]] as const).map(([half, o]) => <g key={half} clipPath={`url(#${id}${half})`} opacity={o}>
          {style === 'bars' ? pts.map((p, i) => { const s = S[i]; if (!s) return null; const bw = Math.max(1, step * 0.7), bh = Math.max(2, Math.abs(s.y - zero)); return (s.y < zero) === (half === 'u') && <rect key={p.t} x={s.x - bw / 2} y={s.y < zero ? zero - bh : zero} width={bw} height={bh} rx={bw / 2} fill={`url(#${id}g)`} />; })
          : style === 'contours' ? <><path d={area} fill={`url(#${id}g)`} opacity={0.12} />{Array.from({length: (hours ? 26 : 15) - 1}, (_, i) => { const f = (i + 1) / (hours ? 26 : 15); return <path key={i} d={path.replace(/(-?[\d.e-]+) (-?[\d.e-]+)/g, (_m, x, y) => `${x} ${zero + (Number(y) - zero) * f}`)} fill="none" stroke={`url(#${id}g)`} strokeWidth={0.7} opacity={0.55} />; })}</>
          : <g clipPath={`url(#${id}a)`}>{STEPS.map(([a, b, c, q]) => { const y0 = Math.max(0, b > HI ? 0 : Y(b)), y1 = a < LO ? ph : Y(a); return y1 > y0 && <rect key={a} y={y0} width={w} height={(b <= LO ? 0 : y1) - (b <= LO ? 0 : y0)} fill={c} opacity={q} />; })}</g>}
          {style !== 'bars' && <path d={path} fill="none" stroke={`url(#${id}g)`} strokeWidth={line ? 2 : 1.6} strokeLinecap="round" strokeLinejoin="round" />}
        </g>)}
      </g>
      {[...marks].sort((a, b) => Number(a === focus) - Number(b === focus)).map((m) => { const c = line ? TINT[m.p.tier] : C.stress, r = line ? 4.8 : m === focus ? 5 : 3.5, sel = m.p.t === pick; return <g key={m.p.t} opacity={peaksK * up}>
        {lit === 'peaks' && k > 0 && <circle cx={m.x} cy={m.y} r={4 + 10 * k} fill={c} opacity={0.35 * k} />}
        {sel && <line x1={m.x} x2={m.x} y1={m.y + 8} y2={ph} stroke={C.ink} strokeOpacity={0.55 * pickK} strokeDasharray="2 3" />}
        {m === focus && time}
        <circle cx={m.x} cy={m.y} r={r} fill={c} stroke={C.card} strokeWidth={line ? 1.9 : 1.5} />
        {sel && <circle cx={m.x} cy={m.y} r={8} fill="none" stroke={c} strokeWidth={1.5} opacity={pickK} />}</g>; })}
      {tip && !marks.some((m) => idx(m.p.t) === tipI) && <circle cx={clamp(upTo < end ? stop : tip.x, 4, w - 4)} cy={tip.y} r={4} fill={C.ink} stroke={C.card} strokeWidth={1.5} />}
    </svg>
  );
};
/** Miniatures of the three plots, from TimelineStyle.icon. */
const StyleIcon: React.FC<{id: ChartStyle}> = ({id}) => { const d = 'M1 12C6 12 5 -5 12 8C17 18 17 6 23 7'; return (
  <svg width={24} height={18} style={{overflow: 'visible', display: 'block'}} fill="none" stroke="currentColor" strokeLinecap="round">
    {id === 'bars' ? [6, 12, -5, 8, 4].map((b, i) => <rect key={i} x={i * 5} y={12 - Math.max(0, b)} width={3} height={Math.abs(b)} rx={1.5} fill="currentColor" stroke="none" />) : <><path d={d} strokeWidth={2} />{id === 'contours' && [3, 6].map((o) => <path key={o} d={d} strokeWidth={1.2} transform={`translate(0 ${o})`} />)}</>}
  </svg>); };
export const STYLES: ChartStyle[] = ['line', 'contours', 'bars'];
const StylePicker: React.FC<{on: ChartStyle}> = ({on}) => (
  <div style={{display: 'flex', padding: '3px', height: 38, boxSizing: 'border-box', borderRadius: 19, background: C.platinum}}>
    {STYLES.map((s) => <div key={s} style={{width: 44, height: 32, borderRadius: 16, display: 'grid', placeItems: 'center', background: s === on ? C.moss : undefined, color: s === on ? C.platinum : C.muted}}><StyleIcon id={s} /></div>)}
  </div>
);
const dur = (s: number) => { const m = Math.round(s / 60); return m >= 60 ? `${Math.floor(m / 60)}h ${m % 60}m` : `${m}m`; };
/** summary(in:) and tiers(in:) from StressTimeline.swift, for whatever stretch is on screen. */
export const summary = (from: number, to: number) => {
  const cut = (xs: number[][]) => xs.reduce((n, [a, b]) => n + Math.max(0, Math.min(b, to) - Math.max(a, from)), 0);
  let rec = 0; for (let i = Math.max(0, Math.ceil((from - START) / STEP)); START + i * STEP < to && i < LV.length; i++) if (D.states[i] === 'r') rec += STEP;
  return {meetings: dur(cut(D.meetings.map((m) => [m.a, m.b]))), active: dur(cut(D.active)), recovery: dur(rec), peaks: D.peaks.filter((p) => p.t >= from && p.t < to)};
};
const TEXT: Record<number, string> = Object.fromEntries([...D.week.tiers, ...D.day.tiers].flatMap((t) => t.peaks.map((p) => [p.t, p.text])));
const TIER = [['Most stressful', C.most], ['Stressful', C.stress], ['Might require attention', C.attention]] as const;
export type HomeProps = {y?: number; graph?: Omit<GraphProps, 'w' | 'h'>; below?: number; tab?: boolean; tilePress?: number; badge?: number};
export const Home: React.FC<HomeProps> = ({y = 0, graph = {}, below = 1, tab = true, badge}) => {
  const end = graph.end ?? NOW, span = graph.span ?? 86400, s = summary(end - span, end), {lit, k = 0, pick} = graph;
  const tiles = [['Meetings', s.meetings, C.calm, 'meetings'], ['Active', s.active, C.muted, 'active'], ['Peaks', String(s.peaks.length), C.stress, 'peaks'], ['Recovery', s.recovery, C.oxygen, 'recovery']] as const;
  return (
    <Scroll y={y} tab={tab ? 0 : undefined} badge={badge}>
      <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 18}}><Page text="Doula" /><Badge /></div>
      <div style={{background: C.card, borderRadius: 25, padding: '12px 16px', boxShadow: 'inset 0 0 0 0.7px rgba(55,71,41,.06)'}}>
        <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'center', height: 44, marginBottom: 8}}><T size={12} w={600} c={C.stress} s={{width: 66, whiteSpace: 'nowrap'}}>↑ Stressed</T><StylePicker on={graph.style ?? 'line'} /><T size={13} w={600} c={C.muted} s={{width: 66, textAlign: 'right'}}>Now</T></div>
        <Graph {...graph} />
        <T size={12} w={600} c={C.oxygen} s={{padding: '4px 0'}}>↓ Recovery</T>
      </div>
      <div style={{display: 'flex', gap: 8, marginTop: 14, opacity: below}}>
        {tiles.map(([l, v, c, id]) => <div key={l} style={{flex: 1, borderRadius: 14, padding: 10, background: lit === id && k > 0 ? mix(C.card, c, 0.14 * Math.min(1, k * 3)) : C.card}}><T size={17} w={600} c={c} s={{...num, whiteSpace: 'nowrap', fontSize: v.length > 6 ? 15 : 17, lineHeight: '22px'}}>{v}</T><T size={12} c={C.muted} s={{marginTop: 3}}>{l}</T></div>)}
      </div>
      <div style={{background: C.card, borderRadius: 16, padding: '0 14px', marginTop: 12, opacity: below}}>
        {TIER.map(([label, c], i) => { const mine = s.peaks.filter((p) => p.tier === i).sort((a, b) => b.level - a.level); return (
          <div key={label} style={{borderTop: i ? `0.7px solid ${C.line}` : undefined}}>
            <div style={{display: 'flex', alignItems: 'baseline', gap: 8, padding: `12px 0 ${mine.length ? 6 : 4}px`}}><i style={{width: 9, height: 9, borderRadius: 9, background: c}} /><T size={15} w={600} c={c}>{label}</T>{mine.length > 0 && <T size={12} w={500} c={C.muted} s={{marginLeft: 'auto'}}>{mine.length === 1 ? '1 peak' : `${mine.length} peaks`}</T>}</div>
            {!mine.length && <T size={15} c={C.muted} s={{padding: '0 0 12px 17px'}}>None</T>}
            {mine.map((p) => <div key={p.t} style={{minHeight: 36, padding: '0 0 0 17px', display: 'flex', alignItems: 'center'}}><T size={15} w={pick === p.t ? 600 : 400} c={pick === p.t ? c : C.ink}>{TEXT[p.t] ?? clock(p.t)}</T></div>)}
            {mine.length > 0 && <div style={{height: 6}} />}
          </div>); })}
      </div>
      <div style={{height: 120}} />
    </Scroll>
  );
};
/** Screen position of a moment on the home graph, for taps. */
export const homePoint = (t: number, end = NOW, span = 86400, y = 0): [number, number] => {
  const size = Math.max(STEP, Math.round(span / (GW / GAP.line) / STEP) * STEP), x = Math.floor(t / size) * size + size / 2;
  return [36 + clamp(((x - (end - span)) / span) * GW, 4, GW - 4), 73 - y + 45 + 18 + 12 + 52 + levelY(LV[Math.round((t - START) / STEP)] ?? 0)];
};
/** Screen position of the chart switcher's three buttons. */
export const stylePoint = (s: ChartStyle): [number, number] => [201 + (STYLES.indexOf(s) - 1) * 44, 73 + 45 + 18 + 12 + 22];

// ---------- Profile (ProfileView.swift, ProfileSections.swift, CheckInsSection.swift) ----------
export const CheckInCard: React.FC<{title: string; when: string; lift: number; question?: string; choices?: string[]; press?: [number, number]; photo?: string}> = ({title, when, lift, question = 'How stressful was it?', choices = ['Very', 'A bit', 'Not really'], press, photo}) => (
  <Card pad={0} s={{padding: '14px 17px'}}>
    <div style={{display: 'flex', gap: 12, alignItems: 'center'}}>
      <div style={{width: 44, height: 44, borderRadius: 14, overflow: 'hidden', background: 'rgba(144,70,42,.1)', display: 'grid', placeItems: 'center'}}>{photo ? <Photo id={photo} /> : <Users size={23} color={C.stress} />}</div>
      <div><T size={17} w={600}>{title}</T><T size={13} c={C.muted} s={{marginTop: 3}}>{when}</T></div>
      <T size={15} w={600} c={lift < 0 ? C.calm : C.stress} s={{marginLeft: 'auto', display: 'flex', alignItems: 'center', gap: 3}}><Heart size={14} weight="fill" />{lift < 0 ? '↓' : '↑'} {Math.abs(lift)}%</T>
    </div>
    <Serif size={22}>{question}</Serif>
    <div style={{display: 'flex', gap: 8}}>{choices.map((c, i) => { const p = press?.[0] === i ? press[1] : 0; return <div key={c} style={{flex: 1, height: 44, borderRadius: 22, display: 'grid', placeItems: 'center', background: mix('#EDF0E3', C.olive, p), color: C.moss, fontSize: 15, fontWeight: 500, transform: `scale(${1 - 0.05 * p})`}}>{c}</div>; })}</div>
  </Card>
);
export const Triggers: React.FC<{n?: number; k?: (i: number) => number; /** Count the first row's flags up: [flags so far, pop 0…1] */ live?: [number, number]}> = ({n = 4, k = () => 1, live}) => (
  <Card>{D.triggers.slice(0, n).map((x) => x as (typeof D.triggers)[0]).map((d, i) => { const t = i === 0 && live ? {...d, trigger: live[0] >= 3, flags: Math.min(3, live[0]), detail: live[0] >= 3 ? d.detail : `peaked in ${live[0]} of ${live[0]} meeting${live[0] === 1 ? '' : 's'}`} : d; return (
    <div key={t.name} style={{opacity: k(i), transform: `translateY(${(1 - k(i)) * 14}px)`}}>
      <div style={{display: 'flex', alignItems: 'center', gap: 8}}>{t.person ? <User size={13} weight="fill" color={C.muted} /> : <CalendarBlank size={13} color={C.muted} />}<T size={17} w={600}>{t.name}</T>
        <T size={12} w={600} c={t.trigger ? C.card : C.stress} s={{marginLeft: 'auto', padding: '3px 8px', borderRadius: 12, background: t.trigger ? C.stress : 'rgba(144,70,42,.1)', whiteSpace: 'nowrap', transform: i === 0 && live ? `scale(${lerp(0.7, 1, live[1])})` : undefined}}>{t.trigger ? 'Trigger' : `${t.flags} of 3 flags`}</T></div>
      <T size={12} c={C.muted} s={{marginTop: 3}}>{t.detail}</T>
    </div>); })}</Card>
);
export const Stressor: React.FC<{i?: number; k?: (j: number) => number}> = ({i = 0, k = () => 1}) => {
  const s = D.stressors[i];
  const line = (e: {title: string; when: string; value?: string}, j: number, soon: boolean) => <div key={j + e.when} style={{display: 'flex', alignItems: 'center', gap: 10, opacity: k(j)}}>{soon ? <CalendarBlank size={19} color={C.calm} style={{width: 22}} /> : <Heartbeat size={19} color={C.stress} style={{width: 22}} />}<div><T size={15} w={500}>{e.title}</T><T size={12} c={C.muted} s={{marginTop: 1}}>{e.when}</T></div><T size={15} w={600} c={soon ? C.calm : C.stress} s={{marginLeft: 'auto', ...num}}>{soon ? 'coming up' : e.value}</T></div>;
  return <Card><div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'baseline'}}><T size={17} w={600}>{s.label}</T><T size={15} w={600} c={C.stress} s={num}>{s.lift}</T></div><T size={12} c={C.muted} s={{marginTop: -6}}>{s.caption}</T>{s.past.map((e, j) => line(e, j, false))}{s.next.map((e, j) => line(e, j + s.past.length, true))}</Card>;
};
export const Flagged: React.FC<{i: number; press?: number}> = ({i, press}) => { const f = D.flagged[i]; return <Card><div><T size={12} w={600} c={C.stress}>{f.when}</T><T size={17} w={600} s={{marginTop: 3}}>{f.title}</T><T size={15} c={C.muted} s={{marginTop: 3}}>{f.why}</T></div><Pill label={f.review} press={press} /></Card>; };
export const HealthGrid: React.FC = () => {
  const v = D.health, cell = (l: string, x: string, u: string, I: typeof Heart, c: string) => <div style={{flex: 1, padding: '12px 17px', minHeight: 92, boxSizing: 'border-box', display: 'flex', flexDirection: 'column', justifyContent: 'center', gap: 6}}><T size={13} w={500} c={C.muted}>{l}</T><div style={{display: 'flex', alignItems: 'baseline', gap: 4}}><Serif size={28}>{x}</Serif><T size={15} w={500} c={C.muted} s={{whiteSpace: 'nowrap'}}>{u}</T><I size={18} weight={I === Heartbeat ? 'bold' : 'fill'} color={c} style={{marginLeft: 'auto', alignSelf: 'center'}} /></div></div>;
  const sep = <div style={{width: 0.7, height: 61, background: C.line, alignSelf: 'center'}} />;
  return <Card pad={0} gap={0}><div style={{display: 'flex'}}>{cell('Resting heart rate', v.resting, 'bpm', Heart, C.stress)}{sep}{cell('Heart rate variability', v.hrv, 'ms', Heartbeat, C.calm)}</div><div style={{height: 0.7, background: C.line, margin: '0 17px'}} /><div style={{display: 'flex'}}>{cell('Sleep', v.sleep, 'h a night', MoonStars, C.sleep)}{sep}{cell('Latest blood oxygen', v.spo2, '%', Drop, C.oxygen)}</div></Card>;
};
export const Recovery: React.FC<{rows?: typeof D.recovery; k?: (i: number) => number}> = ({rows = D.recovery, k = () => 1}) => <Card>{rows.map((r, i) => <div key={r.id} style={{opacity: k(i), transform: `translateX(${(1 - k(i)) * 20}px)`}}><T size={17} w={600}>{r.label}</T><T size={15} c={C.muted} s={{marginTop: 4}}>{r.drop > 0 ? '-' : ''}{r.drop}% heart rate · {r.samples} sessions</T></div>)}</Card>;
/** The whole Profile tab. `open` = unanswered check-ins still showing. */
export const Profile: React.FC<{y?: number; open?: number[]; press?: [number, number, number]; reviewPress?: number; recovery?: typeof D.recovery; gone?: number}> = ({y = 0, open = [1, 2], press, reviewPress, recovery, gone = 0}) => {
  const top = (recovery ?? D.recovery)[0], stat = (v: number, l: string) => <div style={{flex: 1, textAlign: 'center'}}><Serif size={28} c={C.platinum} w={400}>{v}</Serif><T size={13} w={500} c="rgba(249,248,242,.82)" s={{marginTop: 4}}>{l}</T></div>;
  const detail = (icon: React.ReactNode, l: string, v: string) => <div style={{padding: '0 20px'}}><div style={{height: 0.7, background: 'rgba(249,248,242,.2)', margin: '15px 0 12px'}} /><div style={{display: 'flex', justifyContent: 'space-between', fontSize: 15, gap: 10}}><span style={{display: 'flex', gap: 8, alignItems: 'center', whiteSpace: 'nowrap'}}>{icon}{l}</span><b style={{fontWeight: 600, textAlign: 'right'}}>{v}</b></div></div>;
  return (
    <Scroll y={y} tab={2} badge={open.length}>
      <div style={{display: 'flex', justifyContent: 'space-between', marginBottom: 17}}><Page text="Profile" /><div style={{width: 44, height: 44, borderRadius: 44, background: C.card, boxShadow: `inset 0 0 0 0.8px ${C.line}`, display: 'grid', placeItems: 'center'}}><GearSix size={22} /></div></div>
      <div style={{borderRadius: 26, background: 'linear-gradient(135deg,#445134,#283822)', color: C.platinum, padding: '24px 0 20px', height: 306, boxSizing: 'border-box'}}>
        <div style={{display: 'flex', alignItems: 'center'}}>{stat(5, 'Calmers')}<div style={{width: 85, height: 85, borderRadius: 85, background: '#DFE9BD', boxShadow: `0 0 0 5px #36442b, 0 0 0 5.800px rgba(249,248,242,.5)`, display: 'grid', placeItems: 'center'}}><Serif size={34} w={400} c={C.black}>SR</Serif></div>{stat(D.moments.length, 'Stress moments')}</div>
        <Serif size={28} c={C.platinum} s={{textAlign: 'center', marginTop: 14}}>Sam Rivera</Serif><T size={13} w={500} c="rgba(249,248,242,.82)" s={{textAlign: 'center', marginTop: 4}}>Apple Health</T>
        {detail(<ActIcon id={top.id} size={18} />, 'Top recovery activity', top.label)}{detail(<Heartbeat size={18} />, 'Watch for', D.stressors[0].label.replace(/^E/, 'e'))}
      </div>
      <div style={{marginTop: 25, display: 'flex', flexDirection: 'column', gap: 12}}>
        <Section text="Recent events" right={<T size={15} w={500} c={C.calm} s={{display: 'flex', gap: 6, alignItems: 'center'}}><ClockCounterClockwise size={17} />All past events</T>} />
        {open.map((i, j) => <div key={i} style={j === 0 && gone ? {opacity: 1 - gone, marginBottom: -168 * gone, transform: `scale(${1 - 0.04 * gone})`} : undefined}><CheckInCard {...D.open[i]} press={press && press[0] === i ? [press[1], press[2]] : undefined} /></div>)}
      </div>
      <div style={{marginTop: 24, display: 'flex', flexDirection: 'column', gap: 13}}><Section text="Health data" right={<T size={15} w={500} c={C.muted}>Last 4 weeks</T>} /><HealthGrid /></div>
      <Section text="Protecting your week" s={{margin: '25px 0 16px'}} />
      <div style={{display: 'flex', flexDirection: 'column', gap: 16}}>{[0, 1].map((i) => <Flagged key={i} i={i} press={i === 0 ? reviewPress : 0} />)}</div>
      <Section text="What stresses you" s={{margin: '16px 0'}} /><div style={{display: 'flex', flexDirection: 'column', gap: 16}}><Triggers /><Stressor /></div>
      <Section text="What helps you recover" s={{margin: '16px 0'}} /><Recovery rows={recovery} />
      <Section text="Stressful moments" s={{margin: '25px 0 13px'}} />
      <Card gap={0}>{D.moments.slice(1, 6).map((m, i) => <div key={m.when} style={{padding: '14px 0', borderTop: i ? `0.7px solid ${C.line}` : undefined}}><T size={13} c={C.muted}>{m.when}</T><T size={17} w={600} s={{marginTop: 5}}>{m.title}</T><T size={15} c={C.stress} s={{marginTop: 5}}>{[m.lift && `${m.lift} heart rate`, m.answer].filter(Boolean).join(' · ')}</T></div>)}</Card>
      <div style={{height: 120}} />
    </Scroll>
  );
};

// ---------- sheets ----------
/** A sheet over whatever is behind it. k: 0 hidden, 1 up. h: height in points. */
export const Sheet: React.FC<React.PropsWithChildren<{k: number; h?: number; grab?: boolean; bg?: string}>> = ({k, h = 800, grab, bg = C.platinum, children}) => k <= 0 ? null : (
  <><div style={{position: 'absolute', inset: 0, background: 'rgba(20,22,15,.28)', opacity: clamp(k), zIndex: 40}} />
    <div style={{position: 'absolute', left: h < 700 ? 6 : 0, right: h < 700 ? 6 : 0, bottom: h < 700 ? 6 : 0, height: h, borderRadius: h < 700 ? 44 : '38px 38px 0 0', background: bg, transform: `translateY(${(1 - k) * (h + 30)}px)`, overflow: 'hidden', zIndex: 41, boxShadow: '0 -8px 40px rgba(20,22,15,.16)'}}>
      {grab && <div style={{position: 'absolute', left: '50%', marginLeft: -18, top: 6, width: 36, height: 5, borderRadius: 3, background: 'rgba(34,37,28,.22)', zIndex: 3}} />}{children}</div></>
);
const Round: React.FC<{children: React.ReactNode}> = ({children}) => <div style={{width: 44, height: 44, borderRadius: 44, background: 'rgba(255,255,255,.86)', boxShadow: '0 2px 10px rgba(34,37,28,.10), inset 0 0 0 0.600px rgba(34,37,28,.06)', display: 'grid', placeItems: 'center'}}>{children}</div>;
/** NotificationCheckInView.swift */
export const CheckIn: React.FC<{title: string; choice?: number; press?: number; done?: number}> = ({title, choice = 0, press = 0, done = 0}) => (
  <div style={{padding: '16px 18px'}}>
    <Round><X size={18} weight="bold" color={C.moss} /></Round>
    <div style={{padding: '18px 6px 0'}}><Serif size={28}>How stressed did you feel?</Serif><T size={15} c={C.muted} s={{margin: '8px 0 24px'}}>{title}</T>
      <div style={{background: C.card, borderRadius: 16, overflow: 'hidden'}}>{['Very stressed', 'A little stressed', 'Not stressed'].map((l, i) => { const on = i === choice ? Math.max(press, done) : 0; return <React.Fragment key={l}>{i > 0 && <Rule l={44} />}<div style={{display: 'flex', gap: 12, alignItems: 'center', height: 54, padding: '0 16px', background: `rgba(197,213,152,${0.7 * on})`}}>{on > 0.5 ? <CheckCircle size={22} weight="fill" color={C.moss} style={{margin: -1}} /> : <div style={{width: 18, height: 18, borderRadius: 18, boxShadow: `inset 0 0 0 1.600px ${C.moss}`, margin: 1}} />}<T size={17} w={500}>{l}</T></div></React.Fragment>; })}</div>
    </div>
  </div>
);
export const DayRows: React.FC<{day: string; rows: Row[]; label?: string; k?: number; from?: number}> = ({day, rows, label = 'Proposed', k = 1}) => (
  <div style={{display: 'flex', flexDirection: 'column', gap: 6}}><T size={15} w={600} c={C.muted}>{day}</T>
    {rows.map((r) => <div key={r.a} style={{display: 'flex', gap: 12, height: r.new ? 'auto' : undefined, opacity: r.new ? clamp(k * 1.6) : 1, transform: r.new ? `scale(${lerp(0.9, 1, k)})` : undefined}}>
      <div style={{width: 52, textAlign: 'right', color: C.muted, ...num}}><T size={15} w={600}>{r.a}</T><T size={12}>{r.b}</T></div>
      <div style={{flex: 1, borderRadius: 14, padding: 12, background: r.new ? C.olive : C.card}}><T size={17} w={600}>{r.title}</T>{r.new && <T size={12} w={600} s={{marginTop: 2}}>{label}</T>}</div></div>)}
  </div>
);
export type Plan = {after?: string; why?: string; title: string; from: string; to?: string; day?: string; rows?: Row[]; mode?: 'own' | 'ask'};
/** ProposalView.swift */
export const Proposal: React.FC<{plan?: Plan; k?: number; press?: [number, number]; y?: number; rowsH?: number}> = ({plan = D.proposal as Plan, k = 1, press, y = 0, rowsH = 280}) => {
  const p = (i: number) => (press?.[0] === i ? press[1] : 0), idx = Math.max(0, (plan.rows ?? []).findIndex((r) => r.new)), scroll = Math.min(idx, 1) * 0;
  return (
    <div style={{height: '100%', position: 'relative'}}>
      <div style={{position: 'absolute', left: 0, right: 0, top: 72 - y, padding: 20, display: 'flex', flexDirection: 'column', gap: 16}}>
        <Serif size={28} c={C.moss}>Protect your week</Serif>
        <T size={17} c={C.muted} s={{display: 'flex', gap: 8, alignItems: 'center'}}><CalendarBlank size={20} />Work</T>
        {plan.after && <T size={15} c={C.muted}>After {plan.after}</T>}
        {plan.why && <Card><T size={17}>{plan.why}</T></Card>}
        <Card>
          <T size={17} w={600}>{plan.title}</T><T size={17} c={C.muted}>{plan.from}</T>
          {plan.to ? <T size={17} c={C.moss}>→ {plan.to}</T> : <T size={17} c={C.muted}>No free time next week.</T>}
          {plan.rows && <div style={{height: rowsH, overflow: 'hidden'}}><div style={{transform: `translateY(${-scroll}px)`}}><DayRows day={plan.day!} rows={plan.rows} k={k} /></div></div>}
          <div style={{display: 'flex', flexDirection: 'column', gap: 10}}>{plan.mode === 'ask' ? <Pill label="Ask to move" press={p(0)} /> : plan.to && <Pill label="Move it" press={p(0)} />}<Pill label="Can't move this" quiet press={p(1)} /><Pill label="Keep it" quiet press={p(2)} /></div>
        </Card>
      </div>
      <div style={{position: 'absolute', left: 0, right: 0, top: 0, height: 72, background: `linear-gradient(${C.platinum} 78%, rgba(249,248,242,0))`}} />
      <div style={{position: 'absolute', left: 16, top: 16, height: 44, padding: '0 17px', borderRadius: 22, background: 'rgba(255,255,255,.88)', boxShadow: '0 2px 10px rgba(34,37,28,.10)', display: 'grid', placeItems: 'center', fontSize: 17, fontWeight: 500, color: C.moss}}>Close</div>
    </div>
  );
};

// ---------- lock screen and notifications (NotificationActions.swift, Composer.swift) ----------
export const AppIcon: React.FC<{size: number}> = ({size}) => <div style={{width: size, height: size, borderRadius: size * 0.25, background: '#FCF9F1', display: 'grid', placeItems: 'center', flex: 'none', boxShadow: '0 0 0 0.500px rgba(34,37,28,.12)'}}><Stones size={size * 0.78} /></div>;
export const Note: React.FC<{title: string; body: string; when?: string; icon?: React.ReactNode; actions?: string[]; open?: number; press?: [number, number]; s?: React.CSSProperties}> = ({title, body, when = 'now', icon, actions = [], open = 0, press, s}) => (
  <div style={{width: 370, fontFamily: SANS, color: C.ink, ...s}}>
    <div style={{display: 'flex', gap: 10, alignItems: 'center', padding: '13px 15px 13px 13px', borderRadius: 26, background: 'rgba(250,250,245,.95)', boxShadow: '0 8px 26px rgba(20,22,15,.18)'}}>
      {icon ?? <AppIcon size={38} />}<div style={{flex: 1, minWidth: 0}}><div style={{display: 'flex', justifyContent: 'space-between', gap: 8}}><T size={15} w={600}>{title}</T><T size={13} s={{opacity: 0.5}}>{when}</T></div><T size={15} s={{whiteSpace: 'pre-line', marginTop: 1}}>{body}</T></div>
    </div>
    {open > 0 && <div style={{marginTop: 8, borderRadius: 26, overflow: 'hidden', background: 'rgba(250,250,245,.95)', boxShadow: '0 8px 26px rgba(20,22,15,.18)', opacity: clamp(open), transform: `scaleY(${lerp(0.6, 1, open)})`, transformOrigin: '50% 0'}}>{actions.map((a, i) => <div key={a} style={{height: 50, display: 'flex', alignItems: 'center', padding: '0 18px', borderTop: i ? '0.7px solid rgba(34,37,28,.14)' : undefined, fontSize: 17, background: press?.[0] === i ? `rgba(34,37,28,${0.13 * press[1]})` : undefined}}>{a}</div>)}</div>}
  </div>
);
export const Lock: React.FC<React.PropsWithChildren<{day: string; time: string; blur?: number; photo?: string}>> = ({day, time, blur = 0, photo, children}) => (
  <div style={{position: 'absolute', inset: 0, background: 'linear-gradient(168deg,#6B7D52,#3D4C2E 48%,#1E2718)', color: '#fff'}}>
    {photo && <Img src={staticFile(`photos/${photo}.jpg`)} style={{position: 'absolute', inset: 0, width: '100%', height: '100%', objectFit: 'cover', filter: 'saturate(.58) brightness(.62)'}} />}
    <div style={{position: 'absolute', inset: 0, background: 'rgba(24,29,18,.45)', opacity: blur}} />
    <div style={{opacity: 1 - blur * 0.75}}><T size={21} w={600} s={{textAlign: 'center', marginTop: 74}}>{day}</T><div style={{textAlign: 'center', fontSize: 98, fontWeight: 600, letterSpacing: '-0.045em', lineHeight: 1, ...num}}>{time}</div></div>
    {children}
  </div>
);

// ---------- Relax (RelaxView.swift, ActivityLibrary.swift, OnboardingView.swift) ----------
export const Photo: React.FC<{id: string}> = ({id}) => <Img src={staticFile(`photos/${id === 'lunchBreak' ? 'lunch' : id}.jpg`)} style={{width: '100%', height: '100%', objectFit: 'cover', objectPosition: id === 'walk' ? '50% 33%' : '50% 50%', filter: 'saturate(.58)', display: 'block'}} />;
export const Favourite: React.FC<{id: ActId; drop?: number; press?: number}> = ({id, drop, press = 0}) => (
  <div style={{flex: 1, height: 190, borderRadius: 21, overflow: 'hidden', position: 'relative', color: '#fff', transform: `scale(${1 - 0.04 * press})`}}>
    <Photo id={id} /><div style={{position: 'absolute', inset: 0, background: 'linear-gradient(transparent 20%, rgba(0,0,0,.45) 62%, rgba(0,0,0,.86))'}} />
    <div style={{position: 'absolute', right: 12, top: 12, width: 34, height: 34, borderRadius: 34, background: C.platinum, display: 'grid', placeItems: 'center'}}><ArrowUpRight size={16} weight="bold" color={C.black} /></div>
    <div style={{position: 'absolute', left: 15, right: 10, bottom: 15}}><Serif size={CATALOG[id][0].length > 9 ? 22 : 28} c="#fff">{CATALOG[id][0]}</Serif><T size={13} w={500} s={{display: 'flex', gap: 5, marginTop: 4, alignItems: 'center'}}>{CATALOG[id][1]} min{drop ? <>·<Heart size={11} weight="fill" /><ArrowDown size={11} weight="bold" style={{marginLeft: -3}} /><span style={{marginLeft: -3}}>{drop}%</span></> : null}</T></div>
  </div>
);
const CALM = ['walk', 'gym', 'movie', 'yoga', 'reading', 'friend'] as const;
export const Relax: React.FC<{y?: number; reviewPress?: number; favPress?: number; review?: boolean; badge?: number}> = ({y = 0, reviewPress = 0, favPress = 0, review = true, badge}) => (
  <Scroll y={y} tab={1} badge={badge}>
    <div style={{marginBottom: 20}}><Page text="Relax" /></div>
    {review && <Pill label={`Review ${D.downtime.label.toLowerCase()} · ${D.downtime.a}`} press={reviewPress} />}
    <Section text="Your favourites" s={{margin: '25px 0 13px'}} /><div style={{display: 'flex', gap: 12}}><Favourite id="walk" drop={D.recovery[0].drop} press={favPress} /><Favourite id="movie" drop={D.recovery[2].drop} /></div>
    <Section text="What calms you" s={{margin: '18px 0 7px', alignItems: 'center', height: 44}} right={<div style={{width: 32, height: 32, borderRadius: 32, background: C.pale, display: 'grid', placeItems: 'center'}}><Plus size={16} weight="bold" color={C.calm} /></div>} />
    <div style={{display: 'flex', gap: 10, marginRight: -20, overflow: 'hidden'}}>{CALM.map((id) => { const on = id === 'walk' || id === 'movie'; return <div key={id} style={{width: 83, flex: 'none', textAlign: 'center'}}><div style={{height: 76, borderRadius: 18, position: 'relative', background: on ? C.pale : C.card, boxShadow: on ? undefined : `inset 0 0 0 0.800px ${C.line}`, display: 'grid', placeItems: 'center', color: on ? C.moss : C.ink}}><ActIcon id={id} size={31} /><Heart size={13} weight={on ? 'fill' : 'bold'} color={on ? C.calm : C.muted} style={{position: 'absolute', right: 8, top: 8}} /></div><T size={13} w={500} s={{marginTop: 8}}>{CATALOG[id][0]}</T></div>; })}</div>
    <Section text="Calm over time" s={{margin: '32px 0 13px'}} />
    <Card>{D.calm.map((m, i) => <React.Fragment key={m.when + m.title}>{i > 0 && <Rule />}<div style={{display: 'flex', gap: 12, alignItems: 'center'}}><div style={{width: 36, height: 36, borderRadius: 10, background: C.olive, display: 'grid', placeItems: 'center'}}><ActIcon id={m.id} size={21} /></div><div><T size={17} w={600}>{m.title}</T><T size={15} c={C.muted} s={{marginTop: 2}}>{m.when}</T></div>{m.drop > 1 && <T size={15} w={600} c={C.calm} s={{marginLeft: 'auto', ...num}}>−{m.drop}%</T>}</div></React.Fragment>)}</Card>
    <div style={{height: 120}} />
  </Scroll>
);
/** ScheduleSheet in RelaxView.swift: free slots, then the day with the new entry. */
export const Schedule: React.FC<{id?: ActId; press?: number; done?: number}> = ({id = 'walk', press = 0, done = 0}) => {
  const [first, ...rest] = D.slots.filter((s) => s.day === D.slots[0].day);
  return (
    <div style={{padding: '32px 22px 20px', display: 'flex', flexDirection: 'column', gap: 16}}>
      <div style={{display: 'flex', gap: 13, alignItems: 'center'}}><div style={{width: 68, height: 68, borderRadius: 18, overflow: 'hidden'}}><Photo id={id} /></div><div><Serif size={28}>{CATALOG[id][0]}</Serif><T size={15} c={C.muted} s={{marginTop: 3, display: 'flex', gap: 5, alignItems: 'center'}}>{CATALOG[id][1]} min · <CalendarBlank size={15} /> Work</T></div><div style={{marginLeft: 'auto', width: 44, height: 44, borderRadius: 44, background: C.card, boxShadow: `inset 0 0 0 0.800px ${C.line}`, display: 'grid', placeItems: 'center'}}><X size={19} weight="bold" /></div></div>
      {done > 0 ? <div style={{display: 'flex', flexDirection: 'column', gap: 16, opacity: clamp(done * 2)}}><T size={17} w={600} c={C.calm} s={{display: 'flex', gap: 8, alignItems: 'center'}}><CheckCircle size={21} weight="fill" />Added for {D.downtime.a}</T><DayRows day={D.downtime.day} rows={D.downtime.rows} label="Just added" k={done} /></div>
        : <><Section text="Today" right={<T size={15} w={500} c={C.muted}>{first.day}</T>} /><Card pad={0} gap={0} s={{padding: '0 17px'}}>{[first, ...rest].map((s, i) => <React.Fragment key={s.a}>{i > 0 && <Rule />}<div style={{display: 'flex', alignItems: 'center', gap: 9, height: 64, ...num}}><T size={17} w={600}>{s.a}</T><T size={17} c={C.muted}>– {s.b}</T><div style={{marginLeft: 'auto', width: 35, height: 35, borderRadius: 35, background: i === 0 ? mix(C.pale, C.olive, press) : C.pale, display: 'grid', placeItems: 'center', transform: i === 0 ? `scale(${1 - 0.1 * press})` : undefined}}><Plus size={16} weight="bold" color={C.moss} /></div></div></React.Fragment>)}</Card></>}
    </div>
  );
};
/** OnboardingView.swift: one screen, a swipeable gallery with a heart on each card. */
export const Onboarding: React.FC<{at?: number; hearts?: Partial<Record<ActId, number>>; donePress?: number}> = ({at = 0, hearts = {}, donePress = 0}) => {
  const deck: ActId[] = ['walk', 'yoga', 'movie', 'gym', 'run', 'reading', 'lunch'], cw = (W) * 0.86, picked = Object.values(hearts).filter((k) => k! > 0.5).length;
  return (
    <div style={{position: 'absolute', inset: 0, padding: '69px 22px 34px'}}>
      <div style={{display: 'flex', alignItems: 'center', gap: 4, height: 44}}><Stones size={44} /><Serif size={28}>Doula</Serif><T size={17} c={C.moss} s={{marginLeft: 'auto'}}>Skip</T></div>
      <Serif size={41} w={400} s={{marginTop: 24, letterSpacing: '-0.03em'}}>What calms you?</Serif>
      <div style={{position: 'absolute', left: 0, right: 0, top: 210, height: 440, overflow: 'hidden'}}>
        {deck.map((id, i) => { const off = i - at, k = hearts[id] ?? 0, pop = Math.sin(Math.PI * clamp(k)) * 0.25; return <div key={id} style={{position: 'absolute', left: 22 + off * (cw + 14), top: 0, width: cw, height: 440, borderRadius: 28, overflow: 'hidden', transform: `scaleY(${lerp(1, 0.93, clamp(Math.abs(off)))})`}}><Photo id={id} /><div style={{position: 'absolute', inset: 0, background: 'linear-gradient(transparent 50%, rgba(0,0,0,.8))'}} />
          <div style={{position: 'absolute', left: 22, bottom: 22, color: '#fff', opacity: 1 - clamp(Math.abs(off) * 2)}}><Serif size={34} c="#fff">{CATALOG[id][0]}</Serif><T size={16} w={500} s={{marginTop: 6}}>◷ {CATALOG[id][1]} min</T></div>
          <div style={{position: 'absolute', right: 16, top: 16, width: 52, height: 52, borderRadius: 52, background: mix(C.platinum, '#DDEAAB', k), display: 'grid', placeItems: 'center', transform: `scale(${1 + pop})`}}><Heart size={26} weight={k > 0.5 ? 'fill' : 'regular'} color={C.black} /></div></div>; })}
      </div>
      <div style={{position: 'absolute', left: 22, right: 22, top: 668, display: 'flex', justifyContent: 'space-between', color: C.calm, fontSize: 16, fontWeight: 500, height: 44, alignItems: 'center'}}><span style={{display: 'flex', gap: 7, alignItems: 'center'}}><Heart size={19} weight={picked ? 'fill' : 'regular'} />{picked ? `${picked} picked` : 'None picked'}</span><span style={{display: 'flex', gap: 6, alignItems: 'center'}}><Plus size={17} weight="bold" />Add your own</span></div>
      <div style={{position: 'absolute', left: 22, right: 22, top: 726, height: 54, borderRadius: 27, background: C.moss, color: C.platinum, display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 10, fontSize: 17, fontWeight: 600, transform: `scale(${1 - 0.03 * donePress})`, filter: `brightness(${1 + donePress * 0.4})`}}>Done<ArrowRight size={18} weight="bold" /></div>
    </div>
  );
};

// ---------- Settings (SettingsView.swift) and Apple's Health sheet ----------
export const Toggle: React.FC<{k: number}> = ({k}) => <div style={{width: 63, height: 28, borderRadius: 14, background: mix('#DAD9D2', '#34C759', k), position: 'relative', flex: 'none'}}><div style={{position: 'absolute', top: 2, left: 2 + 20 * k, width: 39, height: 24, borderRadius: 12, background: '#fff', boxShadow: '0 1px 4px rgba(0,0,0,.18)'}} /></div>;
export const Group: React.FC<React.PropsWithChildren<{title?: string}>> = ({title, children}) => <div style={{marginBottom: 26}}>{title && <T size={15} w={600} c={C.muted} s={{padding: '0 16px 8px'}}>{title}</T>}<div style={{background: C.card, borderRadius: 26, padding: '0 16px'}}>{React.Children.map(children, (c, i) => <>{i > 0 && <Rule />}{c}</>)}</div></div>;
const line: React.CSSProperties = {minHeight: 52, display: 'flex', alignItems: 'center', justifyContent: 'space-between', fontSize: 17};
export const Settings: React.FC<{note?: number}> = ({note = 0}) => (
  <div style={{padding: '18px 20px'}}>
    <div style={{height: 44, display: 'flex', alignItems: 'center', justifyContent: 'flex-end', position: 'relative', marginBottom: 20}}><T size={17} w={600} s={{position: 'absolute', left: 0, right: 0, textAlign: 'center'}}>Settings</T><div style={{height: 44, padding: '0 17px', borderRadius: 22, background: C.moss, color: C.platinum, display: 'grid', placeItems: 'center', fontSize: 17, fontWeight: 600}}>Done</div></div>
    <Group title="Health data"><div style={line}><span>Source</span><span style={{color: C.muted}}>Apple Health</span></div><div style={{...line, color: C.moss}}>Switch to sample data</div><div style={{padding: '12px 0', margin: '0 -16px', paddingLeft: 16, paddingRight: 16, background: `rgba(197,213,152,${0.55 * note})`, borderRadius: '0 0 26px 26px'}}><T size={13} c={mix(C.muted, C.ink, note)}>Read-only. Manage access in Health → Profile → Apps and Services → Doula.</T></div></Group>
    <Group title="You"><div style={line}>Sam Rivera</div><div style={{...line, color: C.moss}}>Choose what calms you again</div></Group>
    <Group title="Calendar"><div style={{...line, color: C.moss}}>Open calendar</div><div style={line}><span>Calendar</span><span style={{color: C.muted, display: 'flex', alignItems: 'center', gap: 4}}>Work <CaretRight size={14} /></span></div></Group>
  </div>
);
/** Apple's own permission sheet for the types HealthStore.swift asks to read, with the app's usage text. */
export const HealthAsk: React.FC<{on: (i: number) => number; allow?: number}> = ({on, allow = 0}) => (
  <div style={{position: 'absolute', inset: 0, background: '#F4F3ED', padding: '58px 16px 0'}}>
    <div style={{display: 'flex', justifyContent: 'space-between', height: 44}}><Round><X size={18} weight="bold" /></Round><div style={{height: 44, padding: '0 18px', borderRadius: 22, background: mix('#D9D8D0', '#2F6FED', allow), color: '#fff', display: 'grid', placeItems: 'center', fontSize: 17, fontWeight: 600}}>Allow</div></div>
    <div style={{textAlign: 'center', padding: '16px 14px 18px'}}><div style={{width: 58, height: 58, borderRadius: 15, background: '#fff', margin: '0 auto 12px', display: 'grid', placeItems: 'center', boxShadow: '0 1px 5px rgba(0,0,0,.08)'}}><Heart size={34} weight="fill" color="#FF3B5C" /></div><T size={24} w={700}>Health</T><T size={15} s={{marginTop: 6}}>“Doula” would like to access your Health data.</T></div>
    <T size={13} c={C.muted} s={{padding: '0 16px 8px'}}>Allow “Doula” to read</T>
    <div style={{background: '#fff', borderRadius: 26, padding: '0 16px'}}>{['Blood Oxygen', 'Heart Rate', 'Heart Rate Variability', 'Resting Heart Rate', 'Sleep', 'Steps', 'Workouts'].map((l, i) => <div key={l} style={{...line, borderTop: i ? '0.7px solid #E4E3DB' : undefined}}><span style={{display: 'flex', gap: 10, alignItems: 'center'}}>{l}</span><Toggle k={on(i)} /></div>)}</div>
    <T size={13} c={C.muted} s={{padding: '10px 16px'}}>App explanation: Doula uses heart rate, resting heart rate, heart rate variability, steps, sleep and blood oxygen to show your wellness trends on this iPhone.</T>
  </div>
);

// ---------- the pieces around the flow ----------
/** ProposalView.swift once a meeting can't move: the fallback card. */
export const Fallback: React.FC<{title: string; prep?: string; recover?: string; press?: number}> = ({title, prep, recover, press = 0}) => (
  <div style={{height: '100%', position: 'relative'}}>
    <div style={{position: 'absolute', left: 0, right: 0, top: 72, padding: 20, display: 'flex', flexDirection: 'column', gap: 16}}>
      <Serif size={28} c={C.moss}>Protect your week</Serif>
      <T size={17} c={C.muted} s={{display: 'flex', gap: 8, alignItems: 'center'}}><CalendarBlank size={20} />Work</T>
      <Card>{prep && <T size={17}>Prep: {title} · {prep}</T>}{recover && <T size={17}>Recover after {title} · {recover}</T>}<Pill label="Add to Calendar" press={press} /></Card>
    </div>
    <div style={{position: 'absolute', left: 16, top: 16, height: 44, padding: '0 17px', borderRadius: 22, background: 'rgba(255,255,255,.88)', boxShadow: '0 2px 10px rgba(34,37,28,.10)', display: 'grid', placeItems: 'center', fontSize: 17, fontWeight: 500, color: C.moss}}>Close</div>
  </div>
);
/** A day in the calendar, drawn like DayTimeline.swift. show(i) fades single rows in. */
export const DayPage: React.FC<{day: string; rows: Row[]; label?: string; show?: (i: number) => number; hot?: string; note?: React.ReactNode}> = ({day, rows, label = 'Just added', show = () => 1, hot, note}) => (
  <div style={{position: 'absolute', inset: 0, padding: '76px 20px 0'}}>
    <Serif size={34} s={{marginBottom: 16}}>{day}</Serif>{note}
    <div style={{display: 'flex', flexDirection: 'column', gap: 6}}>{rows.map((r, i) => { const k = show(i), isHot = r.title === hot; return (
      <div key={r.a} style={{display: 'flex', gap: 12, opacity: clamp(k * 1.5), transform: `scale(${lerp(0.88, 1, k)})`, transformOrigin: '60% 50%', height: r.new ? 62 * clamp(k * 1.2) : undefined}}>
        <div style={{width: 52, textAlign: 'right', color: C.muted, ...num}}><T size={15} w={600}>{r.a}</T><T size={12}>{r.b}</T></div>
        <div style={{flex: 1, borderRadius: 14, padding: '11px 12px', background: r.new ? C.olive : isHot ? '#F2D5C7' : C.card, color: isHot ? C.most : C.ink}}><T size={17} w={600}>{r.title}</T>{r.new && <T size={12} w={600} s={{marginTop: 2}}>{label}</T>}</div></div>); })}</div>
  </div>
);
/** The mail draft "Ask to move" opens (NotificationActions.swift). typed: 0…1 */
export const Mail: React.FC<{title: string; to: string; slot: string; typed?: number; send?: number}> = ({title, to, slot, typed = 1, send = 0}) => {
  const body = `Hi,\n\nWould it work to move "${title}" to ${slot}? My week is packed with back-to-back sessions.\n\nThanks!`, row: React.CSSProperties = {display: 'flex', gap: 7, minHeight: 46, alignItems: 'center', borderBottom: `0.7px solid ${C.line}`, fontSize: 17};
  return (
    <div style={{padding: '14px 18px', background: '#fff', height: '100%'}}>
      <div style={{display: 'flex', justifyContent: 'space-between', height: 44}}><Round><X size={18} weight="bold" /></Round><div style={{width: 44, height: 44, borderRadius: 44, background: '#2F6FED', display: 'grid', placeItems: 'center', transform: `scale(${1 - 0.1 * send})`}}><ArrowUpRight size={21} weight="bold" color="#fff" style={{transform: 'rotate(-45deg)'}} /></div></div>
      <T size={26} w={700} s={{margin: '12px 0 8px', lineHeight: 1.2}}>Could we move {title}?</T>
      <div style={row}><span style={{color: '#8b8c84'}}>To:</span><span style={{background: '#E4ECFB', color: '#2F6FED', borderRadius: 8, padding: '3px 9px'}}>{to}</span></div>
      <div style={row}><span style={{color: '#8b8c84'}}>Subject:</span>Could we move {title}?</div>
      <T size={17} s={{whiteSpace: 'pre-wrap', marginTop: 16, lineHeight: 1.36}}>{body.slice(0, Math.round(body.length * clamp(typed)))}</T>
    </div>
  );
};
/** The iPhone's home screen with Doula on it. */
export const Springboard: React.FC<{k?: number; press?: number; open?: number}> = ({k = 1, press = 0, open = 0}) => (
  <div style={{position: 'absolute', inset: 0, background: 'linear-gradient(165deg,#A9B988,#5F7445 60%,#3D4D2C)'}}>
    {Array.from({length: 15}, (_, i) => i !== 5 && <div key={i} style={{position: 'absolute', left: 30 + (i % 4) * 92, top: 88 + Math.floor(i / 4) * 104, width: 66, height: 66, borderRadius: 17, background: 'rgba(255,255,255,.2)'}} />)}
    {[0, 1, 2, 3].map((i) => <div key={i} style={{position: 'absolute', left: 30 + i * 92, bottom: 36, width: 66, height: 66, borderRadius: 17, background: 'rgba(255,255,255,.26)'}} />)}
    <div style={{position: 'absolute', left: 122, top: 192, width: 66, textAlign: 'center', color: '#fff', opacity: 1 - open}}><div style={{transform: `scale(${k * (1 - 0.1 * press)})`}}><AppIcon size={66} /></div><T size={12} w={500} s={{marginTop: 6}}>Doula</T></div>
  </div>
);
