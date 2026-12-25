import React from 'react';
import {Calendar, Check, CheckCircle2, Heart, Moon, X} from 'lucide-react';
import {Img, staticFile} from 'remotion';
import {Abs, C, Fill, SANS, SERIF, clamp, ease, go, lerp, mix, rand, spring, useVid} from './lib';
import {Stones} from './brand';

/** Everything below is laid out in iOS points and copies the wording and spacing of the SwiftUI views in App/Views. */
export const PW = 390, PH = 844;

export const Phone: React.FC<React.PropsWithChildren<{x: number; y: number; z?: number; rx?: number; ry?: number; rz?: number; dark?: boolean; time?: string; bg?: string; o?: number; bar?: boolean; /** Hide scrolled content behind the status bar. */ cover?: boolean; overlay?: React.ReactNode}>> =
  ({x, y, z = 2.05, rx = 0, ry = 0, rz = 0, dark, time = '14:52', bg = C.platinum, o = 1, bar = true, cover = true, overlay, children}) => (
    <div style={{position: 'absolute', left: x, top: y, width: (PW + 24) * z, height: (PH + 24) * z, opacity: o, transform: `perspective(2600px) rotateX(${rx}deg) rotateY(${ry}deg) rotateZ(${rz}deg)`, transformOrigin: '50% 40%'}}>
      <div style={{zoom: z, width: PW + 24, height: PH + 24, position: 'relative'}}>
        <div style={{position: 'absolute', left: -2.5, top: 150, width: 4, height: 54, background: '#3b3e34', borderRadius: 2}} />
        <div style={{position: 'absolute', left: -2.5, top: 216, width: 4, height: 54, background: '#3b3e34', borderRadius: 2}} />
        <div style={{position: 'absolute', right: -2.5, top: 180, width: 4, height: 84, background: '#3b3e34', borderRadius: 2}} />
        <div style={{position: 'absolute', inset: 0, borderRadius: 66, background: 'linear-gradient(135deg,#5b5f52,#23261d 22%,#16180f 78%,#4a4e42)', boxShadow: '0 34px 60px rgba(34,37,28,.26), 0 8px 18px rgba(34,37,28,.18)'}} />
        <div style={{position: 'absolute', inset: 3, borderRadius: 63, background: '#0c0d09'}} />
        <div style={{position: 'absolute', inset: 12, borderRadius: 54, overflow: 'hidden', background: bg, fontFamily: SANS, color: C.ink}}>
          {children}
          {bar && cover && <div style={{position: 'absolute', left: 0, right: 0, top: 0, height: 60, background: `linear-gradient(${bg} 86%, transparent)`}} />}
          {bar && <StatusBar dark={dark} time={time} />}
          <div style={{position: 'absolute', left: PW / 2 - 60, top: 11, width: 120, height: 35, borderRadius: 20, background: '#0c0d09'}} />
          <div style={{position: 'absolute', left: PW / 2 - 67, bottom: 8, width: 134, height: 5, borderRadius: 3, background: dark ? 'rgba(255,255,255,.7)' : C.ink}} />
          {overlay}
        </div>
      </div>
    </div>
  );
const StatusBar: React.FC<{dark?: boolean; time: string}> = ({dark, time}) => {
  const c = dark ? '#fff' : C.ink;
  return (
    <div style={{position: 'absolute', left: 0, right: 0, top: 0, height: 54, color: c, fontWeight: 600, fontSize: 17}}>
      <div style={{position: 'absolute', left: 48, top: 18}}>{time}</div>
      <svg style={{position: 'absolute', right: 32, top: 22}} width={68} height={14} viewBox="0 0 68 14" fill={c}>
        {[0, 1, 2, 3].map((i) => <rect key={i} x={i * 4.7} y={9 - i * 2.8} width={3} height={4 + i * 2.8} rx={1} />)}
        <path d="M29 3.2c2.9 0 5.5 1.1 7.4 3l1.3-1.4A12.4 12.4 0 0 0 29 1.2c-3.4 0-6.4 1.3-8.7 3.6l1.3 1.4a10.500 10.500 0 0 1 7.400-3zM29 7.400c1.700 0 3.200.700 4.400 1.700l1.300-1.400a8.400 8.400 0 0 0-11.400 0l1.300 1.400A6.500 6.500 0 0 1 29 7.400zM29 13l2.600-2.700a3.700 3.700 0 0 0-5.200 0z" />
        <rect x={43} y={1} width={21} height={11.500} rx={3.500} fill="none" stroke={c} opacity={0.4} /><rect x={44.700} y={2.700} width={15} height={8} rx={2} /><rect x={65} y={5} width={1.600} height={4} rx={0.800} opacity={0.5} />
      </svg>
    </div>
  );
};

