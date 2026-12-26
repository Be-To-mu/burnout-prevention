import React from 'react';
import {Img, staticFile} from 'remotion';
import {Sparkles} from 'lucide-react';
import {Abs, C, Fill, SANS, DISPLAY, clamp, ease, go, lerp, mix, rand, spring, wobble} from './lib';
import {Face, Stones} from './brand';
import board from './videos/tetris.json';

/** The illustrated openings and story scenes. Each takes its own clock, t = 0 when it comes on. */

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

// ---------- a family feed ----------
const Hat: React.FC<{x: number; y: number; r?: number}> = ({x, y, r = 0}) => (
  <g transform={`translate(${x} ${y}) rotate(${r})`}><path d="M-92 0C-70 -110 -10 -190 70 -196C40 -150 70 -60 92 0Z" fill="#B5473A" /><rect x={-108} y={-20} width={216} height={44} rx={22} fill="#fffdf6" /><circle cx={76} cy={-196} r={30} fill="#fffdf6" /></g>
);
const Tree: React.FC<{t: number}> = ({t}) => (
  <svg viewBox="0 0 320 320" width="100%" height="100%"><rect width={320} height={320} fill="#E9DCC3" /><rect y={246} width={320} height={74} fill="#C9A57C" />
    <rect x={148} y={226} width={24} height={34} fill="#7A5A3A" />{[[160, 60, 62], [160, 104, 84], [160, 154, 106]].map(([x, y, w], i) => <path key={i} d={`M${x} ${y - 34}L${x + w} ${y + 78}H${x - w}Z`} fill={['#6F8B4E', '#5F7B42', '#516B38'][i]} />)}
    <path d="M160 6l7 15 16 2-12 11 3 16-14-8-14 8 3-16-12-11 16-2z" fill="#E7B84B" />{Array.from({length: 13}, (_, i) => <circle key={i} cx={100 + rand(i) * 120} cy={80 + rand(i + 40) * 140} r={6} fill={['#E98B66', '#F2D27A', '#fff'][i % 3]} opacity={0.55 + 0.45 * Math.sin(t * 6 + i * 2)} />)}
    <rect x={58} y={232} width={58} height={48} rx={5} fill="#B5473A" /><rect x={82} y={232} width={10} height={48} fill="#F6EBD2" /><rect x={214} y={222} width={50} height={58} rx={5} fill="#7F9A56" /><rect x={234} y={222} width={10} height={58} fill="#F6EBD2" /></svg>
);
const Family: React.FC = () => (
  <svg viewBox="0 0 320 320" width="100%" height="100%"><rect width={320} height={320} fill="#DCE6EA" />{Array.from({length: 26}, (_, i) => <circle key={i} cx={rand(i) * 320} cy={rand(i + 9) * 230} r={2 + rand(i + 3) * 4} fill="#fff" />)}<path d="M0 238C80 210 240 212 320 240V320H0Z" fill="#fff" />
    {[[92, 206, 46, 58, '#6E8351'], [172, 192, 56, 76, '#8AA068'], [240, 222, 32, 36, '#B3BE8D']].map(([x, y, w, h, f], i) => <g key={i}><ellipse cx={x as number} cy={(y as number) + 18} rx={w as number} ry={h as number} fill={f as string} /><circle cx={(x as number) - 11} cy={(y as number) + 6} r={4} fill={C.ink} /><circle cx={(x as number) + 11} cy={(y as number) + 6} r={4} fill={C.ink} /><path d={`M${(x as number) - 9} ${(y as number) + 18}q9 9 18 0`} stroke={C.ink} strokeWidth={3} fill="none" strokeLinecap="round" /><g transform={`translate(${x} ${(y as number) - (h as number) + 26}) scale(${(w as number) / 170})`}><Hat x={0} y={0} r={i === 1 ? 6 : -8} /></g></g>)}</svg>
);
const Dinner: React.FC = () => (
  <svg viewBox="0 0 320 320" width="100%" height="100%"><rect width={320} height={320} fill="#3F4F31" /><rect y={176} width={320} height={144} fill="#F1E6CF" /><path d="M0 176h320v18H0z" fill="#fff" opacity={0.6} />
    {[70, 250].map((x) => <g key={x}><rect x={x - 7} y={108} width={14} height={76} rx={4} fill="#fffdf6" /><path d={`M${x} 76c13 16 11 28 0 32c-11-4-13-16 0-32z`} fill="#F2C25C" /><circle cx={x} cy={96} r={36} fill="#F2C25C" opacity={0.18} /></g>)}
    <ellipse cx={160} cy={222} rx={92} ry={24} fill="#C9CDBE" /><path d="M92 214c4-52 38-74 70-74s64 22 66 74c-34 16-102 16-136 0z" fill="#B9733F" /><path d="M112 200c12-34 34-44 52-44" stroke="#E0A269" strokeWidth={8} fill="none" strokeLinecap="round" />{[[56, 262], [160, 284], [264, 262]].map(([x, y], i) => <g key={i}><ellipse cx={x} cy={y} rx={44} ry={14} fill="#fff" /><ellipse cx={x} cy={y} rx={28} ry={8} fill="#E7EBD9" /></g>)}</svg>
);
export const Post: React.FC<{y: number; who: string; tint: string; likes: number; heart: number; children: React.ReactNode}> = ({y, who, tint, likes, heart, children}) => (
  <div style={{position: 'absolute', left: 0, right: 0, top: y, height: 470, background: '#22261D'}}>
    <div style={{height: 52, display: 'flex', alignItems: 'center', gap: 10, padding: '0 14px', color: '#F3F1E8', fontSize: 15, fontWeight: 600}}><div style={{width: 32, height: 32, borderRadius: 32, background: tint}} />{who}</div>
    <div style={{height: 366, overflow: 'hidden', display: 'grid', placeItems: 'center'}}><div style={{width: 402, height: 402}}>{children}</div></div>
    <div style={{padding: '11px 14px', color: '#F3F1E8', fontSize: 15, fontWeight: 600, display: 'flex', gap: 8, alignItems: 'center'}}><svg width={24} height={24} viewBox="0 0 24 24" style={{transform: `scale(${1 + 0.3 * Math.sin(Math.PI * clamp(heart))})`}}><path d="M12 20.500s-8-4.800-8-11a4.500 4.500 0 0 1 8-2.800 4.500 4.500 0 0 1 8 2.800c0 6.200-8 11-8 11z" fill={heart > 0.4 ? '#E2604E' : 'none'} stroke={heart > 0.4 ? '#E2604E' : '#F3F1E8'} strokeWidth={2} /></svg>{likes}</div>
  </div>
);
export const Lights: React.FC<{t: number; beat: number; y: number; o: number}> = ({t, beat, y, o}) => {
  const pts = Array.from({length: 11}, (_, i) => { const x = -20 + i * 112, p = (i % 5) / 5; return [x, y + 70 * Math.sin(Math.PI * p) + (i % 5 === 0 ? 0 : 8)]; });
  return (
    <svg width={1080} height={320} style={{position: 'absolute', left: 0, top: 0, opacity: o}}>
      <path d={`M-40 ${y - 6}Q260 ${y + 150} 540 ${y - 2}T1120 ${y - 6}`} stroke="#4B5140" strokeWidth={5} fill="none" />
      {pts.map(([x], i) => { const q = x / 1080, yy = y + 74 * Math.abs(Math.sin(q * Math.PI * 2)) * (q < 0.5 ? 1 : -1), on = Math.floor(t / beat) % 3 === i % 3 ? 1 : 0.38, c = ['#E98B66', '#F2D27A', '#A9C57A'][i % 3]; return <g key={i} transform={`translate(${x} ${yy + 22})`}><circle r={52} fill={c} opacity={0.16 * on} /><rect x={-8} y={-20} width={16} height={16} rx={3} fill="#4B5140" /><ellipse rx={15} ry={21} cy={12} fill={c} opacity={0.35 + 0.65 * on} /></g>; })}
    </svg>
  );
};
export const Feed: React.FC<{t: number; beat: number}> = ({t, beat}) => {
  const step = (k: number) => go(t, 0.45 + k * beat * 2, 0.55, ease.inOut), scroll = (step(0) + step(1) + step(2) + step(3)) * 470;
  return <div style={{position: 'absolute', inset: '56px 0 0', overflow: 'hidden'}}><div style={{position: 'absolute', left: 0, right: 0, top: 2 - scroll}}>{[['mum & dad', '#C4684A', <Tree key="a" t={t} />], ['the cousins', '#7F9A56', <Family key="b" />], ['sam', '#D9B15A', <Dinner key="c" />], ['jules', '#7C88A8', <Tree key="d" t={t + 2} />], ['the cousins', '#7F9A56', <Family key="e" />]].map(([who, c, el], i) => <Post key={i} y={i * 470} who={who as string} tint={c as string} likes={[84, 131, 97, 62, 118][i] + (t > 0.35 + i * beat * 2 ? 1 : 0)} heart={(t - 0.1 - i * beat * 2) / 0.3}>{el}</Post>)}</div></div>;
};

