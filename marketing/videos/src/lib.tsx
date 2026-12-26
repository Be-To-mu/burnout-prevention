import React, {createContext, useContext} from 'react';
import {useCurrentFrame, useVideoConfig} from 'remotion';
import timing from './timing.json';

/** Doula's own tokens, from App/Views/Theme.swift. */
export const C = {
  platinum: '#F9F8F2', black: '#22251C', granite: '#95978E', olive: '#C5D598', card: '#FFFEFB', ink: '#22251C',
  muted: '#64655B', line: '#DEDFD4', pale: '#E7EBD9', moss: '#374729', calm: '#485931', stress: '#90462A',
  most: '#7A2E1C', attention: '#A65A3C', sleep: '#565D80', oxygen: '#35696C',
  hot: '#F2D5C7', hotLine: '#C4684A', ember: '#E98B66', night: '#191C16', mossDeep: '#283822', lime: '#DFE9BD',
};
/** The brand's own voice: end card, captions and illustrations. */
export const DISPLAY = "'Urbanist Variable', sans-serif";
/** The app's title font (New York on iPhone). Only inside app screens. */
export const APPSERIF = "'Source Serif 4 Variable', serif";
export const SANS = "'Inter Variable', Inter, sans-serif";

// ---------- time ----------
export const clamp = (x: number, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const lerp = (a: number, b: number, k: number) => a + (b - a) * k;
export const ease = {
  out: (x: number) => 1 - Math.pow(1 - x, 4),
  in: (x: number) => x * x * x,
  inOut: (x: number) => (x < 0.5 ? 8 * x ** 4 : 1 - Math.pow(-2 * x + 2, 4) / 2),
  soft: (x: number) => x * x * (3 - 2 * x),
  lin: (x: number) => x,
};
/** 0→1 over `dur` seconds from `start`. */
export const go = (t: number, start: number, dur = 0.5, e: (x: number) => number = ease.out) => e(clamp((t - start) / dur));
/** 0→1 with a physical settle. Lower z overshoots more. */
export const spring = (t: number, start: number, w = 15, z = 0.72) => {
  const x = t - start;
  if (x <= 0) return 0;
  const d = w * Math.sqrt(1 - z * z);
  return 1 - Math.exp(-z * w * x) * (Math.cos(d * x) + ((z * w) / d) * Math.sin(d * x));
};
/** A decaying wobble, for things that get bumped. */
export const wobble = (t: number, start: number, f = 9, decay = 6) => (t < start ? 0 : Math.sin((t - start) * f * Math.PI) * Math.exp(-(t - start) * decay));
export const rand = (n: number) => { const x = Math.sin(n * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); };
export const mix = (a: string, b: string, k: number) => {
  const p = (h: string) => (h[0] === '#' ? [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16)) : h.match(/\d+/g)!.map(Number));
  const [x, y] = [p(a), p(b)];
  return `rgb(${x.map((v, i) => Math.round(lerp(v, y[i], clamp(k)))).join(',')})`;
};