export const Card: React.FC<React.PropsWithChildren<{s?: React.CSSProperties}>> = ({s, children}) => (
  <div style={{background: C.card, border: `0.7px solid ${C.line}`, borderRadius: 22, padding: 17, ...s}}>{children}</div>
);
export const Btn: React.FC<{label: string; quiet?: boolean; press?: number}> = ({label, quiet, press = 0}) => (
  <div style={{display: 'inline-flex', alignItems: 'center', height: 44, padding: '0 18px', borderRadius: 22, background: quiet ? C.pale : C.moss, color: quiet ? C.moss : C.platinum, fontWeight: 600, fontSize: 15, transform: `scale(${1 - 0.07 * press})`, filter: press ? `brightness(${1 + press * (quiet ? -0.08 : 0.35)})` : undefined}}>{label}</div>
);
export const Title: React.FC<React.PropsWithChildren<{size?: number; s?: React.CSSProperties}>> = ({size = 28, s, children}) => (
  <div style={{fontFamily: SERIF, fontWeight: 500, fontSize: size, letterSpacing: '-0.03em', lineHeight: 1.08, fontVariationSettings: "'opsz' 40", ...s}}>{children}</div>
);
/** 0→1→0 around a tap. */
export const pressAt = (t: number, at: number) => (t < at - 0.09 ? 0 : t < at ? (t - at + 0.09) / 0.09 : clamp(1 - (t - at) / 0.16));
/** A fingertip that glides in, presses at `at`, and leaves. Coordinates are in the parent's units. */
export const Tap: React.FC<{at: number; x: number; y: number; from?: [number, number]; size?: number; color?: string}> = ({at, x, y, from = [90, 190], size = 46, color = 'rgba(34,37,28,.32)'}) => {
  const {t} = useVid();
  if (t < at - 0.62 || t > at + 0.5) return null;
  const k = go(t, at - 0.6, 0.5), p = pressAt(t, at), o = go(t, at - 0.6, 0.2) * (1 - go(t, at + 0.18, 0.25)), ring = go(t, at, 0.45);
  return (
    <div style={{position: 'absolute', left: x + from[0] * (1 - k), top: y + from[1] * (1 - k), zIndex: 50}}>
      {t > at && <div style={{position: 'absolute', width: size, height: size, left: -size / 2, top: -size / 2, borderRadius: size, border: `2px solid ${color}`, opacity: 1 - ring, transform: `scale(${1 + ring * 1.3})`}} />}
      <div style={{position: 'absolute', width: size, height: size, left: -size / 2, top: -size / 2, borderRadius: size, background: color, border: '1.500px solid rgba(255,255,255,.85)', opacity: o, transform: `scale(${1.12 - 0.3 * p})`, boxShadow: '0 4px 14px rgba(0,0,0,.18)'}} />
    </div>
  );
};

// ---------- home timeline (HomeTimelineView.swift) ----------
export type Block = {a: number; b: number; title: string};
export const DAY: Block[] = [{a: 9, b: 9.5, title: 'Standup'}, {a: 10, b: 11, title: 'Planning'}, {a: 11.5, b: 12, title: '1:1'}, {a: 14, b: 15, title: 'Client call'}, {a: 16, b: 16.500, title: 'Review'}];
const bump = (h: number, c: number, w: number) => Math.exp(-(((h - c) / w) ** 2));
/** A synthetic day: usual is 0, the client call peaks, recovery dips below. */
export const level = (h: number, spike = 1) =>
  0.16 * Math.sin(h * 5.1) + 0.12 * Math.sin(h * 11.3 + 1) + 0.09 * Math.sin(h * 23 + 2) + 0.5 * bump(h, 10.5, 0.42) + 2.35 * spike * bump(h, 14.52, 0.36) - 0.95 * bump(h, 12.9, 0.55) - 0.8 * bump(h, 17.3, 0.7) - 0.3 * bump(h, 8.2, 0.5);
