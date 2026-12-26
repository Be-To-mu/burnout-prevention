import React from 'react';
import type {Def} from '../def';
import {Abs, C, Fill, SANS, SERIF, Say, When, clamp, ease, go, lerp, mix, rand, spring, useVid, wobble} from '../lib';
import {Cursor, Ev, Hours, Phone} from '../ui';
import {Face, Stones} from '../brand';
import {CalendarDays, Lock, Sparkles} from 'lucide-react';
import {Type} from '../lib';
import {Ecg, Notif, Tap, pressAt} from '../ui';

// ---------- 6.1 ----------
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
const Post: React.FC<{y: number; who: string; tint: string; likes: number; heart: number; children: React.ReactNode}> = ({y, who, tint, likes, heart, children}) => (
  <div style={{position: 'absolute', left: 0, right: 0, top: y, height: 470, background: '#22261D'}}>
    <div style={{height: 52, display: 'flex', alignItems: 'center', gap: 10, padding: '0 14px', color: '#F3F1E8', fontSize: 15, fontWeight: 600}}><div style={{width: 32, height: 32, borderRadius: 32, background: tint}} />{who}</div>
    <div style={{height: 366, overflow: 'hidden', display: 'grid', placeItems: 'center'}}><div style={{width: 390, height: 390}}>{children}</div></div>
    <div style={{padding: '11px 14px', color: '#F3F1E8', fontSize: 15, fontWeight: 600, display: 'flex', gap: 8, alignItems: 'center'}}><svg width={24} height={24} viewBox="0 0 24 24" style={{transform: `scale(${1 + 0.3 * Math.sin(Math.PI * clamp(heart))})`}}><path d="M12 20.500s-8-4.800-8-11a4.500 4.500 0 0 1 8-2.800 4.500 4.500 0 0 1 8 2.800c0 6.200-8 11-8 11z" fill={heart > 0.4 ? '#E2604E' : 'none'} stroke={heart > 0.4 ? '#E2604E' : '#F3F1E8'} strokeWidth={2} /></svg>{likes}</div>
  </div>
);
const Lights: React.FC<{y: number; o: number}> = ({y, o}) => {
  const {t, beat} = useVid();
  const pts = Array.from({length: 11}, (_, i) => { const x = -20 + i * 112, p = (i % 5) / 5; return [x, y + 70 * Math.sin(Math.PI * p) + (i % 5 === 0 ? 0 : 8)]; });
  return (
    <svg width={1080} height={320} style={{position: 'absolute', left: 0, top: 0, opacity: o}}>
      <path d={`M-40 ${y - 6}Q260 ${y + 150} 540 ${y - 2}T1120 ${y - 6}`} stroke="#4B5140" strokeWidth={5} fill="none" />
      {pts.map(([x], i) => { const q = x / 1080, yy = y + 74 * Math.abs(Math.sin(q * Math.PI * 2)) * (q < 0.5 ? 1 : -1), on = Math.floor(t / beat) % 3 === i % 3 ? 1 : 0.38, c = ['#E98B66', '#F2D27A', '#A9C57A'][i % 3]; return <g key={i} transform={`translate(${x} ${yy + 22})`}><circle r={52} fill={c} opacity={0.16 * on} /><rect x={-8} y={-20} width={16} height={16} rx={3} fill="#4B5140" /><ellipse rx={15} ry={21} cy={12} fill={c} opacity={0.35 + 0.65 * on} /></g>; })}
    </svg>
  );
};
const Christmas: React.FC = () => {
  const {t, R, at, beat} = useVid();
  const day = go(t, at('doula') - 0.1, 0.9, ease.inOut), out = go(t, R - 0.35, 0.4, ease.in), ink = day > 0.5 ? C.ink : C.platinum;
  const step = (k: number) => go(t, 0.45 + k * beat * 2, 0.55, ease.inOut), scroll = (step(0) + step(1) + step(2)) * 470;
  const tug = at('move'), pull = t > tug && t < tug + 0.42 ? ease.out(clamp((t - tug) / 0.42)) * -74 : t >= tug + 0.42 ? -74 * Math.exp(-(t - tug - 0.42) * 9) * Math.cos((t - tug - 0.42) * 26) : 0;
  const card = spring(t, R - 0.12, 13, 0.78), rec = spring(t, at('protects') + 0.02, 13, 0.68), next = spring(t, at('after') + 0.1, 13, 0.68);
  const glow = go(t, at('protects'), 0.8);
  return (
    <>
      <Fill s={{background: mix(C.night, C.platinum, day)}} />
      <Fill s={{background: 'radial-gradient(900px 700px at 50% 68%, rgba(233,139,102,.20), transparent 70%)', opacity: 1 - day}} />
      <Lights y={92} o={1 - day} />
      <Say lines={[0, 1]} whole hi={['christmas']} mark="#8E3B2E" color={C.platinum} dim={0.45} y={262} out={R - 0.35} />
      <When to={R + 0.1}>
        <Phone x={148} y={840 + out * 1200 + (1 - go(t, -0.3, 0.6)) * 60} z={1.9} rz={-2.500 + t * 0.35} ry={7} dark bg="#22261D" time="23:48">
          <div style={{position: 'absolute', left: 0, right: 0, top: 54 - scroll}}>
            {[['mum & dad', '#C4684A', <Tree key="a" t={t} />], ['the cousins', '#7F9A56', <Family key="b" />], ['sam', '#D9B15A', <Dinner key="c" />], ['jules', '#7C88A8', <Tree key="d" t={t + 2} />]].map(([who, c, el], i) => (
              <Post key={i} y={i * 470} who={who as string} tint={c as string} likes={[84, 131, 97, 62][i] + (t > 0.35 + i * beat * 2 ? 1 : 0)} heart={(t - 0.1 - i * beat * 2) / 0.3}>{el}</Post>
            ))}
          </div>
        </Phone>
      </When>
      <When from={R - 0.2}>
        <Hours y={880} o={card} color={mix('#2E3327', C.line, day)} />
        <Say lines={[2, 3]} color={ink} hi={['shift', 'after']} mark={day > 0.5 ? C.olive : '#8E3B2E'} y={262} size={108} />
        <Fill s={{transform: `translateY(${(1 - card) * 900}px)`, opacity: clamp(card * 2)}}>
          <Abs x={80} y={818} w={300} s={{fontFamily: SERIF, fontWeight: 540, fontSize: 50, color: ink, letterSpacing: '-0.03em', opacity: 0.8}}>25 December</Abs>
          <Ev x={80} y={900} w={880} h={262} r={34} kind="hot" size={58} title="Shift" sub="07:00–19:00" s={{transform: `translateY(${pull}px) rotate(${pull * 0.018}deg)`, boxShadow: `0 ${20 - pull * 0.4}px 50px rgba(0,0,0,.22)`}}>
            <div style={{position: 'absolute', right: 36, top: 34, width: 84, height: 84, borderRadius: 84, background: C.most, display: 'grid', placeItems: 'center', transform: `scale(${1 + 0.24 * Math.max(0, wobble(t, tug + 0.42, 5, 7))}) rotate(${wobble(t, tug + 0.42, 9, 6) * 14}deg)`}}><Lock size={42} color="#fff" strokeWidth={2.600} /></div>
          </Ev>
          <div style={{position: 'absolute', left: 80, top: 1184, width: 880, height: 140, borderRadius: 34, boxShadow: `0 0 ${130 * glow}px ${46 * glow}px rgba(197,213,152,.75)`, opacity: glow}} />
          <Ev x={80} y={1184} w={880} h={140} r={34} kind="calm" size={50} title="Recover" sub="19:00–19:20" s={{transform: `scale(${lerp(0.7, 1, rec)}, ${rec})`, transformOrigin: '50% 0%', opacity: clamp(rec * 2)}} />
          <Abs x={80} y={1352} w={500} s={{fontFamily: SERIF, fontWeight: 540, fontSize: 50, color: ink, letterSpacing: '-0.03em', opacity: 0.8 * clamp(next * 2)}}>26 December</Abs>
          <Ev x={80} y={1428} w={880} h={140} r={34} kind="calm" size={50} title="Walk" sub="10:00–10:30" s={{transform: `scale(${lerp(0.7, 1, next)}, ${next})`, transformOrigin: '50% 0%', opacity: clamp(next * 2)}} />
        </Fill>
      </When>
    </>
  );
};