// ---------- the envelope nobody opens ----------
export const Envelope: React.FC<{t: number; out: number}> = ({t, out}) => {
  const tries = [[0.25, 0.5], [1.05, 0.72], [1.85, 0.93]].map(([a, d]) => d * go(t, a, 0.42, ease.inOut) * (1 - go(t, a + 0.5, 0.24, ease.in)));
  const near = Math.max(...tries), shake = near > 0.55 ? Math.sin(t * 70) * (near - 0.55) * 14 : 0;
  return (
    <Fill s={{transform: `translateY(${out * 1200}px) rotate(${out * 10}deg)`}}>
      <Abs x={110} y={960 + near * -14} w={860} h={560} s={{transform: `rotate(${shake * 0.12 - 3}deg) translateX(${shake}px)`}}>
        <div style={{position: 'absolute', inset: 0, borderRadius: 38, background: '#FFFEFB', boxShadow: '0 40px 80px rgba(34,37,28,.20)', overflow: 'hidden'}}><svg width="100%" height="100%" viewBox="0 0 860 560" preserveAspectRatio="none"><path d="M0 560L340 268M860 560L520 268" stroke={C.line} strokeWidth={5} /><path d="M0 0H860L470 318Q430 350 390 318Z" fill="#F4F3EA" stroke={C.line} strokeWidth={5} /></svg></div>
        <div style={{position: 'absolute', left: 170, top: 402, width: 520, textAlign: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 50, letterSpacing: '-0.025em', color: C.ink}}>Year-end review</div>
        <div style={{position: 'absolute', right: -16, top: -16, width: 62, height: 62, borderRadius: 62, background: C.hotLine, border: '8px solid #fff', transform: `scale(${1 + Math.max(0, Math.sin(t * 7)) * 0.12})`}} />
      </Abs>
      <Cursor x={lerp(1010, 600, near) + shake * 2} y={lerp(1700, 1290, near)} size={124} />
    </Fill>
  );
};
/** A message bubble, typing dots, and a pulse that gets faster. */
export const Bubble: React.FC<{t: number; text: string; at: number; typing: number; dread: number; bpm: number}> = ({t, text, at, typing, dread, bpm}) => {
  const k = spring(t, at, 14, 0.7);
  return (
    <>
      <div style={{position: 'absolute', left: 80, top: 850, width: 104, height: 104, borderRadius: 104, background: '#5C6450', color: '#E9EBDD', display: 'grid', placeItems: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 46}}>M</div>
      <div style={{position: 'absolute', left: 210, top: 690, width: 700, padding: '46px 52px 56px', borderRadius: '64px 64px 64px 18px', background: '#363B2E', color: C.platinum, fontFamily: DISPLAY, fontWeight: 540, fontSize: 104, letterSpacing: '-0.022em', lineHeight: 1.02, transform: `scale(${k})`, transformOrigin: '0% 100%', opacity: clamp(k * 2)}}>{text}</div>
      <div style={{position: 'absolute', left: 210, top: 1050, width: 220, height: 124, borderRadius: 62, background: '#363B2E', opacity: typing, transform: `scale(${lerp(0.7, 1, typing)})`, transformOrigin: '0% 50%', display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 22}}>{[0, 1, 2].map((i) => <div key={i} style={{width: 28, height: 28, borderRadius: 28, background: '#B9BEAA', transform: `translateY(${-14 * Math.max(0, Math.sin(t * 8 - i * 0.9))}px)`}} />)}</div>
      <div style={{position: 'absolute', left: -60, top: 1290, opacity: 0.35 + dread * 0.65}}><Ecg w={1200} h={330} t={t} bpm={bpm * (1 + dread * 0.6)} color={mix('#8C9A74', C.ember, dread)} sw={9} amp={0.4 + dread * 0.75} /></div>
    </>
  );
};

// ---------- a watch and a calendar that don't talk ----------
export const WatchVsCalendar: React.FC<{t: number; cal: number; out: number}> = ({t, cal, out}) => {
  const side = go(t, cal, 0.6, ease.inOut), hr = Math.round(lerp(78, 124, go(t, 0.1, 1.7, ease.soft))), beat = Math.max(0, Math.sin(t * 13)) ** 3;
  return (
    <Fill s={{transform: `translateY(${out * 1300}px)`}}>
      <Abs x={lerp(310, -10, side)} y={lerp(800, 850, side)}><div style={{position: 'relative', transform: `scale(${lerp(1.04, 0.8, side)})`, transformOrigin: '50% 50%', width: 460, height: 860}}>
        {[0, 1, 2].map((i) => { const p = (t * 1.1 + i / 3) % 1; return <div key={i} style={{position: 'absolute', left: -100, top: 100, width: 660, height: 660, borderRadius: 660, border: `10px solid ${C.hotLine}`, opacity: (1 - p) * 0.4, transform: `scale(${0.75 + p * 0.65})`}} />; })}
        <Watch x={0} y={0}><div style={{position: 'absolute', left: 44, top: 58, fontSize: 34, fontWeight: 600, color: C.ember}}>Heart rate</div><div style={{position: 'absolute', left: 40, top: 104, fontSize: 168, fontWeight: 600, letterSpacing: '-0.05em', transform: `scale(${1 + beat * 0.03})`, transformOrigin: '20% 60%', fontVariantNumeric: 'tabular-nums'}}>{hr}</div><div style={{position: 'absolute', left: 0, top: 310}}><Ecg w={432} h={130} t={t} bpm={hr} sw={7} /></div></Watch>
      </div></Abs>
      <Abs x={lerp(1120, 500, side)} y={985} w={510} h={600} s={{background: C.card, borderRadius: 44, boxShadow: '0 40px 80px rgba(34,37,28,.16)', transform: `rotate(${lerp(9, 3, side)}deg)`, overflow: 'hidden'}}>
        <div style={{background: C.moss, color: C.platinum, height: 104, display: 'flex', alignItems: 'center', padding: '0 38px', fontFamily: DISPLAY, fontWeight: 540, fontSize: 52, letterSpacing: '-0.022em'}}>Tuesday</div>
        {[['Standup', 26, 78], ['Planning', 120, 108], ['Client call', 244, 128], ['Review', 388, 82]].map(([n, y, h], i) => <Ev key={i} x={34} y={104 + (y as number)} w={442} h={h as number} title={n as string} size={36} />)}
      </Abs>
    </Fill>
  );
};

// ---------- fourteen meetings, three of them hot ----------
const MEET = ['Standup', 'Client call', '1:1', 'Planning', 'Roadmap', 'Retro', 'Pricing review', 'Demo', 'Hiring', 'Budget', 'Product demo', 'All hands', 'Kick-off', 'Workshop'], HOTS = [1, 6, 10];
export const MeetGrid: React.FC<{t: number; which: number; out: number}> = ({t, which, out}) => {
  const pick = go(t, which, 0.35);
  return <Fill s={{opacity: 1 - out, transform: `scale(${1 - out * 0.12})`}}>{MEET.map((n, i) => { const h = HOTS.indexOf(i), x = 80 + (i % 2) * 450, y = 770 + Math.floor(i / 2) * 118 + Math.sin(t * 1.6 + i) * 5, k = spring(t, -1.2 + i * 0.03, 15, 0.7);
    return <Ev key={n} x={x} y={y} w={430} h={102} r={28} size={42} title={n} kind={h >= 0 && pick > 0.4 ? 'hot' : 'plain'} s={{opacity: h >= 0 ? 1 : lerp(k, 0.24, pick), transform: `scale(${h >= 0 ? 1 + 0.06 * wobble(t, which + h * 0.07, 4, 6) + pick * 0.04 : 1 - pick * 0.07})`, boxShadow: h >= 0 ? `0 ${pick * 16}px ${pick * 34}px rgba(122,46,28,.16)` : undefined}} />; })}</Fill>;
};