const tone = (l: number) => (l >= 0 ? mix(C.moss, C.stress, l / 1.5) : mix(C.moss, C.oxygen, -l / 1.5));

export const HomeGraph: React.FC<{w: number; h: number; from?: number; to?: number; draw?: number; pick?: number; blocks?: Block[]; spike?: number; peakAt?: number}> =
  ({w, h, from = 8, to = 18, draw = 1, pick = 0, blocks = DAY, spike = 1, peakAt = 14.52}) => {
    const ph = h - 20, X = (x: number) => ((x - from) / (to - from)) * w, hi = 3, lo = -1.900, Y = (l: number) => 6 + ((hi - clamp(l, lo, hi)) / (hi - lo)) * (ph - 12), z = Y(0);
    const N = 170, end = from + (to - from) * draw, pts = Array.from({length: N + 1}, (_, i) => from + ((to - from) * i) / N).filter((x) => x <= end + 0.001);
    const bands: [number, number, string, number][] = [[0.700, 1, C.attention, 0.160], [1, 1.645, C.stress, 0.100], [1.645, 9, C.most, 0.060], [-1, -0.700, C.oxygen, 0.070], [-1.645, -1, C.oxygen, 0.110], [-9, -1.645, C.oxygen, 0.160]];
    const peakOn = clamp((end - peakAt) * 8), px = X(peakAt), py = Y(level(peakAt, spike)), m = blocks.find((b) => b.a <= peakAt && peakAt < b.b);
    return (
      <svg width={w} height={h} viewBox={`0 0 ${w} ${h}`} style={{display: 'block', overflow: 'visible'}}>
        <rect width={w} height={z} fill={C.stress} opacity={0.035} /><rect y={z} width={w} height={ph - z} fill={C.oxygen} opacity={0.035} />
        {bands.map(([a, b, c, o], i) => { const y0 = Math.max(0, Y(b)), y1 = Math.min(ph, Y(a)); return <rect key={i} y={y0} width={w} height={Math.max(0, y1 - y0)} fill={c} opacity={o} />; })}
        {blocks.map((b, i) => <rect key={i} x={X(b.a)} width={X(b.b) - X(b.a)} height={ph} rx={3} fill={C.pale} opacity={0.95} />)}
        <line x1={0} x2={w} y1={z} y2={z} stroke={C.moss} strokeOpacity={0.18} strokeWidth={0.7} strokeDasharray="3 4" />
        {[9, 12, 15, 18].filter((x) => x > from && x < to).map((x) => <text key={x} x={X(x)} y={h - 5} textAnchor="middle" fontSize={11} fill={C.muted} fontFamily={SANS}>{String(x).padStart(2, '0')}:00</text>)}
        {[7, 2.2].map((sw) => pts.slice(1).map((x, i) => { const a = level(pts[i], spike), b = level(x, spike); return <line key={sw + '-' + i} x1={X(pts[i])} y1={Y(a)} x2={X(x)} y2={Y(b)} stroke={tone((a + b) / 2)} strokeWidth={sw} strokeLinecap="round" opacity={sw > 3 ? 0.12 : 1} />; }))}
        {pick > 0 && m && <>
          <rect x={X(m.a) + 0.5} y={0.5} width={X(m.b) - X(m.a) - 1} height={ph - 1} rx={3} fill="none" stroke={C.calm} strokeOpacity={0.7 * pick} strokeWidth={1.4} />
          <circle cx={px} cy={py} r={7 + (1 - pick) * 14} fill="none" stroke={C.stress} strokeWidth={1.500} opacity={pick} />
        </>}
        {peakOn > 0 && <g opacity={peakOn}>
          <circle cx={px} cy={py} r={10} fill={C.stress} opacity={0.18} /><circle cx={px} cy={py} r={3.500} fill={C.stress} />
          <text x={px + 14} y={Math.max(10, py - 8)} fontSize={12} fontWeight={600} fill={C.stress} fontFamily={SANS}>14:31</text>
        </g>}
        {draw < 1 && <circle cx={X(end)} cy={Y(level(end, spike))} r={4.500} fill={C.ink} />}
      </svg>
    );
  };