// ---------- 6.2 ----------
const Appraisal: React.FC = () => {
  const {t, R, at} = useVid();
  // Three approaches, each one closer, none of them a click.
  const tries = [[0.25, 0.5], [1.1, 0.72], [1.95, 0.93]].map(([a, d]) => d * go(t, a, 0.42, ease.inOut) * (1 - go(t, a + 0.5, 0.24, ease.in)));
  const near = Math.max(...tries), shake = near > 0.55 ? Math.sin(t * 70) * (near - 0.55) * 14 : 0;
  const tuck = go(t, R - 0.3, 0.55, ease.inOut), open = go(t, at('after', 0, 1) + 0.12, 0.5, ease.inOut), prep = spring(t, at('prep') - 0.04, 13, 0.66), rec = spring(t, at('recovery') - 0.04, 13, 0.66);
  const W = lerp(860, 880, tuck), H = lerp(560, 230, tuck), Y = lerp(960, 1110, tuck), X = lerp(110, 80, tuck);
  return (
    <>
      <Fill s={{background: mix(C.olive, C.platinum, tuck)}} />
      <Say lines={[0]} whole hi={["can't", 'open']} mark={C.platinum} out={R - 0.3} size={116} />
      <Hours y={900} o={tuck} />
      <When from={R - 0.1}><Say lines={[1, 2, 3]} hi={['prep', 'recovery']} /></When>
      <Abs x={X} y={Y + near * -14} w={W} h={H} s={{transform: `rotate(${shake * 0.12 - 3 * (1 - tuck)}deg) translateX(${shake}px)`}}>
        <div style={{position: 'absolute', inset: 0, borderRadius: lerp(38, 34, tuck), background: mix('#FFFEFB', C.hot, tuck), boxShadow: '0 40px 80px rgba(34,37,28,.20)', overflow: 'hidden'}}>
          <svg width="100%" height="100%" viewBox="0 0 860 560" preserveAspectRatio="none" style={{opacity: 1 - go(t, R - 0.3, 0.3)}}><path d="M0 560L340 268M860 560L520 268" stroke={C.line} strokeWidth={5} /><path d="M0 0H860L470 318Q430 350 390 318Z" fill="#F4F3EA" stroke={C.line} strokeWidth={5} /></svg>
          <div style={{position: 'absolute', left: 0, top: 0, bottom: 0, width: 14 * tuck, background: C.hotLine}} />
        </div>
        <div style={{position: 'absolute', left: lerp(W / 2 - 250, 46, tuck), top: lerp(H - 158, 58, tuck), width: 520, textAlign: tuck > 0.5 ? 'left' : 'center', fontFamily: SANS, fontWeight: 600, fontSize: lerp(50, 56, tuck), letterSpacing: '-0.025em', color: tuck > 0.5 ? C.most : C.ink, whiteSpace: 'nowrap'}}>Year-end review<div style={{fontSize: 42, fontWeight: 500, opacity: 0.72 * tuck, height: 50 * tuck}}>Thu 14:00–14:45</div></div>
        <div style={{position: 'absolute', right: -16, top: -16, width: 62, height: 62, borderRadius: 62, background: C.hotLine, border: '8px solid #fff', opacity: 1 - tuck, transform: `scale(${1 + Math.max(0, Math.sin(t * 7)) * 0.12})`}} />
        <svg width={104} height={104} viewBox="0 0 24 24" style={{position: 'absolute', right: 44, top: 62, opacity: go(t, R + 0.1, 0.3)}} fill="none" stroke={mix(C.most, C.calm, open)} strokeWidth={1.700} strokeLinecap="round" strokeLinejoin="round">
          <path d="M3 9.500V19a1.500 1.500 0 0 0 1.500 1.500h15A1.500 1.500 0 0 0 21 19V9.500" /><path d={`M3 9.500L12 ${lerp(15.500, 3.500, open)}L21 9.500`} /><path d="M3 9.500L12 15.500L21 9.500" opacity={open} /><path d="M8.500 9l2.500 2.500 4.500-5" strokeWidth={2.200} opacity={open} />
        </svg>
      </Abs>
      <Ev x={80} y={940} w={880} h={148} r={34} kind="calm" size={52} title="Prep" sub="15 min" s={{transform: `translateY(${(1 - prep) * -240}px) scaleY(${lerp(0.5, 1, prep)})`, opacity: clamp(prep * 2.5), transformOrigin: '50% 100%'}} />
      <Ev x={80} y={1362} w={880} h={190} r={34} kind="calm" size={52} title="Recover" sub="20 min" s={{transform: `translateY(${(1 - rec) * 260}px) scaleY(${lerp(0.5, 1, rec)})`, opacity: clamp(rec * 2.5), transformOrigin: '50% 0%'}} />
      <When to={R + 0.2}><Cursor x={lerp(1010, 600, near) + shake * 2} y={lerp(1700, 1290, near) + tuck * 700} size={124} press={0} /></When>
    </>
  );
};