// ---------- a battery, and a button that runs away ----------
const DRAIN = ['Weekly sync', 'Client call', 'Budget check', 'All hands'];
export const Battery: React.FC<{t: number; out: number}> = ({t, out}) => {
  const step = (i: number) => 0.28 + i * 0.4, charge = DRAIN.reduce((c, _, i) => c - 0.23 * go(t, step(i), 0.3), 0.98);
  return (
    <Fill s={{opacity: 1 - out, transform: `translateX(${-out * 300}px)`}}>
      {DRAIN.map((n, i) => { const on = go(t, step(i), 0.18) * (1 - go(t, step(i) + 0.42, 0.25) * 0.55); return <Ev key={n} x={80} y={800 + i * 172} w={590} h={150} r={32} size={54} title={n} kind={on > 0.25 ? 'hot' : 'plain'} s={{transform: `translateX(${on * 26}px)`, display: 'flex', alignItems: 'center', background: on > 0.25 ? '#EDB39A' : C.card}} />; })}
      <div style={{position: 'absolute', left: 770, top: 850, width: 200, height: 560, borderRadius: 52, border: `14px solid ${C.ink}`, boxSizing: 'border-box', padding: 14, transform: `translateX(${DRAIN.reduce((s, _, i) => s + wobble(t, step(i), 12, 9) * 10, 0)}px)`}}>
        <div style={{position: 'absolute', left: 42, top: -46, width: 88, height: 30, borderRadius: '14px 14px 0 0', background: C.ink}} />
        <div style={{position: 'absolute', left: 14, right: 14, bottom: 14, height: 504 * Math.max(0.05, charge), borderRadius: 28, background: mix(C.hotLine, '#8FA768', clamp((charge - 0.15) * 1.5))}} />
      </div>
    </Fill>
  );
};
export const RunawayDecline: React.FC<{t: number; out: number}> = ({t, out}) => {
  const inn = go(t, 0, 0.5, ease.inOut), hops: [number, number, number][] = [[0.05, 610, 1330], [0.5, 190, 1500], [0.85, 640, 1080], [1.2, 330, 1590]];
  let bx = hops[0][1], by = hops[0][2]; for (let i = 1; i < hops.length; i++) { const k = spring(t, hops[i][0], 20, 0.62); bx = lerp(bx, hops[i][1], k); by = lerp(by, hops[i][2], k); }
  let cx = 1000, cy = 1800; hops.forEach(([a, x, y]) => { const k = go(t, a + 0.02, 0.34, ease.inOut); cx = lerp(cx, x + 150, k); cy = lerp(cy, y + 40, k); });
  return (
    <Fill s={{opacity: 1 - out, transform: `scale(${1 - out * 0.12})`}}>
      <Abs x={90} y={720} w={900} h={1000} s={{background: C.card, borderRadius: 52, boxShadow: '0 50px 100px rgba(122,46,28,.2)', transform: `translateY(${(1 - inn) * 900}px)`}}><div style={{padding: '60px 64px', fontFamily: DISPLAY, fontWeight: 540, fontSize: 88, letterSpacing: '-0.022em', color: C.ink}}>Client call<div style={{fontFamily: SANS, fontSize: 46, fontWeight: 500, letterSpacing: '-0.02em', color: C.muted, marginTop: 14}}>Every Tuesday, 14:00</div></div></Abs>
      <div style={{position: 'absolute', left: 160, top: 1330, opacity: inn, width: 340, height: 130, borderRadius: 65, background: C.moss, color: C.platinum, display: 'grid', placeItems: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 50}}>Accept</div>
      <div style={{position: 'absolute', left: bx, top: by, opacity: inn, width: 340, height: 130, borderRadius: 65, background: '#EDB39A', color: C.most, display: 'grid', placeItems: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 50, transform: `rotate(${hops.slice(1).reduce((r, [a]) => r + wobble(t, a, 8, 7) * 14, 0)}deg)`, boxShadow: '0 14px 30px rgba(122,46,28,.2)'}}>Decline</div>
      <Cursor x={cx} y={cy} size={130} />
    </Fill>
  );
};

// ---------- advice, then a real week ----------
export const Advice: React.FC<{t: number; swipe: number}> = ({t, swipe}) => (
  <Abs x={90} y={800} w={900} h={860} s={{background: C.card, borderRadius: 48, overflow: 'hidden', boxShadow: '0 50px 100px rgba(34,37,28,.2)', transform: `translate(${-swipe * 1300}px, ${swipe * 60}px) rotate(${-1.5 - swipe * 16}deg) scale(${lerp(0.97, 1, go(t, -0.2, 0.8))})`}}>
    <div style={{height: 480, overflow: 'hidden'}}><Photo name="yoga" s={{transform: `scale(${1.08 + t * 0.02})`}} /></div>
    <div style={{padding: '44px 54px'}}><div style={{fontFamily: DISPLAY, fontWeight: 540, fontSize: 82, letterSpacing: '-0.022em', color: C.ink, lineHeight: 1}}>Take more breaks</div>{[790, 720, 430].map((w, i) => <div key={i} style={{width: w, height: 22, borderRadius: 11, background: '#E6E6DB', marginTop: i ? 24 : 44}} />)}</div>
  </Abs>
);

// ---------- somebody is looking ----------
const Eye: React.FC<{x: number; look: [number, number]; lid: number}> = ({x, look, lid}) => (
  <div style={{position: 'absolute', left: x, top: 0, width: 230, height: 230, borderRadius: 230, background: '#fff', border: `16px solid ${C.ink}`, boxSizing: 'border-box', overflow: 'hidden'}}>
    <div style={{position: 'absolute', left: 58 + look[0] * 44, top: 58 + look[1] * 44, width: 86, height: 86, borderRadius: 86, background: C.ink}}><div style={{position: 'absolute', left: 16, top: 14, width: 24, height: 24, borderRadius: 24, background: '#fff'}} /></div>
    <div style={{position: 'absolute', left: -10, right: -10, top: -10, height: 230 * lid, background: '#D9A58C', borderBottom: `12px solid ${C.ink}`}} />
  </div>
);
/** shut: when the blind comes down on them. */
export const Boss: React.FC<{t: number; shut: number}> = ({t, shut}) => {
  const peek = spring(t, -0.22, 9, 0.75), blind = go(t, shut, 0.32, ease.in), slam = wobble(t, shut + 0.32, 9, 8), leave = go(t, shut + 0.5, 0.45, ease.in), scan = Math.sin(t * 2.6);
  const blink = Math.abs(t - 1.25) < 0.08 || Math.abs(t - shut - 0.42) < 0.07 ? 1 : t > shut + 0.3 ? 0.08 : 0.34;
  return (
    <Abs x={lerp(1100, 560, peek) + leave * 700} y={800 + Math.sin(t * 2) * 8} w={480} h={230} s={{transform: `rotate(${-7 + slam * 6}deg) scale(${1 + Math.max(0, slam) * 0.12})`, zIndex: 10}}>
      <div style={{position: 'absolute', left: -14, top: -58, width: 210, height: 44, borderRadius: 24, background: C.ink, transform: `rotate(${10 - blind * 22}deg)`}} /><div style={{position: 'absolute', left: 254, top: -58, width: 210, height: 44, borderRadius: 24, background: C.ink, transform: `rotate(${-10 + blind * 22}deg)`}} />
      <Eye x={-20} look={[-0.9, 0.7 + scan * 0.3]} lid={blink} /><Eye x={240} look={[-0.9, 0.7 + scan * 0.3]} lid={blink} />
    </Abs>
  );
};