const Tile: React.FC<{v: string; l: string; c: string}> = ({v, l, c}) => (
  <div style={{flex: 1, background: C.card, borderRadius: 14, padding: 10}}><div style={{fontSize: 17, fontWeight: 600, color: c, fontVariantNumeric: 'tabular-nums'}}>{v}</div><div style={{fontSize: 12, color: C.muted, marginTop: 3}}>{l}</div></div>
);
export const HomeScreen: React.FC<{draw?: number; pick?: number; tiles?: number; spike?: number}> = ({draw = 1, pick = 0, tiles = 1, spike = 1}) => (
  <div style={{padding: '66px 20px 0'}}>
    <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 16}}>
      <Title size={38}>Doula</Title>
      <span style={{color: C.calm, fontSize: 12, fontWeight: 500, display: 'flex', alignItems: 'center', gap: 5}}><i style={{width: 5, height: 5, borderRadius: 5, background: C.calm}} />Apple Health</span>
    </div>
    <div style={{background: C.card, borderRadius: 25, padding: '12px 16px', border: `0.7px solid rgba(55,71,41,.06)`}}>
      <div style={{display: 'flex', justifyContent: 'space-between', fontSize: 12, fontWeight: 600, padding: '4px 0 8px'}}><span style={{color: C.stress}}>↑ Stressed</span><span style={{color: C.muted, fontSize: 13}}>Now</span></div>
      <HomeGraph w={318} h={330} draw={draw} pick={pick} spike={spike} />
      <div style={{fontSize: 12, fontWeight: 600, color: C.oxygen, padding: '6px 0 2px'}}>↓ Recovery</div>
    </div>
    <div style={{display: 'flex', gap: 8, marginTop: 14, opacity: tiles}}>
      <Tile v="3h 30m" l="Meetings" c={C.calm} /><Tile v="40m" l="Active" c={C.muted} /><Tile v="1" l="Peaks" c={C.stress} /><Tile v="1h 50m" l="Recovery" c={C.oxygen} />
    </div>
    <div style={{background: C.card, borderRadius: 16, padding: '12px 14px', marginTop: 12, opacity: tiles}}>
      <div style={{display: 'flex', alignItems: 'baseline', gap: 8, color: C.most, fontWeight: 600, fontSize: 15}}><i style={{width: 9, height: 9, borderRadius: 9, background: C.most}} />Most stressful<span style={{marginLeft: 'auto', color: C.muted, fontWeight: 500, fontSize: 12}}>1 peak</span></div>
      <div style={{fontSize: 15, padding: '8px 0 0 17px', color: pick > 0.5 ? C.most : C.ink, fontWeight: pick > 0.5 ? 600 : 400}}>Tuesday 14:31 · during Client call</div>
    </div>
  </div>
);