// ---------- 6.3 ----------
const Dots: React.FC<{y: number; o: number; t: number}> = ({y, o, t}) => (
  <div style={{position: 'absolute', left: 210, top: y, width: 220, height: 124, borderRadius: 62, background: '#363B2E', opacity: o, transform: `scale(${lerp(0.7, 1, o)})`, transformOrigin: '0% 50%', display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 22}}>
    {[0, 1, 2].map((i) => <div key={i} style={{width: 28, height: 28, borderRadius: 28, background: '#B9BEAA', transform: `translateY(${-14 * Math.max(0, Math.sin(t * 8 - i * 0.9))}px)`}} />)}
  </div>
);
const Chat: React.FC = () => {
  const {t, R, beat} = useVid();
  const day = go(t, R - 0.15, 0.5, ease.inOut), dread = clamp(t / R), on = (a: number, b: number) => go(t, a, 0.2) * (1 - go(t, b, 0.15));
  const typing = Math.max(on(0.7, 1.75), on(2.6, 3.5), on(4.25, 5.35)), thump = Math.max(0, Math.sin((t / beat) * Math.PI * 2)) ** 6;
  const w = spring(t, R + 0.05, 13, 0.7), n = spring(t, R + beat * 1.1, 13, 0.6), tag = spring(t, R + beat * 1.6, 14, 0.5), guard = spring(t, R + beat * 2.3, 12, 0.62);
  return (
    <>
      <Fill s={{background: mix('#14160F', C.platinum, day)}} />
      <When to={R + 0.3}>
        <Fill s={{opacity: 1 - day, transform: `scale(${1 + dread * 0.13 + thump * 0.006 * dread})`, transformOrigin: '42% 30%'}}>
          <div style={{position: 'absolute', left: 80, top: 430, width: 104, height: 104, borderRadius: 104, background: '#5C6450', color: '#E9EBDD', display: 'grid', placeItems: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 46}}>M</div>
          <div style={{position: 'absolute', left: 210, top: 250, width: 640, padding: '44px 52px 52px', borderRadius: '64px 64px 64px 18px', background: '#363B2E', color: C.platinum, fontFamily: SERIF, fontWeight: 560, fontSize: 112, letterSpacing: '-0.038em', lineHeight: 1.02}}>can we chat tomorrow?</div>
          <Dots y={606} o={typing} t={t} />
          <Type items={[{text: 'no context.', at: 1.75, ghost: 0.26}, {text: 'no agenda.', at: 3.5, ghost: 0.26}]} color={C.platinum} size={132} x={210} y={800} />
          <div style={{position: 'absolute', left: -60, top: 1210, opacity: 0.35 + dread * 0.65}}><Ecg w={1200} h={330} t={t} bpm={60 / beat * (1 + dread * 0.6)} color={mix('#8C9A74', C.ember, dread)} sw={9} amp={0.4 + dread * 0.75} /></div>
          <Fill s={{background: `radial-gradient(900px 1000px at 45% 34%, transparent ${lerp(90, 45, dread)}%, rgba(0,0,0,.62))`}} />
        </Fill>
      </When>
      <When from={R - 0.05}>
        <Type items={[{text: 'Doula spots the next one coming', at: R + 0.05, hi: ['next']}]} size={132} stagger={0.08} />
        <Hours y={820} n={6} gap={150} o={w} />
        <Ev x={80} y={800} w={880} h={170} r={36} kind="hot" size={54} title="Quick chat" sub="Tue 10:00" s={{transform: `translateY(${(1 - w) * 300}px)`, opacity: clamp(w * 2) * (1 - 0.4 * clamp(n))}}><div style={{position: 'absolute', right: 20, top: 20}}><Ecg w={400} h={130} t={t} bpm={116} color={C.hotLine} sw={7} /></div></Ev>
        <Ev x={80} y={1110} w={880} h={92} r={30} size={44} kind="calm" title="Prep" s={{transform: `translateY(${(1 - guard) * 90}px)`, opacity: clamp(guard * 2)}} />
        <Ev x={80} y={1216} w={880} h={170} r={36} kind="hot" size={54} title="Quick chat" sub="Thu 16:00" s={{transform: `translateY(${(1 - n) * 340}px)`, opacity: clamp(n * 2), boxShadow: `0 0 0 ${8 * clamp(tag)}px ${C.hotLine}`, zIndex: 3}}>
          <div style={{position: 'absolute', right: 34, top: 43, height: 84, padding: '0 30px', borderRadius: 42, background: C.most, color: '#fff', display: 'flex', alignItems: 'center', gap: 14, fontWeight: 600, fontSize: 38, transform: `scale(${tag})`}}><CalendarDays size={38} />coming up</div></Ev>
        <Ev x={80} y={1400} w={880} h={112} r={30} size={44} kind="calm" title="Recover" s={{transform: `translateY(${(1 - guard) * -90}px)`, opacity: clamp(guard * 2)}} />
      </When>
    </>
  );
};