// ---------- Sunday evening ----------
/** open: how wide the mouth is, 0…1 */
export const Monday: React.FC<{t: number; open: number; out: number}> = ({t, open, out}) => {
  const look = Math.sin(t * 1.3), shutEye = Math.abs((t % 2.6) - 1.9) < 0.07, bubbles: [string, number, number, number][] = [['9:00', 0.45, 90, 900], ['9:30', 1.0, 760, 850], ['10:00', 1.5, 60, 1090], ['11:00', 2.0, 800, 1060], ['11:30', 2.45, 720, 1450]];
  return (
    <Fill s={{opacity: 1 - out}}>
      <div style={{position: 'absolute', left: 190, top: 890, width: 700, height: 720, borderRadius: 64, background: C.card, overflow: 'hidden', boxShadow: '0 40px 90px rgba(10,12,26,.4)', transform: `translateY(${Math.sin(t * 2.2) * 8 - open * 14 + out * 500}px) scale(${1 + open * 0.02}) rotate(${out * -9}deg)`}}>
        <div style={{height: 150, background: C.moss, color: C.platinum, fontFamily: DISPLAY, fontWeight: 540, fontSize: 72, letterSpacing: '-0.022em', display: 'grid', placeItems: 'center'}}>Monday</div>
        {[190, 420].map((x) => <div key={x} style={{position: 'absolute', left: x, top: 236, width: 92, height: 112 * (shutEye ? 0.1 : 1), marginTop: shutEye ? 50 : 0, borderRadius: 60, background: C.ink}}><div style={{position: 'absolute', left: 20 + look * 10, top: 22, width: 28, height: 28, borderRadius: 28, background: '#fff'}} /></div>)}
        <div style={{position: 'absolute', left: 230, top: 430, width: 240, height: 34 + open * 170, borderRadius: 50 + open * 70, background: C.ink, overflow: 'hidden'}}><div style={{position: 'absolute', left: 50, right: 50, bottom: -30, height: 40 + open * 60, borderRadius: 80, background: C.hotLine}} /></div>
      </div>
      {bubbles.map(([l, a, x, y]) => <div key={l} style={{position: 'absolute', left: x, top: y - (t - a) * 14, padding: '18px 34px', borderRadius: 46, background: C.platinum, color: C.ink, fontFamily: SANS, fontWeight: 600, fontSize: 50, letterSpacing: '-0.02em', transform: `scale(${spring(t, a, 14, 0.5)}) rotate(${(rand(a * 9) - 0.5) * 14}deg)`, opacity: t > a ? 1 : 0, boxShadow: '0 16px 36px rgba(10,12,26,.35)'}}>{l}</div>)}
    </Fill>
  );
};
/** Six meetings press the pile flat. Each hit lands at hits[i]. */
const SIX = ['Standup', 'Sync', 'Client call', '1:1', 'Sync', 'Review'];
export const Pile: React.FC<{t: number; hits: number[]; out: number}> = ({t, hits, out}) => {
  const n = hits.reduce((s, h) => s + go(t, h, 0.22), 0), sq = n / 6, jolt = hits.reduce((s, h) => s + wobble(t, h, 7, 8), 0), f = Math.max(0, sq) ** 1.25;
  const place = (i: number) => ({y: f * [44, 170, 272, 380][i] + jolt * -8 * i, sx: lerp(1, [1.34, 1.5, 1.42, 1.3][i], f) * (1 + jolt * 0.05), sy: lerp(1, [0.62, 0.42, 0.34, 0.4][i], f) * (1 - jolt * 0.09), r: Math.sin(t * 2 + i) * (1 - f) * 1.2 + f * [0, -3, 4, 7][i], x: f * [0, 20, -26, 46][i]});
  const mins = 9 * 60 + Math.round(clamp(sq) * 420), clock = `${String(Math.floor(mins / 60)).padStart(2, '0')}:${String(Math.floor((mins % 60) / 5) * 5).padStart(2, '0')}`;
  return (
    <Fill s={{opacity: 1 - out}}>
      <Abs x={640} y={700} w={320} s={{fontFamily: SANS, fontWeight: 600, fontSize: 92, letterSpacing: '-0.04em', color: mix(C.muted, C.most, sq), fontVariantNumeric: 'tabular-nums', textAlign: 'right'}}>{clock}</Abs>
      <Abs x={230} y={880}><Stones size={620} place={place}><Face y={lerp(300, 690, f)} tired={sq} /></Stones></Abs>
      <div style={{position: 'absolute', left: 90, right: 90, top: 1466, height: 5, borderRadius: 3, background: C.ink, opacity: 0.14}} />
      {SIX.map((m, i) => { const h = hits[i], next = hits[i + 1] ?? h + 0.6, top = lerp(912, 1318, ((i + 0.45) / 6) ** 1.25), drop = go(t, h - 0.24, 0.24, ease.in), off = go(t, next - 0.14, 0.3, ease.in), d = i % 2 ? 1 : -1; if (t < h - 0.24 || off >= 1) return null;
        return <Ev key={i} x={330} y={lerp(top - 1100, top - 118, drop)} w={430} h={118} r={30} size={50} kind="hot" title={m} s={{transform: `translate(${off * 700 * d}px, ${off * off * 260}px) rotate(${off * 60 * d + wobble(t, h, 6, 9) * 4}deg)`, boxShadow: '0 20px 40px rgba(122,46,28,.2)'}} />; })}
    </Fill>
  );
};
type Piece = [string, [number, number][]];
const PIECES = board as Piece[], CELL = 88, COLS = 10, BX = 100, FLOOR = 1566;
const TINT: Record<string, [string, string]> = {I: [C.olive, C.calm], O: ['#D9DEC6', C.moss], T: ['#E7C3B0', C.most], L: ['#C9D2B0', C.moss], J: ['#DCD9C8', '#5D5F52'], S: ['#EBD0B4', '#7A4A2A'], Z: ['#BCC8C2', '#35696C']};
export const Mino: React.FC<{cells: [number, number][]; kind: string; dy?: number; label?: string; o?: number}> = ({cells, kind, dy = 0, label, o = 1}) => {
  const [bg, ink] = TINT[kind], has = (x: number, y: number) => cells.some((c) => c[0] === x && c[1] === y), g = 3, r = 14;
  const run = [...cells].sort((a, b) => b[1] - a[1] || a[0] - b[0]).find(([x, y]) => has(x + 1, y));
  return (
    <div style={{position: 'absolute', left: 0, top: 0, transform: `translateY(${dy}px)`, opacity: o}}>
      {cells.map(([x, y], i) => <div key={i} style={{position: 'absolute', left: BX + x * CELL + (has(x - 1, y) ? 0 : g), top: FLOOR - (y + 1) * CELL + (has(x, y + 1) ? 0 : g), width: CELL - (has(x - 1, y) ? 0 : g) - (has(x + 1, y) ? -0.5 : g), height: CELL - (has(x, y + 1) ? 0 : g) - (has(x, y - 1) ? -0.5 : g), background: bg,
        borderRadius: `${has(x - 1, y) || has(x, y + 1) ? 0 : r}px ${has(x + 1, y) || has(x, y + 1) ? 0 : r}px ${has(x + 1, y) || has(x, y - 1) ? 0 : r}px ${has(x - 1, y) || has(x, y - 1) ? 0 : r}px`}} />)}
      {label && run && <div style={{position: 'absolute', left: BX + run[0] * CELL + 18, top: FLOOR - (run[1] + 1) * CELL + 24, fontFamily: SANS, fontWeight: 600, fontSize: 36, letterSpacing: '-0.02em', color: ink}}>{label}</div>}
    </div>
  );
};
const BLOCK = ['Sync', '1:1', 'Call', 'Sync', 'Demo', 'Sync', 'Call', '1:1', 'Sync', 'Pitch', 'Call', 'Sync', 'Demo', '1:1', 'Sync'];
/** Meetings rain into the week until it is full. */
export const Tetris: React.FC<{t: number; every: number; out: number}> = ({t, every, out}) => {
  const at = (i: number) => (i < 3 ? -1 : 0.1 + (i - 3) * every), shake = PIECES.reduce((s, _, i) => s + wobble(t, at(i) + 0.26, 11, 16) * 5, 0);
  return <Fill s={{opacity: 1 - out, transform: `translateY(${shake + out * 260}px)`, maskImage: 'linear-gradient(transparent 470px, #000 640px)'}}>
    {['Mon', 'Tue', 'Wed', 'Thu', 'Fri'].map((d, i) => <React.Fragment key={d}><div style={{position: 'absolute', left: BX + i * 2 * CELL + 5, top: 700, width: 2 * CELL - 10, height: FLOOR - 700, borderRadius: 20, background: 'rgba(55,71,41,.045)'}} /><div style={{position: 'absolute', left: BX + i * 2 * CELL, top: FLOOR + 18, width: 2 * CELL, textAlign: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 38, color: C.muted}}>{d}</div></React.Fragment>)}
    {PIECES.map(([kind, cells], i) => { const a = at(i), k = go(t, a, 0.26, ease.in); return t > a && <Mino key={i} cells={cells} kind={kind} dy={(1 - k) * -1300} label={BLOCK[i % BLOCK.length]} />; })}
  </Fill>;
};