// ---------- proposal (ProposalView.swift) ----------
export const DayRow: React.FC<{a: string; b: string; title: string; fresh?: string; k?: number; style?: React.CSSProperties}> = ({a, b, title, fresh, k = 1, style}) => (
  <div style={{display: 'flex', gap: 12, alignItems: 'flex-start', ...style}}>
    <div style={{width: 46, textAlign: 'right', color: C.muted, fontVariantNumeric: 'tabular-nums'}}><div style={{fontSize: 15, fontWeight: 600}}>{a}</div><div style={{fontSize: 12}}>{b}</div></div>
    <div style={{flex: 1, borderRadius: 14, padding: 12, background: fresh ? C.olive : C.card, border: fresh ? undefined : `0.7px solid ${C.line}`, transform: `scale(${lerp(0.86, 1, k)})`, opacity: clamp(k * 1.6)}}>
      <div style={{fontSize: 17, fontWeight: 600}}>{title}</div>{fresh && <div style={{fontSize: 12, fontWeight: 600, marginTop: 2}}>{fresh}</div>}
    </div>
  </div>
);
export const ProposalScreen: React.FC<{tapAt?: number; why?: string; title?: string; when?: string; to?: string; inn?: number}> = ({tapAt = 1e9, why = 'It’s not every meeting. Client calls go with a higher heart rate for you.', title = 'Client review', when = 'Thu 14:00–15:00', to = '→ Tue 10:00–11:00', inn = 0}) => {
  const {t} = useVid(), done = spring(t, tapAt + 0.08, 14, 0.7);
  return (
    <div style={{padding: '64px 20px 0', position: 'relative'}}>
      <Title size={31} s={{color: C.moss}}>Protect your week</Title>
      <div style={{color: C.muted, fontSize: 16, display: 'flex', gap: 7, alignItems: 'center', margin: '9px 0 14px'}}><Calendar size={17} />Work</div>
      <Card s={{fontSize: 16.500, lineHeight: 1.34, marginBottom: 14, padding: 15}}>{why}</Card>
      <Card>
        <div style={{fontSize: 17, fontWeight: 600}}>{title}</div>
        <div style={{fontSize: 16.500, color: C.muted, marginTop: 7, textDecoration: done > 0.5 ? 'line-through' : undefined}}>{when}</div>
        <div style={{fontSize: 16.500, color: C.moss, marginTop: 7, fontWeight: 600}}>{to}</div>
        <div style={{marginTop: 14, display: 'grid', gap: 6}}>
          <div style={{fontSize: 14, fontWeight: 600, color: C.muted}}>Tuesday</div>
          <DayRow a="09:00" b="09:30" title="Standup" />
          <DayRow a="10:00" b="11:00" title={title} fresh={done > 0.5 ? 'Moved' : 'Proposed'} k={spring(t, inn + 0.25, 13, 0.66)} />
        </div>
        <div style={{display: 'flex', flexDirection: 'column', gap: 10, alignItems: 'flex-start', marginTop: 16}}>
          <Btn label="Move it" press={pressAt(t, tapAt)} /><Btn label="Can't move this" quiet /><Btn label="Keep it" quiet />
        </div>
      </Card>
    </div>
  );
};

// ---------- check-in sheet (NotificationCheckInView.swift) ----------
export const CheckIn: React.FC<{title: string; pick?: number; pressed?: number; choice?: number}> = ({title, pick = 0, pressed = 0, choice = 1}) => (
  <div style={{padding: '26px 24px 30px'}}>
    <X size={22} color={C.moss} style={{marginBottom: 18}} />
    <Title size={29}>How stressed did you feel?</Title>
    <div style={{fontSize: 15, color: C.muted, margin: '9px 0 22px'}}>{title}</div>
    <div style={{background: C.card, borderRadius: 16}}>
      {['Very stressed', 'A little stressed', 'Not stressed'].map((l, i) => (
        <div key={l} style={{display: 'flex', alignItems: 'center', gap: 12, height: 56, padding: '0 16px', borderTop: i ? `0.7px solid ${C.line}` : undefined, fontSize: 17, fontWeight: 500, background: i === choice ? `rgba(197,213,152,${0.75 * Math.max(pressed, pick)})` : undefined, borderRadius: i === 0 ? '16px 16px 0 0' : i === 2 ? '0 0 16px 16px' : 0}}>
          {i === choice && pick > 0.01 ? <CheckCircle2 size={22} color={C.moss} style={{transform: `scale(${pick})`}} /> : <div style={{width: 19, height: 19, borderRadius: 19, border: `1.700px solid ${C.moss}`, margin: 1.500}} />}{l}
        </div>
      ))}
    </div>
  </div>
);