// ---------- 6.4 ----------
const Toggle: React.FC<{k: number; w: number; hot?: string}> = ({k, w, hot = C.hotLine}) => (
  <div style={{width: w, height: w * 0.6, borderRadius: w, background: mix('#D8DACC', hot, k), position: 'relative'}}><div style={{position: 'absolute', top: w * 0.05, left: lerp(w * 0.05, w * 0.45, k), width: w * 0.5, height: w * 0.5, borderRadius: w, background: '#fff', boxShadow: '0 6px 14px rgba(0,0,0,.2)'}} /></div>
);
const TASKS = [620, 480, 560, 410, 590];
const OnAllDay: React.FC = () => {
  const {t, R, at} = useVid();
  const onAt = at('on') - 0.12, calm = at('doula') - 0.12, wall = go(t, R - 0.25, 0.4), clear = go(t, calm + 0.35, 0.5, ease.inOut), rec = spring(t, at('recovery') - 0.05, 13, 0.62);
  const cols = 4, rows = 7, buzz = go(t, onAt, 0.4) * (1 - go(t, calm, 0.3));
  return (
    <>
      <Fill s={{background: mix(mix(C.platinum, '#F0C4AF', go(t, onAt, 0.5)), C.platinum, go(t, calm, 0.6))}} />
      <Say lines={[0, 1]} whole hi={['good', "isn't"]} out={R - 0.3} size={106} />
      <When from={R - 0.1} to={calm + 0.5}><Say lines={[2]} hi={['on']} mark={C.ember} size={118} out={calm} /></When>
      <When from={calm + 0.1}><Say lines={[3]} hi={['recovery', 'back-to-backs']} size={112} /></When>
      <When to={R + 0.2}>
        <Abs x={90} y={790 + wall * 1200} w={900} s={{background: C.card, border: `2px solid ${C.line}`, borderRadius: 54, boxShadow: '0 40px 90px rgba(34,37,28,.15)', padding: '34px 0'}}>
          {TASKS.map((w, i) => { const a = 0.3 + i * 0.4, k = spring(t, a, 18, 0.5), s = go(t, a + 0.05, 0.25); return (
            <div key={i} style={{display: 'flex', alignItems: 'center', gap: 38, height: 144, padding: '0 54px'}}>
              <svg width={84} height={84} viewBox="0 0 24 24" style={{overflow: 'visible'}}><circle cx={12} cy={12} r={10.500} fill="none" stroke={C.granite} strokeWidth={1.600} /><g transform={`translate(12 12) scale(${k}) translate(-12 -12)`}><circle cx={12} cy={12} r={11.300} fill={C.calm} /><path d="M7 12.500l3.300 3.300L17 9" stroke="#fff" strokeWidth={2.400} fill="none" strokeLinecap="round" strokeLinejoin="round" /></g></svg>
              <div style={{width: w, height: 34, borderRadius: 17, background: mix('#DADCCE', C.olive, s)}} />
            </div>); })}
        </Abs>
      </When>
      <When from={R - 0.25}>
        <Fill s={{opacity: wall * (1 - clear), transform: `scale(${1 + clear * 0.08})`}}>
          {Array.from({length: cols * rows}, (_, i) => { const c = i % cols, r = Math.floor(i / cols), k = spring(t, onAt + (c + r) * 0.035, 20, 0.7) - go(t, calm + r * 0.05, 0.18), j = buzz * 7; return <Abs key={i} x={78 + c * 238 + Math.sin(t * 61 + i * 7) * j} y={620 + r * 176 + Math.cos(t * 53 + i * 5) * j}><Toggle k={clamp(k)} w={200} /></Abs>; })}
        </Fill>
      </When>
      <When from={calm + 0.3}>
        <Hours y={840} n={6} gap={150} o={clear} />
        {['Standup', 'Client call', 'Review'].map((n, i) => <Ev key={n} x={80} y={820 + i * 156} w={880} h={150} r={30} size={54} kind="hot" title={n} s={{transform: `translateY(${(1 - spring(t, calm + 0.32 + i * 0.07, 14, 0.72)) * 500}px)`, opacity: clear}} />)}
        <Ev x={80} y={1296} w={880} h={220} r={36} size={62} kind="calm" title="Recover" sub="20 min" s={{transform: `scale(${lerp(0.85, 1, rec)}, ${rec})`, transformOrigin: '50% 0%', opacity: clamp(rec * 2)}}>
          <div style={{position: 'absolute', right: 44, top: 60}}><Toggle k={1 - go(t, at('after') - 0.1, 0.25, ease.inOut)} w={164} hot={C.moss} /></div>
        </Ev>
      </When>
    </>
  );
};