// ---------- what people wrote ----------
/** A wall of little stories, scrolling past. */
export const Stories: React.FC<{t: number; out: number}> = ({t, out}) => (
  <Fill s={{maskImage: 'linear-gradient(transparent 700px, #000 860px)', opacity: 1 - out, transform: `scale(${1 + out * 0.2})`}}>
    {Array.from({length: 27}, (_, i) => { const col = i % 3, H = 250, span = 9 * H, sp = [150, 210, 175][col], y = 640 + ((((Math.floor(i / 3) * H - t * sp) % span) + span) % span), hot = rand(i + 5) > 0.72; return (
      <div key={i} style={{position: 'absolute', left: 62 + col * 322, top: y, width: 304, height: 226, borderRadius: 30, background: hot ? C.hot : C.card, boxShadow: '0 12px 30px rgba(0,0,0,.22)', padding: 26, boxSizing: 'border-box'}}>
        <div style={{width: 44, height: 44, borderRadius: 44, background: ['#C9D2B0', '#E7C3B0', '#BCC8C2'][i % 3], marginBottom: 20}} />{[1, 0.92, 0.6].map((w, j) => <div key={j} style={{height: 18, width: 252 * w * (0.8 + 0.2 * rand(i * 7 + j)), borderRadius: 9, background: hot ? '#DFAA95' : '#DEDFD2', marginTop: 14}} />)}</div>); })}
  </Fill>
);
/** Appointments and a clock that will not stop. */
export const NoTime: React.FC<{t: number; out: number}> = ({t, out}) => (
  <Fill s={{maskImage: 'linear-gradient(transparent 560px, #000 680px)', opacity: 1 - out}}>
    {Array.from({length: 13}, (_, i) => { const H = 172, span = 13 * H; return <Ev key={i} x={80} y={1980 - ((t * 1900 + i * H) % span)} w={620} h={160} r={30} size={56} title={['Ward round', 'Handover', 'Clinic', 'Admissions', 'Discharge', 'Notes', 'Teaching'][i % 7]} kind={i % 3 === 1 ? 'hot' : 'plain'} s={{background: i % 3 === 1 ? '#FBE3D8' : C.card}} />; })}
    <svg width={270} height={270} viewBox="0 0 100 100" style={{position: 'absolute', left: 736, top: 800}}><circle cx={50} cy={50} r={45} fill={C.card} stroke={C.ink} strokeWidth={6} /><path d="M50 50V24" stroke={C.ink} strokeWidth={6} strokeLinecap="round" transform={`rotate(${t * 90} 50 50)`} /><path d="M50 50V14" stroke={C.hotLine} strokeWidth={4.5} strokeLinecap="round" transform={`rotate(${t * 1080} 50 50)`} /><circle cx={50} cy={50} r={5} fill={C.ink} /></svg>
  </Fill>
);
const Sw: React.FC<{k: number; w: number}> = ({k, w}) => <div style={{width: w, height: w * 0.6, borderRadius: w, background: mix('#D8DACC', C.hotLine, k), position: 'relative'}}><div style={{position: 'absolute', top: w * 0.05, left: lerp(w * 0.05, w * 0.45, k), width: w * 0.5, height: w * 0.5, borderRadius: w, background: '#fff', boxShadow: '0 6px 14px rgba(0,0,0,.2)'}} /></div>;
/** Every switch goes on and stays on. */
export const AllOn: React.FC<{t: number; on: number; out: number}> = ({t, on, out}) => { const inn = go(t, 0, 0.4), buzz = go(t, on, 0.4);
  // An ordinary day: things go on, and off again.
  const life = (i: number) => { const a = 0.25 + rand(i * 3 + 1) * 1.5; return rand(i + 11) > 0.45 ? go(t, a, 0.18) * (1 - go(t, a + 0.45 + rand(i) * 0.3, 0.18)) : 0; };
  return <Fill s={{opacity: inn * (1 - out), transform: `scale(${1 + out * 0.08})`}}>{Array.from({length: 28}, (_, i) => { const c = i % 4, r = Math.floor(i / 4); return <Abs key={i} x={78 + c * 238 + Math.sin(t * 61 + i * 7) * buzz * 7} y={600 + r * 172 + Math.cos(t * 53 + i * 5) * buzz * 7}><Sw k={Math.max(clamp(spring(t, on + (c + r) * 0.035, 20, 0.7)), life(i))} w={200} /></Abs>; })}</Fill>; };
/** An email writes itself, and the pile watches. */
export const AiMail: React.FC<{t: number; out: number}> = ({t, out}) => {
  const type = clamp((t - 0.1) / 1.9), bars = [760, 690, 0, 720, 560], per = 1 / bars.length, k0 = go(t, 0, 0.4);
  return (
    <Fill s={{opacity: 1 - out}}>
      <div style={{position: 'absolute', left: 90, top: 640 + (1 - k0) * 300, width: 900, height: 660, borderRadius: 50, background: C.card, boxShadow: '0 40px 90px rgba(50,60,90,.22)', overflow: 'hidden', opacity: k0}}>
        <div style={{height: 122, background: '#6E7F9C', display: 'flex', alignItems: 'center', padding: '0 50px', gap: 26, color: '#fff'}}><Sparkles size={62} style={{transform: `rotate(${Math.sin(t * 5) * 14}deg) scale(${1 + Math.sin(t * 9) * 0.07})`}} /><div style={{width: 330, height: 32, borderRadius: 16, background: 'rgba(255,255,255,.5)'}} /></div>
        {bars.map((w, i) => { const k = clamp((type - i * per) / per); return w ? <div key={i} style={{position: 'absolute', left: 60, top: 176 + i * 94, width: w * k, height: 36, borderRadius: 18, background: '#DDE0E4'}} /> : <div key={i} style={{position: 'absolute', left: 60, top: 150 + i * 94, fontFamily: SANS, fontWeight: 600, fontSize: 72, letterSpacing: '-0.03em', color: C.ink, whiteSpace: 'nowrap', clipPath: `inset(-10px ${(1 - k) * 100}% -10px 0)`}}><span style={{background: '#CBD3E6', borderRadius: 14, padding: '2px 16px', marginLeft: -16}}>work harder</span></div>; })}
      </div>
      <Abs x={330} y={lerp(1920, 1200, spring(t, 0.2, 11, 0.7))}><Stones size={430} place={(i) => ({r: Math.sin(t * 1.5 + i) * 1.2})}><Face y={302} tired={0.5} look={[0, t < 2.1 ? -1.3 : 0]} blink={[2.35, 2.95].some((b) => Math.abs(t - b) < 0.075)} /></Stones></Abs>
    </Fill>
  );
};
/** A train window from dusk to night. eve: 0 dusk → 1 night */
export const Train: React.FC<{t: number; eve: number; o: number}> = ({t, eve, o}) => {
  const sway = Math.sin(t * 7.5) * 2.5 + Math.sin(t * 3.1) * 3, W = 920, H = 700, dist = t;
  const layer = (speed: number, n: number, seed: number, el: (i: number) => React.ReactNode, span: number) => Array.from({length: n}, (_, i) => { const x = (((i * span) / n + rand(i + seed) * 40 - dist * speed) % span + span) % span - 260; return <g key={i} transform={`translate(${x} 0)`}>{el(i)}</g>; });
  const sky = [mix('#E8946B', '#26304A', eve), mix('#F2C08F', '#4C5A78', eve), mix('#F7E0BE', '#8C93A5', eve)];
  return (
    <Fill s={{opacity: o}}>
      <Abs x={80} y={820 + sway} w={W} h={H} s={{borderRadius: 96, overflow: 'hidden', boxShadow: '0 0 0 22px #3C4234, 0 0 0 30px #1B1F16, inset 0 0 80px rgba(0,0,0,.4)'}}>
        <svg width={W} height={H} viewBox={`0 0 ${W} ${H}`}>
          <defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stopColor={sky[0]} /><stop offset="0.55" stopColor={sky[1]} /><stop offset="1" stopColor={sky[2]} /></linearGradient></defs>
          <rect width={W} height={H} fill="url(#sky)" />
          <circle cx={650} cy={lerp(300, 640, eve)} r={74} fill="#FBE7BF" opacity={0.95 * (1 - eve)} />{eve > 0 && <circle cx={690} cy={lerp(300, 150, eve)} r={44} fill="#F3EBD3" opacity={eve} />}
          {Array.from({length: 22}, (_, i) => <circle key={i} cx={rand(i) * W} cy={rand(i + 50) * 300} r={2.500} fill="#fff" opacity={eve * (0.3 + 0.6 * rand(i + 4))} />)}
          {layer(46, 6, 1, (i) => <ellipse cx={0} cy={560} rx={260 + rand(i) * 120} ry={130 + rand(i + 2) * 60} fill={mix('#9C7A70', '#38425A', eve)} />, 1500)}
          {layer(150, 9, 7, (i) => { const h = 130 + rand(i) * 150, w = 90 + rand(i + 3) * 60; return <g><rect x={0} y={600 - h} width={w} height={h + 100} fill={mix('#6D4F4C', '#232B3E', eve)} />{Array.from({length: 8}, (_, j) => rand(i * 9 + j) > 0.35 && <rect key={j} x={14 + (j % 2) * (w / 2 - 6)} y={620 - h + Math.floor(j / 2) * 44} width={22} height={24} rx={3} fill="#F9D58A" opacity={0.75} />)}</g>; }, 1500)}
          {layer(430, 8, 3, (i) => <path d={`M0 700C-${60 + rand(i) * 30} 620 -40 ${540 - rand(i) * 60} 20 ${540 - rand(i) * 60}C90 ${540 - rand(i) * 60} 110 620 60 700Z`} fill={mix('#3F4A30', '#1C2419', eve)} />, 1700)}
          {layer(1300, 2, 5, () => <rect x={0} y={0} width={20} height={H} fill="#22261D" opacity={0.85} />, 2600)}
          <rect y={650} width={W} height={60} fill={mix('#333C28', '#171D14', eve)} />
        </svg>
        <div style={{position: 'absolute', inset: 0, background: 'linear-gradient(115deg,rgba(255,255,255,.16),transparent 30%,transparent 62%,rgba(255,255,255,.08))'}} />
      </Abs>
      <div style={{position: 'absolute', left: 60, top: 1536 + sway, width: 960, height: 40, borderRadius: 20, background: '#4A5140'}} />
      <Abs x={640} y={1212 + sway * 1.6}><Stones size={350} boost={1.9} place={(i) => ({r: Math.sin(t * 7.5 - i * 0.7) * (1.2 + i * 0.7), x: Math.sin(t * 7.5 - i * 0.7) * i * 3})}><Face x={530} y={302} tired={0.62} look={[-1.2, -0.2]} blink={Math.abs((t % 2.3) - 1.5) < 0.07} /></Stones></Abs>
    </Fill>
  );
};