// ---------- the script's own clock ----------
type Word = [string, number, number];
export type Line = {text: string; hook: boolean; words: Word[]};
/** Straight quotes in the scripts, proper ones on screen. */
export const curly = (s: string) => s.replace(/^'/, '‘').replace(/'/g, '’');
export type Tm = {name: string; beat: number; reveal: number; voEnd: number; logo: number; end: number; lines: Line[]; voice: boolean};
export const TIMING = timing as unknown as Record<string, Tm>;
const norm = (s: string) => s.toLowerCase().replace(/[^a-z0-9'-]/g, '').replace(/^'|'$/g, '');
export type At = (word: string, nth?: number, edge?: 0 | 1) => number;
/** When a word is spoken. nth counts repeats across the whole script. */
export const atFor = (tm: Tm): At => (word, nth = 0, edge = 0) => {
  const hits = tm.lines.flatMap((l) => l.words).filter((w) => norm(w[0]) === norm(word));
  if (!hits[nth]) throw new Error(`"${word}" #${nth} is not in ${tm.name}`);
  return hits[nth][1 + edge] as number;
};
export const TmCtx = createContext<{tm: Tm; by: number}>({tm: Object.values(TIMING)[0], by: 0});
export const TmProvider: React.FC<React.PropsWithChildren<{value: Tm}>> = ({value, children}) => <TmCtx.Provider value={{tm: value, by: 0}}>{children}</TmCtx.Provider>;
/** t, at(), R and L all count from the start of the current <Local>. */
export const useVid = () => {
  const {tm, by} = useContext(TmCtx), f = useCurrentFrame(), {fps} = useVideoConfig(), a = atFor(tm);
  return {t: f / fps - by, tm, at: ((w, n, e) => a(w, n, e) - by) as At, beat: tm.beat, R: tm.reveal - by, L: tm.logo - by};
};

// ---------- layout ----------
export const Abs: React.FC<React.PropsWithChildren<{x?: number; y?: number; w?: number | string; h?: number | string; s?: React.CSSProperties}>> = ({x = 0, y = 0, w, h, s, children}) => (
  <div style={{position: 'absolute', left: x, top: y, width: w, height: h, ...s}}>{children}</div>
);
export const Fill: React.FC<React.PropsWithChildren<{s?: React.CSSProperties}>> = ({s, children}) => <div style={{position: 'absolute', inset: 0, ...s}}>{children}</div>;
/** Show children only between two moments (saves drawing what is off stage). */
export const When: React.FC<React.PropsWithChildren<{from?: number; to?: number}>> = ({from = -1, to = 1e9, children}) => {
  const {t} = useVid();
  return t >= from && t < to ? <>{children}</> : null;
};

// ---------- words ----------
type SayProps = {
  /** Which lines of the script, by index. */ lines: number[];
  color?: string; mark?: string; size?: number; x?: number; y?: number; w?: number; align?: 'left' | 'center';
  /** Words that get the highlighter as they are spoken. */ hi?: string[];
  /** Show every word from the first frame (hooks), otherwise words land as they are spoken. */ whole?: boolean;
  out?: number; dim?: number; outTo?: 'up' | 'fade';
};
/** Script text, locked to the narration word by word. */
export const Say: React.FC<SayProps> = ({lines, color = C.ink, mark = C.olive, size = 103, x = 80, y = 236, w = 920, align = 'left', hi = [], whole, out = 1e9, dim = 0.3, outTo = 'up'}) => {
  const {t, tm} = useVid();
  if (t > out + 0.35) return null;
  const o = go(t, out, 0.3, ease.in);
  return (
    <div style={{position: 'absolute', zIndex: 20, left: x, top: y, width: w, fontFamily: DISPLAY, fontWeight: 520, fontSize: size, lineHeight: 1.03, letterSpacing: '-0.022em', color, textAlign: align,
      opacity: 1 - o, transform: outTo === 'up' ? `translateY(${-70 * o}px)` : undefined}}>
      {lines.map((li, i) => {
        const l = tm.lines[li], next = tm.lines[lines[i + 1]];
        const start = l.words[0][1];
        const lead = whole && i > 0 ? lerp(dim, 1, go(t, start - 0.08, 0.18)) : 1;
        const past = next && !whole ? lerp(1, 0.42, go(t, next.words[0][1] - 0.05, 0.3)) : 1;
        return (
          <div key={li} style={{opacity: lead * past, marginTop: i ? size * 0.1 : 0}}>
            {l.words.map(([word, a, b], j) => {
              const k = whole ? 1 : go(t, a - 0.06, 0.26);
              const m = hi.includes(norm(word)) ? go(t, a - 0.02, Math.max(0.22, b - a), ease.inOut) : 0;
              const hop = whole ? Math.sin(Math.PI * clamp((t - a + 0.04) / 0.26)) * -size * 0.05 : 0;
              return (
                <React.Fragment key={j}>
                  <span style={{display: 'inline-block', position: 'relative', opacity: k, transform: `translateY(${(1 - k) * size * 0.42 + hop}px)`}}>
                    {m > 0 && <span style={{position: 'absolute', left: -size * 0.07, right: -size * 0.07, top: '16%', bottom: '4%', background: mark, borderRadius: size * 0.1, transform: `scaleX(${m})`, transformOrigin: 'left', zIndex: 0}} />}
                    <span style={{position: 'relative', zIndex: 1}}>{curly(word)}</span>
                  </span>{' '}
                </React.Fragment>
              );
            })}
          </div>
        );
      })}
    </div>
  );
};
/** On-screen text with no voice-over: lines land at given times. */
export const Type: React.FC<{items: {text: string; at: number; hi?: string[]; /** Visible at this opacity from the first frame, lit at `at`. */ ghost?: number; mark?: string}[]; out?: number; size?: number; x?: number; y?: number; w?: number; color?: string; mark?: string; align?: 'left' | 'center'; stagger?: number}> = ({items, out = 1e9, size = 112, x = 80, y = 236, w = 920, color = C.ink, mark = C.olive, align = 'left', stagger = 0.055}) => {
  const {t} = useVid();
  if (t > out + 0.35) return null;
  const o = go(t, out, 0.3, ease.in);
  return (
    <div style={{position: 'absolute', zIndex: 20, left: x, top: y, width: w, fontFamily: DISPLAY, fontWeight: 520, fontSize: size, lineHeight: 1.03, letterSpacing: '-0.022em', color, textAlign: align, opacity: 1 - o, transform: `translateY(${-70 * o}px)`}}>
      {items.map((it, i) => (
        <div key={i} style={{marginTop: i ? size * 0.1 : 0, opacity: it.ghost ? lerp(it.ghost, 1, go(t, it.at, 0.18)) : 1}}>
          {it.text.split(' ').map((word, j) => {
            const a = it.at + j * stagger, k = it.at <= 0 || it.ghost ? 1 : go(t, a, 0.32);
            const m = it.hi?.includes(norm(word)) ? go(t, a + 0.22, 0.32, ease.inOut) : 0;
            return (
              <React.Fragment key={j}>
                <span style={{display: 'inline-block', position: 'relative', opacity: k, transform: `translateY(${(1 - k) * size * 0.42}px)`}}>
                  {m > 0 && <span style={{position: 'absolute', left: -size * 0.07, right: -size * 0.07, top: '16%', bottom: '4%', background: it.mark ?? mark, borderRadius: size * 0.1, transform: `scaleX(${m})`, transformOrigin: 'left'}} />}
                  <span style={{position: 'relative'}}>{word}</span>
                </span>{' '}
              </React.Fragment>
            );
          })}
        </div>
      ))}
    </div>
  );
};