// ---------- 6.5 ----------
const BARS = [58, 26, 84, 34, 20, 66, 30, 0, 44, 22, 78, 28, 52, 24, 40];
const NoTime: React.FC = () => {
  const {t, R, at} = useVid();
  const stop = go(t, R - 0.3, 0.45, ease.inOut), y = t * 2300, sc0 = at('finds') - 0.1, sc1 = at('gaps') + 0.05, scan = go(t, sc0, sc1 - sc0, ease.lin), brk = spring(t, at('break') - 0.08, 12, 0.55), beep = go(t, sc1, 0.12);
  const GAP = 232, total = BARS.reduce((s, b) => s + (b || GAP), 0) + (BARS.length - 1) * 8; let x = 80; const k = 880 / total, laserStop = BARS.slice(0, 7).reduce((s, b) => s + (b + 8) * k, 80) + (GAP * k) / 2;
  return (
    <>
      <Fill s={{background: mix('#E9A78A', C.platinum, stop)}} />
      <Say lines={[0, 1]} whole hi={['eat', 'pee']} mark="#F7D9CB" out={R - 0.3} size={138} />
      <When from={R - 0.1}><Say lines={[2, 3]} hi={['gaps', 'break']} size={118} /></When>
      <When to={R + 0.2}>
        <Fill s={{maskImage: 'linear-gradient(transparent 700px, #000 800px)', opacity: 1 - stop}}>
          {Array.from({length: 13}, (_, i) => { const H = 172, span = 13 * H, yy = 1980 - ((y + i * H) % span); return <Ev key={i} x={80} y={yy} w={620} h={160} r={30} size={56} kind={i % 3 === 1 ? 'hot' : 'plain'} title={['Ward round', 'Handover', 'Clinic', 'Admissions', 'Discharge', 'Notes', 'Teaching'][i % 7]} s={{background: i % 3 === 1 ? '#FBE3D8' : C.card}} />; })}
          <svg width={270} height={270} viewBox="0 0 100 100" style={{position: 'absolute', left: 736, top: 800}}><circle cx={50} cy={50} r={45} fill={C.card} stroke={C.ink} strokeWidth={6} /><path d="M50 50V24" stroke={C.ink} strokeWidth={6} strokeLinecap="round" transform={`rotate(${t * 90} 50 50)`} /><path d="M50 50V14" stroke={C.hotLine} strokeWidth={4.500} strokeLinecap="round" transform={`rotate(${t * 1080} 50 50)`} /><circle cx={50} cy={50} r={5} fill={C.ink} /></svg>
        </Fill>
      </When>
      <When from={R - 0.3}>
        <Fill s={{opacity: stop, transform: `scaleY(${lerp(0.7, 1, stop)})`, transformOrigin: '50% 1150px'}}>
          {BARS.map((b, i) => { const w = (b || GAP) * k, left = x; x += w + 8 * k; const passed = 80 + scan * (laserStop - 80) > left; return b ? <div key={i} style={{position: 'absolute', left, top: 850, width: w, height: 560, borderRadius: Math.min(16, w / 2.5), background: mix(C.moss, C.hotLine, passed ? 0.92 : 0)}} />
            : <React.Fragment key={i}><div style={{position: 'absolute', left, top: 850, width: w, height: 560, borderRadius: 26, border: `6px dashed ${C.calm}`, boxSizing: 'border-box', opacity: beep * (1 - clamp(brk * 3))}} />
              <div style={{position: 'absolute', left: left - 26, top: 822, width: w + 52, height: 616, borderRadius: 40, background: C.olive, transform: `scale(${lerp(0.6, 1, brk)}, ${brk})`, opacity: clamp(brk * 2), boxShadow: '0 30px 60px rgba(34,37,28,.24)', display: 'grid', placeItems: 'center', textAlign: 'center', zIndex: 4}}><div style={{fontFamily: SERIF, fontWeight: 560, fontSize: 78, letterSpacing: '-0.035em', color: C.ink, lineHeight: 1.05}}>Break<div style={{fontFamily: SANS, fontWeight: 600, fontSize: 40, letterSpacing: '-0.02em', color: C.calm, marginTop: 14}}>30 min</div></div></div></React.Fragment>; })}
          {['08:00', '18:00'].map((l, i) => <Abs key={l} x={i ? 760 : 80} y={1440} w={200} s={{textAlign: i ? 'right' : 'left', fontFamily: SANS, fontWeight: 600, fontSize: 42, color: C.muted}}>{l}</Abs>)}
          <div style={{position: 'absolute', left: 80 + scan * (laserStop - 80) - 5, top: 800, width: 10, height: 660, borderRadius: 5, background: '#E2502E', boxShadow: '0 0 44px 14px rgba(226,80,46,.55)', opacity: go(t, sc0 - 0.1, 0.1) * (1 - go(t, sc1 + 0.12, 0.2)), zIndex: 5}} />
        </Fill>
      </When>
    </>
  );
};