// ---------- notification ----------
export const Notif: React.FC<{title: string; body: React.ReactNode; app?: 'doula' | 'chat' | 'mail'; when?: string; s?: React.CSSProperties; dark?: boolean}> = ({title, body, app = 'doula', when = 'now', s, dark}) => (
  <div style={{display: 'flex', gap: 11, alignItems: 'center', padding: '13px 15px 13px 13px', borderRadius: 24, background: dark ? 'rgba(66,70,58,.92)' : 'rgba(255,254,251,.96)', color: dark ? '#fff' : C.ink, fontFamily: SANS, boxShadow: '0 8px 26px rgba(20,22,15,.16)', ...s}}>
    <AppIcon app={app} size={40} />
    <div style={{flex: 1, minWidth: 0}}>
      <div style={{display: 'flex', justifyContent: 'space-between', fontSize: 15.500, fontWeight: 600, lineHeight: 1.25}}><span>{title}</span><span style={{fontSize: 13, fontWeight: 400, opacity: 0.55, marginLeft: 8}}>{when}</span></div>
      <div style={{fontSize: 15.500, lineHeight: 1.28, marginTop: 1}}>{body}</div>
    </div>
  </div>
);
export const AppIcon: React.FC<{app?: string; size: number}> = ({app = 'doula', size}) =>
  app === 'doula' ? <div style={{width: size, height: size, borderRadius: size * 0.24, background: '#FCF9F1', display: 'grid', placeItems: 'center', flex: 'none', boxShadow: '0 0 0 0.500px rgba(34,37,28,.12)'}}><Stones size={size * 0.78} /></div>
    : <div style={{width: size, height: size, borderRadius: size * 0.24, background: app === 'chat' ? '#5B6B86' : '#6E7F9C', display: 'grid', placeItems: 'center', flex: 'none'}}>
      {app === 'chat' ? <svg width={size * 0.58} viewBox="0 0 24 24" fill="#fff"><path d="M12 3C6.500 3 2 6.700 2 11.300c0 2.600 1.500 5 3.800 6.500-.1 1-.6 2.300-1.500 3.200 1.900-.2 3.600-1 4.700-1.900 1 .2 2 .3 3 .3 5.500 0 10-3.600 10-8.200S17.500 3 12 3z" /></svg>
        : <svg width={size * 0.6} viewBox="0 0 24 24" fill="none" stroke="#fff" strokeWidth={2}><rect x={2.500} y={5} width={19} height={14} rx={2.500} /><path d="M3 7l9 6.500L21 7" /></svg>}
    </div>;