// ---------- on paper ----------
/** The good news. pop: when the confetti goes. */
export const Promoted: React.FC<{t: number; pop: number}> = ({t, pop}) => {
    const card = spring(t, -0.25, 12, 0.7), star = spring(t, pop - 0.05, 13, 0.5);
    return (
      <>
        {Array.from({length: 46}, (_, i) => { const a = t - pop + 0.05, vx = (rand(i) - 0.5) * 1500, vy = -1500 - rand(i + 20) * 900; return a > 0 && <div key={i} style={{position: 'absolute', left: 540 + vx * a, top: 1250 + vy * a + 2300 * a * a, width: 26, height: 44, borderRadius: 8, background: [C.moss, C.platinum, C.ember, '#E7B84B', '#7F9A56'][i % 5], transform: `rotate(${a * 700 * (rand(i + 7) - 0.5) + i * 40}deg) scaleY(${Math.cos(a * 12 + i)})`}} />; })}
        <Abs x={140} y={840} w={800} h={700} s={{borderRadius: 64, background: C.card, boxShadow: '0 50px 110px rgba(55,71,41,.35)', transform: `translateY(${(1 - card) * 300 - Math.abs(wobble(t, pop, 4, 5)) * 40}px)`}}>
          <Abs x={170} y={70}><Stones size={460} place={(i) => ({r: Math.sin(t * 5 + i) * 1.500})}><Face y={302} happy={star > 0.3 ? 1 : 0} />
            <g transform="translate(545 392) scale(.8)"><path d="M-26 0H26L15 34L36 170L0 214L-36 170L-15 34Z" fill={C.most} /></g></Stones></Abs>
          <div style={{position: 'absolute', left: 180, top: 566, width: 440, height: 40, borderRadius: 20, background: '#DADCCE'}} /><div style={{position: 'absolute', left: 250, top: 626, width: 300, height: 26, borderRadius: 13, background: '#E8E9DE'}} />
          <svg width={210} height={210} viewBox="0 0 24 24" style={{position: 'absolute', right: -50, top: -60, transform: `scale(${star}) rotate(${(1 - star) * -120 + 10}deg)`}}><path d="M12 1.500l2.800 3 4-.6.6 4 3 2.800-3 2.800-.6 4-4-.6-2.800 3-2.800-3-4 .6-.6-4-3-2.800 3-2.800.6-4 4 .6z" transform="translate(0 1.300)" fill="#E7B84B" /><path d="M8 12.300l2.800 2.700L16 9.600" stroke="#fff" strokeWidth={2.200} fill="none" strokeLinecap="round" strokeLinejoin="round" /></svg>
        </Abs>
      </>
    );
};
/** What the promotion pays per hour, and what it costs. */
export const Payslip: React.FC<{t: number; less: number; stress: number}> = ({t, less, stress}) => {
  const pay = go(t, less, 0.8, ease.inOut), str = go(t, stress, 1.1, ease.in);
  return (
        <Fill s={{transform: `translate(${Math.sin(t * 71) * str * 7}px, ${Math.cos(t * 67) * str * 7}px)`}}>
          <div style={{position: 'absolute', left: 80, right: 80, top: 1500, height: 6, borderRadius: 3, background: '#3A3F31'}} />
          <div style={{position: 'absolute', left: 170, top: 1500 - lerp(420, 300, pay), width: 280, height: lerp(420, 300, pay), borderRadius: '36px 36px 0 0', background: '#7F9A56', display: 'grid', placeItems: 'start center', paddingTop: 40, boxSizing: 'border-box', fontFamily: DISPLAY, fontSize: 130, fontWeight: 560, color: C.platinum, lineHeight: 1}}>£</div>
          <div style={{position: 'absolute', left: 170, top: 1080, width: 280, height: 120, borderRadius: 36, border: '5px dashed #5C6450', boxSizing: 'border-box', borderBottom: 0, opacity: pay}} />
          <div style={{position: 'absolute', left: 590, top: 1500 - lerp(40, 800, str), width: 280, height: lerp(40, 800, str), borderRadius: '36px 36px 0 0', background: `linear-gradient(#E2502E, ${C.hotLine})`, boxShadow: `0 0 ${120 * str}px rgba(226,80,46,.5)`}} />
          <Abs x={570} y={1500 - Math.min(lerp(40, 800, str), 330) + 10} s={{opacity: go(t, stress + 0.6, 0.2)}}><Stones size={320} boost={0}><Face y={330} tired={0.7} /></Stones></Abs>
        </Fill>
  );
};
export const Cv: React.FC<{t: number; slashAt: number; out: number}> = ({t, slashAt, out}) => {
  const slash = go(t, slashAt, 0.75, ease.soft);
  return (
    <Fill s={{transform: `translateX(${-out * 1100}px) rotate(${-out * 8}deg)`, opacity: out > 0.98 ? 0 : 1}}>
          <Abs x={170} y={740} w={740} h={920} s={{background: C.card, borderRadius: 30, boxShadow: '0 50px 100px rgba(34,37,28,.2)', transform: `translateY(${(1 - spring(t, 0, 13, 0.75)) * 700}px) rotate(-2deg)`, overflow: 'hidden'}}>
            <div style={{position: 'absolute', left: 60, top: 60, width: 130, height: 130, borderRadius: 34, background: C.pale, overflow: 'hidden'}}><Stones size={130}><Face y={302} happy={1} /></Stones></div>
            <div style={{position: 'absolute', left: 224, top: 78, width: 350, height: 40, borderRadius: 20, background: C.moss}} /><div style={{position: 'absolute', left: 224, top: 140, width: 240, height: 26, borderRadius: 13, background: '#DADCCE'}} />
            {[0, 1, 2, 3].map((i) => { const k = spring(t, 0.25 + i * 0.08, 16, 0.5); return <div key={i} style={{position: 'absolute', left: 60, top: 270 + i * 154, right: 60}}><div style={{width: [380, 300, 420, 340][i], height: 32, borderRadius: 16, background: '#C9CDBB'}} /><div style={{width: [500, 460, 520, 400][i], height: 22, borderRadius: 11, background: '#E6E7DC', marginTop: 20}} /><svg width={76} height={76} viewBox="0 0 24 24" style={{position: 'absolute', right: 0, top: 0, transform: `scale(${k})`}}><circle cx={12} cy={12} r={11} fill="#8FA768" /><path d="M7 12.500l3.300 3.300L17 9" stroke="#fff" strokeWidth={2.400} fill="none" strokeLinecap="round" strokeLinejoin="round" /></svg></div>; })}
          </Abs>
          <svg width={1080} height={1920} style={{position: 'absolute', inset: 0}}><path d="M-20 1270H210L250 1210L290 1270H350L392 1330L450 850L530 1610L590 1220L630 1270H690L730 1205L770 1270H830L880 960L950 1450L985 1270H1100" fill="none" stroke="#E2502E" strokeWidth={17} strokeLinejoin="round" strokeLinecap="round" pathLength={1} strokeDasharray="1 1" strokeDashoffset={1 - slash} opacity={slash > 0 ? 1 : 0} /></svg>
    </Fill>
  );
};
/** A laptop still open at night. */
export const NightDesk: React.FC<{t: number}> = ({t}) => (
  <>
    <Fill s={{background: 'radial-gradient(820px 620px at 50% 70%, rgba(190,205,222,.34), transparent 72%)', opacity: 0.92 + Math.sin(t * 13) * 0.03}} />
      <Fill s={{transform: `scale(${1 + t * 0.014})`, transformOrigin: '50% 72%'}}>
        <div style={{position: 'absolute', left: 215, top: 1010, width: 650, height: 430, borderRadius: '34px 34px 10px 10px', background: '#23271D', padding: 20, boxSizing: 'border-box'}}><div style={{width: '100%', height: '100%', borderRadius: 18, background: '#DDE5EC', overflow: 'hidden', position: 'relative'}}>
          <div style={{height: 52, background: '#C3CED9'}} />{Array.from({length: 18}, (_, i) => rand(i + 2) > 0.12 && <div key={i} style={{position: 'absolute', left: 22 + (i % 6) * 96, top: 74 + Math.floor(i / 6) * 100, width: 84, height: 88, borderRadius: 10, background: rand(i) > 0.62 ? '#D9A48D' : '#A9B9C8'}} />)}</div></div>
        <div style={{position: 'absolute', left: 120, top: 1440, width: 840, height: 46, borderRadius: '8px 8px 40px 40px', background: 'linear-gradient(#3A4031,#1C2016)'}} />
        <div style={{position: 'absolute', left: 0, right: 0, top: 1486, height: 500, background: 'linear-gradient(#1A1D14,#0B0D08)'}} />
        <div style={{position: 'absolute', left: 872, top: 1346, width: 96, height: 100, borderRadius: '10px 10px 30px 30px', background: '#4B5440'}} /><div style={{position: 'absolute', left: 954, top: 1366, width: 40, height: 50, borderRadius: 24, border: '11px solid #4B5440', boxSizing: 'border-box'}} />
      </Fill>
  </>
);