// ---------- 6.6 ----------
const AiBoss: React.FC = () => {
  const {t, R} = useVid();
  const type = clamp((t - 0.15) / 2.5), shrink = go(t, 3.0, 0.55, ease.inOut), out = go(t, R - 0.3, 0.4, ease.in), n = spring(t, R + 0.45, 13, 0.62), rest = go(t, R + 0.7, 0.5);
  const bars = [760, 690, 740, 0, 720, 560], per = 1 / bars.length, blink = [3.95, 4.7, 4.92].some((b) => Math.abs(t - b) < 0.075);
  const look: [number, number] = t < 3.9 ? [0, -1.300] : t < R + 0.4 ? [0, 0] : [0, -0.9];
  return (
    <>
      <Fill s={{background: mix('#D9DDE6', C.platinum, go(t, R - 0.2, 0.5))}} />
      <Type items={[{text: 'my manager used AI to tell me to work harder', at: -1, hi: ['ai']}]} mark="#B7C0D8" out={R - 0.3} size={118} />
      <When from={R}><Type items={[{text: 'ours tells you to rest', at: R + 0.05, hi: ['rest']}]} size={150} stagger={0.08} /></When>
      <div style={{position: 'absolute', left: 90, top: 760, width: 900, height: 800, borderRadius: 50, background: C.card, boxShadow: '0 40px 90px rgba(50,60,90,.22)', overflow: 'hidden', transform: `translateY(${-shrink * 60 - out * 100}px) scale(${1 - shrink * 0.42})`, transformOrigin: '50% 0%', opacity: 1 - out}}>
        <div style={{height: 130, background: '#6E7F9C', display: 'flex', alignItems: 'center', padding: '0 50px', gap: 26, color: '#fff'}}><Sparkles size={64} style={{transform: `rotate(${Math.sin(t * 5) * 14}deg) scale(${1 + Math.sin(t * 9) * 0.07 * (1 - shrink)})`}} /><div style={{width: 330, height: 32, borderRadius: 16, background: 'rgba(255,255,255,.5)'}} /></div>
        {bars.map((w, i) => { const k = clamp((type - i * per) / per); return w ? <div key={i} style={{position: 'absolute', left: 60, top: 190 + i * 94, width: w * k, height: 36, borderRadius: 18, background: '#DDE0E4'}} />
          : <div key={i} style={{position: 'absolute', left: 60, top: 190 + i * 94 - 26, fontFamily: SANS, fontWeight: 600, fontSize: 72, letterSpacing: '-0.03em', color: C.ink, whiteSpace: 'nowrap', clipPath: `inset(-10px ${(1 - k) * 100}% -10px 0)`}}><span style={{background: '#CBD3E6', borderRadius: 14, padding: '2px 16px', marginLeft: -16}}>work harder</span></div>; })}
        {type < 1 && (() => { const i = Math.min(bars.length - 1, Math.floor(type / per)), k = clamp((type - i * per) / per); return <div style={{position: 'absolute', left: 66 + (bars[i] || 420) * k, top: 180 + i * 94, width: 7, height: 56, background: '#6E7F9C'}} />; })()}
      </div>
      <Abs x={290} y={lerp(1920, 1165, spring(t, 3.05, 11, 0.7)) - rest * 60}><Stones size={500} place={(i) => ({r: Math.sin(t * 1.500 + i) * 1.200, sy: 1 + Math.sin(t * 2.400) * 0.012 + rest * Math.sin(t * 2.400) * 0.02})}><Face y={302} tired={t < R + 0.4 ? 0.52 : 0} look={look} blink={blink} happy={rest} /></Stones></Abs>
      <When from={R + 0.4}><div style={{position: 'absolute', left: 80 / 2.25, top: 740 / 2.25, zoom: 2.25, width: 400, transform: `translateY(${(1 - n) * -60}px) scale(${lerp(0.8, 1, n)})`, opacity: clamp(n * 2)}}><Notif title="Time to recover" body="Book Walk 17:30–18:00?" s={{border: `0.7px solid ${C.line}`}} /></div></When>
    </>
  );
};

// ---------- 6.7 ----------
const Commute: React.FC = () => {
  const {t, R} = useVid();
  const eve = go(t, 6.1, 1.400, ease.soft), sway = Math.sin(t * 7.5) * 2.500 + Math.sin(t * 3.100) * 3, b = spring(t, 6.9, 12, 0.66), W = 920, H = 700;
  const slow = lerp(1, 0.12, go(t, 6.0, 2.200, ease.soft)), dist = t < 6 ? t : 6 + (t - 6) * lerp(1, slow, 0.6);
  const layer = (speed: number, n: number, seed: number, el: (i: number) => React.ReactNode, span: number) => Array.from({length: n}, (_, i) => { const x = (((i * span) / n + rand(i + seed) * 40 - dist * speed) % span + span) % span - 260; return <g key={i} transform={`translate(${x} 0)`}>{el(i)}</g>; });
  const sky = [mix('#E8946B', '#26304A', eve), mix('#F2C08F', '#4C5A78', eve), mix('#F7E0BE', '#8C93A5', eve)];
  return (
    <>
      <Fill s={{background: mix('#2A2F25', '#20261B', eve)}} />
      <Type items={[{text: '75 minutes each way.', at: -1, hi: ['75']}, {text: 'for five years.', at: 1.800, ghost: 0.35, hi: ['five', 'years']}]} color={C.platinum} mark="#8A4A31" out={R - 0.3} size={112} />
      <Type items={[{text: "Doula can't fix your commute.", at: R + 0.05}, {text: 'it can protect your evening.', at: 6.0, hi: ['evening']}]} color={C.platinum} mark="#5F7A3F" size={112} stagger={0.075} />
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
      <Abs x={640} y={1212 + sway * 1.600}><Stones size={350} boost={1.900} place={(i) => ({r: Math.sin(t * 7.500 - i * 0.7) * (1.200 + i * 0.7), x: Math.sin(t * 7.500 - i * 0.7) * i * 3})}><Face x={530} y={302} tired={lerp(0.62, 0, go(t, 6.9, 0.4))} happy={go(t, 6.9, 0.4)} look={[-1.200, -0.2]} blink={Math.abs((t % 2.300) - 1.500) < 0.07} /></Stones></Abs>
      <Ev x={130} y={1300} w={500} h={196} r={40} kind="calm" size={58} title="Walk" sub="19:00–19:30" s={{transform: `scale(${b}) rotate(${(1 - b) * -8}deg)`, opacity: clamp(b * 2), boxShadow: '0 30px 60px rgba(0,0,0,.4)'}} />
    </>
  );
};