// ---------- calendar pieces, drawn big for a small screen (video pixels, not points) ----------
export const kinds = {
  plain: {bg: C.pale, bar: C.moss, ink: C.moss}, hot: {bg: C.hot, bar: C.hotLine, ink: C.most}, calm: {bg: C.olive, bar: C.calm, ink: C.ink}, grey: {bg: '#ECECE4', bar: C.granite, ink: C.muted}, dark: {bg: '#353A2C', bar: '#6C745C', ink: '#DADDCF'},
};
export type Kind = keyof typeof kinds;
export const Ev: React.FC<{x: number; y: number; w: number; h: number; title?: string; sub?: string; kind?: Kind; size?: number; s?: React.CSSProperties; r?: number; children?: React.ReactNode}> = ({x, y, w, h, title, sub, kind = 'plain', size = 34, s, r = 18, children}) => {
  const k = kinds[kind];
  return (
    <div style={{position: 'absolute', left: x, top: y, width: w, height: h, background: k.bg, borderRadius: r, overflow: 'hidden', fontFamily: SANS, color: k.ink, ...s}}>
      <div style={{position: 'absolute', left: 0, top: 0, bottom: 0, width: Math.max(6, r * 0.42), background: k.bar}} />
      <div style={{padding: `${Math.min(h * 0.16, size * 0.55)}px 0 0 ${size * 0.8}px`, fontSize: size, fontWeight: 600, lineHeight: 1.12, letterSpacing: '-0.02em', whiteSpace: 'nowrap'}}>{title}{sub && <div style={{fontSize: size * 0.8, fontWeight: 500, opacity: 0.72, marginTop: size * 0.12}}>{sub}</div>}</div>
      {children}
    </div>
  );
};
/** Faint hour lines, so a day reads as a day. */
export const Hours: React.FC<{y: number; n?: number; gap?: number; o?: number; color?: string}> = ({y, n = 8, gap = 158, o = 1, color = C.line}) => (
  <div style={{opacity: o}}>{Array.from({length: n}, (_, i) => <div key={i} style={{position: 'absolute', left: 80, right: 0, top: y + i * gap, height: 3, background: color}} />)}</div>
);
/** A wrist watch with whatever is on its face. 460 x 860 box. */
export const Watch: React.FC<React.PropsWithChildren<{x: number; y: number; k?: number; r?: number}>> = ({x, y, k = 1, r = 0, children}) => (
  <div style={{position: 'absolute', left: x, top: y, width: 460, height: 860, transform: `scale(${k}) rotate(${r}deg)`, transformOrigin: '50% 50%'}}>
    <div style={{position: 'absolute', left: 78, top: -40, width: 304, height: 300, borderRadius: 70, background: 'linear-gradient(90deg,#4c5a3a,#62734b 30%,#566641 72%,#3f4c30)', maskImage: 'linear-gradient(transparent,#000 62%)'}} />
    <div style={{position: 'absolute', left: 78, top: 600, width: 304, height: 760, borderRadius: 70, background: 'linear-gradient(90deg,#4c5a3a,#62734b 30%,#566641 72%,#3f4c30)'}} />
    <div style={{position: 'absolute', right: -16, top: 330, width: 30, height: 92, borderRadius: 14, background: 'linear-gradient(180deg,#8b8f80,#4b4f42)'}} />
    <div style={{position: 'absolute', left: 0, top: 160, width: 460, height: 540, borderRadius: 128, background: 'linear-gradient(135deg,#a9ad9d,#5d6153 40%,#3b3e34)', boxShadow: '0 50px 90px rgba(34,37,28,.32)'}} />
    <div style={{position: 'absolute', left: 14, top: 174, width: 432, height: 512, borderRadius: 116, background: '#0b0c08', overflow: 'hidden', color: '#fff', fontFamily: SANS}}>{children}</div>
  </div>
);
/** Heartbeat trace, scrolling. */
export const Ecg: React.FC<{w: number; h: number; t: number; bpm?: number; color?: string; sw?: number; amp?: number}> = ({w, h, t, bpm = 120, color = C.ember, sw = 6, amp = 1}) => {
  const f = bpm / 60, pts: string[] = [];
  for (let i = 0; i <= 160; i++) {
    const p = (((t * f + (i / 160) * 3.200) % 1) + 1) % 1;
    const v = 0.1 * Math.exp(-(((p - 0.2) / 0.05) ** 2)) - 0.14 * Math.exp(-(((p - 0.36) / 0.016) ** 2)) + Math.exp(-(((p - 0.4) / 0.018) ** 2)) - 0.3 * Math.exp(-(((p - 0.44) / 0.018) ** 2)) + 0.2 * Math.exp(-(((p - 0.64) / 0.06) ** 2));
    pts.push(`${((i / 160) * w).toFixed(1)},${(h * 0.72 - v * h * 0.6 * amp).toFixed(1)}`);
  }
  return <svg width={w} height={h} style={{display: 'block', overflow: 'visible'}}><polyline points={pts.join(' ')} fill="none" stroke={color} strokeWidth={sw} strokeLinejoin="round" strokeLinecap="round" /></svg>;
};
export const Photo: React.FC<{name: string; s?: React.CSSProperties}> = ({name, s}) => <Img src={staticFile(`photos/${name}.jpg`)} style={{width: '100%', height: '100%', objectFit: 'cover', display: 'block', ...s}} />;
export const Cursor: React.FC<{x: number; y: number; press?: number; size?: number}> = ({x, y, press = 0, size = 92}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" style={{position: 'absolute', left: x, top: y, transform: `scale(${1 - press * 0.16})`, transformOrigin: '20% 10%', filter: 'drop-shadow(0 6px 10px rgba(0,0,0,.28))', zIndex: 40}}><path d="M4 2.500l15.500 9.300-6.700 1.700-3.500 6.200z" fill={C.ink} stroke="#fff" strokeWidth={1.500} strokeLinejoin="round" /></svg>
);
export const Leaf: React.FC<{size: number}> = ({size}) => (
  <svg width={size} height={size} viewBox="0 0 24 24" style={{display: 'inline-block', verticalAlign: '-0.12em'}}><path d="M20.500 3.500C11 3.500 4.500 7.500 4.500 14c0 1.800.6 3.300 1.500 4.500C7.500 13 11 9.800 15.500 8.200 11.500 11 8.600 14.500 7.400 20c1 .6 2.200 1 3.600 1 6.500 0 9.500-7 9.500-17.500z" fill="#7F9A56" /></svg>
);
export {Check, Heart, Moon, Fill, Abs, ease, rand};