// ---------- a wall of calendars ----------
const CW = 236, CH = 262, CN = 5;
const Mini: React.FC<{i: number; full: number; hot: number}> = ({i, full, hot}) => (
  <div style={{position: 'absolute', inset: 0, borderRadius: 30, background: C.card, border: `2px solid ${C.line}`, boxSizing: 'border-box', overflow: 'hidden'}}>
    <div style={{height: 40, background: mix(C.moss, C.most, hot)}} />
    {Array.from({length: 20}, (_, j) => rand(i * 31 + j) < full && <div key={j} style={{position: 'absolute', left: 14 + (j % 5) * 40, top: 54 + Math.floor(j / 5) * 47, width: 35, height: 41, borderRadius: 8, background: mix('#D3DBBE', C.hotLine, hot)}} />)}
  </div>
);
/** The magnifier hops until it finds the fullest one. dive: 0 → 1 flies into it. */
export const CalendarWall: React.FC<{t: number; dive: number}> = ({t, dive}) => {
  const target = 12, stops = [1, 8, 5, target], times = [0.1, 0.62, 1.14, 1.6], c = (i: number) => [30 + (i % CN) * (CW + 18) - 100 + CW / 2, 780 + Math.floor(i / CN) * (CH + 22) + CH / 2] as const;
  let [lx, ly] = c(6); times.forEach((a, k) => { const q = go(t, a, 0.46, ease.inOut), [x, y] = c(stops[k]); lx = lerp(lx, x, q); ly = lerp(ly, y, q); });
  const found = go(t, 2.0, 0.25);
  return (
    <Fill s={{transform: `scale(${1 + dive * 5})`, transformOrigin: `${lx}px ${ly}px`, opacity: 1 - clamp(dive * 2 - 1)}}>
      {Array.from({length: 20}, (_, i) => { const [x, y] = c(i), me = i === target; return <div key={i} style={{position: 'absolute', left: x - CW / 2, top: y - CH / 2, width: CW, height: CH, transform: me ? `scale(${1 + found * 0.1})` : undefined, opacity: me ? 1 : 1 - found * 0.55}}><Mini i={i} full={me ? 2 : 0.18 + rand(i + 7) * 0.4} hot={me ? found : 0} /></div>; })}
      <svg width={420} height={420} viewBox="0 0 42 42" style={{position: 'absolute', left: lx - 165, top: ly - 165, filter: 'drop-shadow(0 24px 30px rgba(34,37,28,.28))', transform: `rotate(${Math.sin(t * 2) * 3}deg)`}}><circle cx={16.5} cy={16.5} r={14.8} fill="rgba(255,255,255,.22)" stroke={C.ink} strokeWidth={2.2} /><path d="M27.5 27.5L38 38" stroke={C.ink} strokeWidth={4.2} strokeLinecap="round" /></svg>
    </Fill>
  );
};
/** Three months, stamped free. */
export const FreeMonths: React.FC<{t: number; n?: number; fill: number; stamp: number}> = ({t, n = 3, fill, stamp}) => (
  <>{Array.from({length: n}, (_, m) => {
    const k = spring(t, m * 0.13, 13, 0.62), gap = 300, w = 276, h = w * 1.3, x = 540 - ((n - 1) * gap) / 2 + m * gap - w / 2;
    return (
      <div key={m} style={{position: 'absolute', left: x, top: 860, width: w, height: h, borderRadius: 44, background: C.card, boxShadow: '0 34px 70px rgba(34,37,28,.18)', overflow: 'hidden', transform: `translateY(${(1 - k) * 500}px) rotate(${(m - (n - 1) / 2) * 5 + (1 - k) * 16}deg)`, opacity: clamp(k * 3)}}>
        <div style={{height: h * 0.17, background: C.moss}} />
        {Array.from({length: 28}, (_, j) => { const f = go(t, fill + m * 0.13 + j * 0.018, 0.2); return <div key={j} style={{position: 'absolute', left: w * 0.09 + (j % 7) * w * 0.119, top: h * 0.26 + Math.floor(j / 7) * h * 0.17, width: w * 0.095, height: w * 0.095, borderRadius: w, background: mix('#ECECE2', C.olive, f), transform: `scale(${1 + 0.35 * Math.sin(Math.PI * f)})`}} />; })}
        <div style={{position: 'absolute', left: '50%', top: '59%', transform: `translate(-50%,-50%) rotate(-10deg) scale(${lerp(2.2, 1, go(t, stamp + m * 0.09, 0.2, ease.in))})`, opacity: go(t, stamp + m * 0.09, 0.08), background: C.moss, color: C.platinum, fontFamily: DISPLAY, fontWeight: 540, fontSize: w * 0.29, letterSpacing: '-0.022em', lineHeight: 1, padding: `${w * 0.05}px ${w * 0.1}px ${w * 0.08}px`, borderRadius: w * 0.09}}>free</div>
      </div>); })}</>
);