// ---------- 6.8 ----------
const Stay: React.FC = () => {
  const {t, R, at} = useVid();
  const full = "I can't afford to stop working, but I probably should", keep = "I can't afford to stop working".length, del = clamp((t - 2.35) / 0.55), text = full.slice(0, Math.round(lerp(full.length, keep, del)));
  const inn = spring(t, R - 0.02, 12, 0.8), n = spring(t, R + 0.35, 13, 0.64), tap = at('stay') + 0.15, done = spring(t, tap + 0.1, 13, 0.62), caret = del > 0 && del < 1 ? 1 : Math.sin(t * 9) > -0.2 ? 1 : 0;
  return t < R ? (
    <>
      <Fill s={{background: '#0F110C'}} />
      <Fill s={{background: 'radial-gradient(820px 620px at 50% 70%, rgba(190,205,222,.34), transparent 72%)', opacity: 0.92 + Math.sin(t * 13) * 0.03}} />
      <Abs x={80} y={262} w={900} s={{fontFamily: SERIF, fontWeight: 560, fontSize: 124, lineHeight: 1.03, letterSpacing: '-0.038em', color: C.platinum}}>{text}<span style={{display: 'inline-block', width: 9, height: 112, background: C.ember, marginLeft: 12, verticalAlign: '-0.16em', opacity: caret}} /></Abs>
      <Fill s={{transform: `scale(${1 + t * 0.014})`, transformOrigin: '50% 72%'}}>
        <div style={{position: 'absolute', left: 215, top: 1010, width: 650, height: 430, borderRadius: '34px 34px 10px 10px', background: '#23271D', padding: 20, boxSizing: 'border-box'}}><div style={{width: '100%', height: '100%', borderRadius: 18, background: '#DDE5EC', overflow: 'hidden', position: 'relative'}}>
          <div style={{height: 52, background: '#C3CED9'}} />{Array.from({length: 18}, (_, i) => rand(i + 2) > 0.12 && <div key={i} style={{position: 'absolute', left: 22 + (i % 6) * 96, top: 74 + Math.floor(i / 6) * 100, width: 84, height: 88, borderRadius: 10, background: rand(i) > 0.62 ? '#D9A48D' : '#A9B9C8'}} />)}</div></div>
        <div style={{position: 'absolute', left: 120, top: 1440, width: 840, height: 46, borderRadius: '8px 8px 40px 40px', background: 'linear-gradient(#3A4031,#1C2016)'}} />
        <div style={{position: 'absolute', left: 0, right: 0, top: 1486, height: 500, background: 'linear-gradient(#1A1D14,#0B0D08)'}} />
        <div style={{position: 'absolute', left: 872, top: 1346, width: 96, height: 100, borderRadius: '10px 10px 30px 30px', background: '#4B5440'}} /><div style={{position: 'absolute', left: 954, top: 1366, width: 40, height: 50, borderRadius: 24, border: '11px solid #4B5440', boxSizing: 'border-box'}} />
      </Fill>
    </>
  ) : (
    <>
      <Fill s={{background: C.platinum}} />
      <Say lines={[0]} hi={['stay']} size={136} />
      <Phone x={148} y={lerp(1000, 800, inn)} z={1.94} dark cover={false} bg="#6E8351" time="17:12">
        <div style={{position: 'absolute', inset: 0, background: 'linear-gradient(165deg,#B7C596,#7C9160 55%,#4A5B37)'}} />
        <div style={{position: 'absolute', left: 0, right: 0, top: 70, textAlign: 'center', color: '#fff', fontSize: 92, fontWeight: 600, letterSpacing: '-0.04em'}}>17:12</div>
        <div style={{position: 'absolute', left: 14, right: 14, top: 206, transform: `translateY(${(1 - n) * -30}px) scale(${lerp(0.86, 1, n)})`, opacity: clamp(n * 2)}}>
          <Notif title="Time to recover" body="Book Walk 17:30–18:00?" />
          <div style={{marginTop: 9, display: 'flex', gap: 9}}>{['Book it', 'Dismiss'].map((l, i) => <div key={l} style={{flex: 1, height: 52, borderRadius: 18, background: i ? 'rgba(255,254,251,.72)' : mix('#FFFEFB', C.olive, done), display: 'grid', placeItems: 'center', fontWeight: 600, fontSize: 17, transform: `scale(${1 - (i ? 0 : pressAt(t, tap) * 0.06)})`}}>{l}</div>)}</div>
        </div>
        <div style={{position: 'absolute', left: 14, right: 14, top: 372, transform: `scale(${lerp(0.7, 1, done)})`, opacity: clamp(done * 2), background: C.card, borderRadius: 24, padding: 14}}>
          <div style={{background: C.olive, borderRadius: 16, padding: '16px 18px', display: 'flex', alignItems: 'center'}}><div><div style={{fontSize: 23, fontWeight: 600, letterSpacing: '-0.02em'}}>Walk</div><div style={{fontSize: 17, fontWeight: 500, color: C.calm, marginTop: 3}}>17:30–18:00</div></div>
            <svg width={44} height={44} viewBox="0 0 24 24" style={{marginLeft: 'auto', transform: `scale(${spring(t, tap + 0.25, 16, 0.5)})`}}><circle cx={12} cy={12} r={11} fill={C.moss} /><path d="M7 12.500l3.300 3.300L17 9" stroke="#fff" strokeWidth={2.400} fill="none" strokeLinecap="round" strokeLinejoin="round" /></svg></div></div>
        <Tap at={tap} x={104} y={314} from={[110, 190]} size={50} />
      </Phone>
    </>
  );
};

