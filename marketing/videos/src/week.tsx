import React from 'react';
import {Abs, C, SANS, DISPLAY, clamp, lerp} from './lib';
import {Kind, kinds} from './props';

/** [day 0-4, top 0-1, height 0-1, kind] */
export type WE = [number, number, number, Kind?];
const D = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
type Mover = {from: [number, number]; to: [number, number]; h: number; k: number; label?: string};
/** One working week as five columns. `mover` lifts an event out of one day and sets it down in another. */
export const WeekStrip: React.FC<{y: number; h?: number; label?: string; k?: number; events: WE[]; mover?: Mover; dim?: number; x?: number; w?: number; days?: boolean; show?: (i: number) => number}> = ({y, h = 320, label, k = 1, events, mover, dim = 0, x = 80, w = 880, days = true, show}) => {
  const cw = w / 5, g = 12, top = (label ? 66 : 0) + (days ? 46 : 0);
  const box = (d: number, a: number, hh: number) => ({left: d * cw + g / 2, top: top + a * h, width: cw - g, height: hh * h});
  let m = null;
  if (mover) {
    const {from, to, k: q} = mover, a = box(from[0], from[1], mover.h), b = box(to[0], to[1], mover.h), lift = Math.sin(Math.PI * clamp(q)), done = q > 0.92;
    const c = kinds[done ? 'calm' : 'hot'];
    m = <>
      <div style={{position: 'absolute', ...a, borderRadius: 14, border: `4px dashed ${C.hotLine}`, opacity: clamp(q * 4) * 0.55, boxSizing: 'border-box'}} />
      <div style={{position: 'absolute', ...a, left: lerp(a.left, b.left, q), top: lerp(a.top, b.top, q) - lift * 90, background: c.bg, borderRadius: 14, borderLeft: `9px solid ${c.bar}`, boxSizing: 'border-box', transform: `scale(${1 + lift * 0.16}) rotate(${-lift * 5}deg)`, boxShadow: `0 ${lift * 34}px ${lift * 50}px rgba(34,37,28,.28)`, zIndex: 5}} />
    </>;
  }
  return (
    <Abs x={x} y={y} w={w} h={top + h} s={{opacity: k, transform: `translateY(${(1 - k) * 160}px)`}}>
      {label && <div style={{position: 'absolute', left: 6, top: 0, fontFamily: DISPLAY, fontWeight: 540, fontSize: 46, letterSpacing: '-0.022em', color: C.ink}}>{label}</div>}
      {D.map((d, i) => <React.Fragment key={d}>
        {days && <div style={{position: 'absolute', left: i * cw, top: label ? 66 : 0, width: cw, textAlign: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 32, color: C.muted}}>{d}</div>}
        <div style={{position: 'absolute', left: i * cw + g / 2, top, width: cw - g, height: h, borderRadius: 16, background: '#F1F1E8'}} />
      </React.Fragment>)}
      {events.map(([d, a, hh, kind = 'plain'], i) => { const c = kind === 'plain' ? {bg: '#D3DBBE', bar: C.moss} : kinds[kind], s = show?.(i) ?? 1; return <div key={i} style={{position: 'absolute', ...box(d, a, hh), background: c.bg, borderRadius: 14, borderLeft: `9px solid ${c.bar}`, boxSizing: 'border-box', opacity: (kind === 'hot' || kind === 'calm' ? 1 : 1 - dim) * clamp(s * 2), transform: `scale(${lerp(0.6, 1, s)})`}} />; })}
      {m}
    </Abs>
  );
};