// ---------- one activity: before, during, after ----------
/** A heart-rate line across three stretches. drop: how far it settles, 0 flat … 1 calm. */
export const BeforeAfter: React.FC<{t: number; at: [number, number, number]; end: number; drop: number; photo: string; name: string; result?: string; resultAt?: number; y?: number; enter?: number}> = ({t, at, end, drop, photo, name, result, resultAt = 1e9, y = 560, enter = at[0] - 0.55}) => {
  const W = 880, H = 420, n = 180, ks = [go(t, at[0], at[1] - at[0], ease.inOut), go(t, at[1], at[2] - at[1], ease.inOut), go(t, at[2], end - at[2], ease.inOut)], draw = (ks[0] + ks[1] + ks[2]) / 3;
  const Y = (u: number) => { const calm = clamp((u - 0.3) / 0.5), e = calm * calm * (3 - 2 * calm); return 0.3 + e * 0.44 * drop + (Math.sin(u * 41) * 0.035 + Math.sin(u * 73 + 1) * 0.028 + Math.sin(u * 17) * 0.03) * (1 - 0.5 * e * drop); };
  const pts = Array.from({length: n + 1}, (_, i) => i / n).filter((u) => u <= draw), last = pts[pts.length - 1] ?? 0, k = spring(t, enter, 14, 0.75), r = spring(t, resultAt, 14, 0.6);
  return (
    <Abs x={100} y={y} w={W} h={960} s={{opacity: clamp(k * 2), transform: `translateY(${(1 - k) * 260}px)`}}>
      <div style={{position: 'absolute', left: 0, right: 0, top: 0, height: 360, borderRadius: 44, overflow: 'hidden', background: C.moss}}><Img src={staticFile(`photos/${photo}.jpg`)} style={{width: '100%', height: '100%', objectFit: 'cover', objectPosition: '50% 38%', filter: 'saturate(.58)', transform: `scale(${1.05 + (t - at[0]) * 0.012})`}} /><div style={{position: 'absolute', inset: 0, background: 'linear-gradient(transparent 35%, rgba(0,0,0,.7))'}} />
        <div style={{position: 'absolute', left: 40, bottom: 30, color: '#fff', fontFamily: DISPLAY, fontWeight: 540, fontSize: 84, letterSpacing: '-0.022em', lineHeight: 1}}>{name}</div>
        {result && r > 0 && <div style={{position: 'absolute', right: 36, bottom: 32, padding: '14px 32px', borderRadius: 60, background: C.platinum, color: C.ink, fontFamily: SANS, fontWeight: 600, fontSize: 50, letterSpacing: '-0.025em', transform: `scale(${r})`, transformOrigin: '100% 100%'}}>{result}</div>}</div>
      <div style={{position: 'absolute', left: 0, top: 390, width: W, height: H + 110, borderRadius: 44, background: C.card, overflow: 'hidden'}}>
        {['Before', 'During', 'After'].map((l, i) => <React.Fragment key={l}><div style={{position: 'absolute', left: (W / 3) * i, top: 0, width: W / 3, height: H, background: i === 1 ? '#EEF1E0' : 'transparent', opacity: ks[i] > 0 ? 1 : 0.5}} /><div style={{position: 'absolute', left: (W / 3) * i, top: H + 24, width: W / 3, textAlign: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 46, letterSpacing: '-0.02em', color: ks[i] > 0 ? C.ink : '#B9BBAD', transform: `scale(${1 + 0.12 * wobble(t, at[i], 6, 5)})`}}>{l}</div></React.Fragment>)}
        <svg width={W} height={H} style={{position: 'absolute', left: 0, top: 0, overflow: 'visible'}}><path d={pts.map((u, i) => `${i ? 'L' : 'M'}${(u * W).toFixed(1)} ${(Y(u) * H).toFixed(1)}`).join('')} fill="none" stroke={mix(C.hotLine, C.calm, clamp((last - 0.35) * 2) * drop)} strokeWidth={12} strokeLinecap="round" strokeLinejoin="round" />{draw > 0 && <circle cx={last * W} cy={Y(last) * H} r={17} fill={mix(C.hotLine, C.calm, clamp((last - 0.35) * 2) * drop)} />}</svg>
      </div>
    </Abs>
  );
};
/** A tall photo card with a name and one number. */
export const PhotoCard: React.FC<{k: number; x: number; y: number; w: number; h: number; photo: string; name: string; result: string; pos?: string; r?: number}> = ({k, x, y, w, h, photo, name, result, pos = '50% 40%', r = 0}) => (
  <Abs x={x} y={y} w={w} h={h} s={{borderRadius: 48, overflow: 'hidden', opacity: clamp(k * 2), transform: `translateY(${(1 - k) * 300}px) rotate(${r * k}deg)`, boxShadow: '0 40px 80px rgba(34,37,28,.2)', background: C.moss}}>
    <Img src={staticFile(`photos/${photo}.jpg`)} style={{width: '100%', height: '100%', objectFit: 'cover', objectPosition: pos, filter: 'saturate(.58)'}} /><div style={{position: 'absolute', inset: 0, background: 'linear-gradient(transparent 40%, rgba(0,0,0,.82))'}} />
    <div style={{position: 'absolute', left: 36, right: 24, bottom: 40, color: '#fff'}}><div style={{fontFamily: DISPLAY, fontWeight: 540, fontSize: 84, letterSpacing: '-0.022em', lineHeight: 1}}>{name}</div><div style={{fontFamily: SANS, fontWeight: 600, fontSize: 46, letterSpacing: '-0.025em', marginTop: 20, lineHeight: 1.15, whiteSpace: 'pre-line'}}>{result}</div></div>
  </Abs>
);
/** The sign-up form Doula doesn't have. */
export const NoSignUp: React.FC<{t: number; strike: number}> = ({t, strike}) => {
  const k = spring(t, 0, 14, 0.7), s = go(t, strike, 0.35, ease.inOut), fall = go(t, strike + 0.42, 0.6, ease.in);
  return <Abs x={170} y={760} w={740} h={640} s={{background: C.card, borderRadius: 52, boxShadow: '0 40px 90px rgba(34,37,28,.2)', opacity: clamp(k * 2), transform: `translateY(${(1 - k) * 400 + fall * 1300}px) rotate(${fall * 16}deg)`}}>
    <div style={{padding: '56px 60px', fontFamily: DISPLAY, fontWeight: 540, fontSize: 80, letterSpacing: '-0.022em', color: C.ink}}>Create account</div>
    {['Email', 'Password'].map((l, i) => <div key={l} style={{position: 'absolute', left: 60, right: 60, top: 220 + i * 136, height: 108, borderRadius: 28, background: '#F1F1E8', color: C.muted, fontFamily: SANS, fontWeight: 500, fontSize: 46, display: 'flex', alignItems: 'center', paddingLeft: 36}}>{l}</div>)}
    <div style={{position: 'absolute', left: 60, right: 60, top: 500, height: 96, borderRadius: 48, background: '#D6D7CB'}} />
    <svg width={740} height={640} style={{position: 'absolute', left: 0, top: 0, overflow: 'visible'}}><path d="M-30 610L770 40" stroke={C.hotLine} strokeWidth={30} strokeLinecap="round" strokeDasharray={990} strokeDashoffset={990 * (1 - s)} opacity={s > 0 ? 1 : 0} /></svg>
  </Abs>;
};
/** A few real lines of the app's source, coloured. lit: 0…1 marks the line that matters. */
export const Code: React.FC<{t: number; at: number; file: string; lines: [string, string][][]; lit: number; mark: number[]}> = ({t, at, file, lines, lit, mark}) => {
  const k = spring(t, at, 14, 0.7);
  return <Abs x={70} y={620} w={940} s={{background: '#1B1F16', borderRadius: 44, overflow: 'hidden', boxShadow: '0 50px 100px rgba(34,37,28,.28)', opacity: clamp(k * 2), transform: `translateY(${(1 - k) * 400}px)`, paddingBottom: 44}}>
    <div style={{height: 92, background: '#262B20', display: 'flex', alignItems: 'center', gap: 16, padding: '0 36px', color: '#AEB49E', fontFamily: SANS, fontWeight: 500, fontSize: 36}}>{['#D8694A', '#D9B15A', '#8FA768'].map((c) => <div key={c} style={{width: 24, height: 24, borderRadius: 24, background: c}} />)}<span style={{marginLeft: 14}}>{file}</span></div>
    <div style={{padding: '34px 0 0', fontFamily: "'JetBrains Mono','DejaVu Sans Mono',Menlo,monospace", fontSize: 38, lineHeight: 1.62, whiteSpace: 'pre'}}>{lines.map((l, i) => { const on = mark.includes(i), q = go(t, at + 0.2 + i * 0.07, 0.3); return <div key={i} style={{padding: '0 36px', opacity: q * (on ? 1 : 1 - lit * 0.6), background: on ? `rgba(197,213,152,${0.24 * lit})` : undefined, transform: `translateX(${(1 - q) * 30}px)`}}>{l.map(([s, c], j) => <span key={j} style={{color: c}}>{s}</span>)}{' '}</div>; })}</div>
  </Abs>;
};