export const p6: Record<string, Def> = {
  '6.1': {Scene: Christmas, bg: C.night, from: [520, 1250], sfx: ({at, R, beat}) => [...[0, 1, 2].flatMap((k): [number, string, number][] => [[0.12 + k * beat * 2, 'pop', 0.22], [0.45 + k * beat * 2, 'paper', 0.12]]), [R - 0.25, 'whoosh', 0.3], [at('move') + 0.4, 'thud', 0.6], [at('protects'), 'shimmer', 0.35], [at('protects') + 0.04, 'pop', 0.42], [at('after') + 0.12, 'pop', 0.42], [at('after') + 0.3, 'chime', 0.22]]},
  '6.2': {Scene: Appraisal, bg: C.olive, from: [480, 1240], sfx: ({at, R}) => [[0.72, 'nope', 0.22], [1.57, 'nope', 0.26], [2.42, 'nope', 0.32], [R - 0.28, 'whoosh', 0.3], [at('prep'), 'pop', 0.5], [at('recovery'), 'pop', 0.5], [at('after', 0, 1) + 0.14, 'paper', 0.4], [at('after', 0, 1) + 0.35, 'chime', 0.28]]},
  '6.3': {Scene: Chat, bg: '#14160F', from: [520, 1300], sfx: ({R, beat}) => [[0.05, 'ding', 0.35], [0.7, 'tick', 0.25], [1.78, 'thud', 0.5], [2.6, 'tick', 0.25], [3.52, 'thud', 0.6], [4.25, 'tick', 0.25], [R - 0.15, 'whooshbig', 0.35], [R + 0.05, 'pop', 0.4], [R + beat * 1.1, 'pop', 0.45], [R + beat * 1.6, 'ding', 0.3], [R + beat * 2.3, 'shimmer', 0.4]]},
  '6.4': {Scene: OnAllDay, from: [520, 1400], sfx: ({at, R}) => [...[0, 1, 2, 3, 4].map((i): [number, string, number] => [0.3 + i * 0.4, 'pop', 0.34]), [R - 0.25, 'whoosh', 0.28], ...Array.from({length: 10}, (_, i): [number, string, number] => [at('on') - 0.1 + i * 0.036, 'switch', 0.34 - i * 0.02]), [at('on') + 0.3, 'buzz', 0.3], [at('on') + 0.8, 'buzz', 0.26], [at('doula') - 0.12, 'switch', 0.5], [at('doula'), 'whooshbig', 0.24], [at('recovery') - 0.02, 'pop', 0.5], [at('after') - 0.05, 'switch', 0.5], [at('after') + 0.1, 'chime', 0.28]]},
  '6.5': {Scene: NoTime, bg: '#E9A78A', from: [540, 1130], sfx: ({at, R}) => [...Array.from({length: 13}, (_, i): [number, string, number] => [0.1 + i * 0.2, 'tick', 0.22]), [R - 0.3, 'whoosh', 0.32], [at('finds') - 0.1, 'riser', 0.12], [at('gaps') + 0.05, 'beep', 0.42], [at('break') - 0.06, 'pop', 0.55], [at('break') + 0.02, 'chime', 0.32]]},
  '6.6': {Scene: AiBoss, bg: '#D9DDE6', from: [540, 1330], sfx: ({R}) => [...Array.from({length: 30}, (_, i): [number, string, number] => [0.15 + i * 0.083, 'key', 0.2 + (i % 3) * 0.05]), [2.7, 'whoosh', 0.2], [3.08, 'boing', 0.22], [3.95, 'tick', 0.3], [4.7, 'tick', 0.3], [R + 0.45, 'ding', 0.42], [R + 0.8, 'shimmer', 0.3]]},
  '6.7': {Scene: Commute, bg: '#2A2F25', from: [380, 1400], sfx: ({R}) => [...Array.from({length: 11}, (_, i): [number, string, number][] => [[i * 0.62 + 0.1, 'thud', 0.1], [i * 0.62 + 0.24, 'thud', 0.07]]).flat(), [R - 0.2, 'whoosh', 0.16], [6.9, 'pop', 0.45], [6.98, 'chime', 0.3]]},
  '6.8': {Scene: Stay, bg: '#0F110C', from: [520, 1400], sfx: ({at, R}) => [...Array.from({length: 9}, (_, i): [number, string, number] => [2.35 + i * 0.06, 'key', 0.32]), [R - 0.02, 'thud', 0.4], [R + 0.35, 'ding', 0.3], [at('stay') + 0.15, 'tap', 0.55], [at('stay') + 0.3, 'chime', 0.32]]},
};
