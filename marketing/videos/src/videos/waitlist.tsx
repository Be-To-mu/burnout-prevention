import React from 'react';
import type {Def} from '../def';
import {C, Fill, SERIF, Say, When, clamp, ease, go, lerp, mix, rand, spring, useVid} from '../lib';
import {AppIcon, Phone} from '../ui';

// ---------- 5.1 Find the fullest calendar on the wall ----------
const CW = 236, CH = 262, CN = 5;
const Mini: React.FC<{i: number; full: number; hot: number}> = ({i, full, hot}) => (
  <div style={{position: 'absolute', inset: 0, borderRadius: 30, background: C.card, border: `2px solid ${C.line}`, boxSizing: 'border-box', overflow: 'hidden'}}>
    <div style={{height: 40, background: mix(C.moss, C.most, hot)}} />
    {Array.from({length: 20}, (_, j) => rand(i * 31 + j) < full && <div key={j} style={{position: 'absolute', left: 14 + (j % 5) * 40, top: 54 + Math.floor(j / 5) * 47, width: 35, height: 41, borderRadius: 8, background: mix('#D3DBBE', C.hotLine, hot)}} />)}
  </div>
);
const Early: React.FC = () => {
  const {t, R, at, tm} = useVid();
  const months = tm.name.includes('3') ? 3 : 2, word = months === 3 ? 'three' : 'two';
  const target = 12, stops = [1, 8, 5, target], times = [0.1, 0.62, 1.14, 1.66];
  const c = (i: number) => [30 + (i % CN) * (CW + 18) - 100 + CW / 2, 780 + Math.floor(i / CN) * (CH + 22) + CH / 2] as const;
  let [lx, ly] = c(6); times.forEach((a, k) => { const q = go(t, a, 0.46, ease.inOut), [x, y] = c(stops[k]); lx = lerp(lx, x, q); ly = lerp(ly, y, q); });
  const found = go(t, 2.08, 0.25), dive = go(t, R - 0.3, 0.5, ease.in), inn = spring(t, R - 0.05, 12, 0.72), icon = spring(t, at('early') - 0.1, 14, 0.5), tick = at('early', 1) - 0.35, lift = go(t, tick, 0.6, ease.inOut);
  return (
    <>
      <Fill s={{background: mix('#D6DFC0', C.platinum, go(t, R - 0.1, 0.4))}} />
      <Say lines={[0]} whole hi={['way', 'too', 'many']} mark={C.platinum} out={R - 0.3} size={120} />
      <When from={R - 0.1} to={tick + 0.4}><Say lines={[1]} hi={['early', 'access']} size={132} out={tick - 0.02} /></When>
      <When from={tick + 0.15}><Say lines={[2]} hi={[word, 'months', 'free']} size={120} /></When>
      <When to={R + 0.25}>
        <Fill s={{transform: `scale(${1 + dive * 5})`, transformOrigin: `${lx}px ${ly}px`, opacity: 1 - go(t, R - 0.05, 0.2)}}>
          {Array.from({length: 20}, (_, i) => { const [x, y] = c(i), me = i === target; return <div key={i} style={{position: 'absolute', left: x - CW / 2, top: y - CH / 2, width: CW, height: CH, transform: me ? `scale(${1 + found * 0.1})` : undefined, opacity: me ? 1 : 1 - found * 0.55}}><Mini i={i} full={me ? 2 : 0.18 + rand(i + 7) * 0.4} hot={me ? found : 0} /></div>; })}
          <svg width={420} height={420} viewBox="0 0 42 42" style={{position: 'absolute', left: lx - 165, top: ly - 165, filter: 'drop-shadow(0 24px 30px rgba(34,37,28,.28))', transform: `rotate(${Math.sin(t * 2) * 3}deg)`}}><circle cx={16.500} cy={16.500} r={14.800} fill="rgba(255,255,255,.22)" stroke={C.ink} strokeWidth={2.200} /><path d="M27.500 27.500L38 38" stroke={C.ink} strokeWidth={4.200} strokeLinecap="round" /></svg>
        </Fill>
      </When>
      <When from={R - 0.1}>
        <Fill s={{transform: `translateY(${(1 - inn) * 900 - lift * 120}px) scale(${1 - lift * 0.12})`, transformOrigin: '50% 60%', opacity: 1 - lift}}>
          <Phone x={148} y={790} z={1.94} dark cover={false} bg="#6E8351" time="09:41">
            <div style={{position: 'absolute', inset: 0, background: 'linear-gradient(165deg,#A9B988,#5F7445 60%,#3D4D2C)'}} />
            {Array.from({length: 11}, (_, i) => <div key={i} style={{position: 'absolute', left: 28 + (i % 4) * 88, top: 86 + Math.floor(i / 4) * 104, width: 66, height: 66, borderRadius: 16, background: 'rgba(255,255,255,.2)'}} />)}
            <div style={{position: 'absolute', left: PWc - 92, top: 150, transform: `scale(${icon})`, borderRadius: 46, boxShadow: '0 26px 50px rgba(20,26,12,.4)'}}><AppIcon size={184} /></div>
            <div style={{position: 'absolute', left: 0, right: 0, top: 346, textAlign: 'center', color: '#fff', fontWeight: 600, fontSize: 25, opacity: clamp(icon)}}>Doula</div>
          </Phone>
        </Fill>
      </When>
      <When from={tick}>
        {Array.from({length: months}, (_, m) => {
          const k = spring(t, tick + 0.3 + m * 0.13, 13, 0.62), gap = months === 3 ? 300 : 440, w = months === 3 ? 276 : 408, h = w * 1.300, x = 520 - ((months - 1) * gap) / 2 + m * gap - w / 2;
          return (
            <div key={m} style={{position: 'absolute', left: x, top: 880, width: w, height: h, borderRadius: 44, background: C.card, boxShadow: '0 34px 70px rgba(34,37,28,.18)', overflow: 'hidden', transform: `translateY(${(1 - k) * 500}px) rotate(${(m - (months - 1) / 2) * 5 + (1 - k) * 16}deg)`, opacity: clamp(k * 3)}}>
              <div style={{height: h * 0.17, background: C.moss}} />
              {Array.from({length: 28}, (_, j) => { const f = go(t, at(word) + 0.1 + m * 0.13 + j * 0.018, 0.2); return <div key={j} style={{position: 'absolute', left: w * 0.09 + (j % 7) * w * 0.119, top: h * 0.26 + Math.floor(j / 7) * h * 0.17, width: w * 0.095, height: w * 0.095, borderRadius: w, background: mix('#ECECE2', C.olive, f), transform: `scale(${1 + 0.35 * Math.sin(Math.PI * f)})`}} />; })}
              <div style={{position: 'absolute', left: '50%', top: '59%', transform: `translate(-50%,-50%) rotate(-10deg) scale(${lerp(2.200, 1, go(t, at('free') - 0.1 + m * 0.07, 0.2, ease.in))})`, opacity: go(t, at('free') - 0.1 + m * 0.07, 0.08), background: C.moss, color: C.platinum, fontFamily: SERIF, fontWeight: 580, fontSize: w * 0.29, letterSpacing: '-0.035em', lineHeight: 1, padding: `${w * 0.05}px ${w * 0.1}px ${w * 0.08}px`, borderRadius: w * 0.09}}>free</div>
            </div>
          );
        })}
      </When>
    </>
  );
};
const PWc = 195;
const cue: Def['sfx'] = ({at, R, tm}) => { const n = tm.name.includes('3') ? 3 : 2, w = n === 3 ? 'three' : 'two'; return [...[0.1, 0.62, 1.14, 1.66].map((a): [number, string, number] => [a + 0.05, 'whoosh', 0.14]), [2.08, 'ding', 0.4], [R - 0.3, 'whooshbig', 0.35], [at('early') - 0.08, 'pop', 0.5], [at('early', 1) - 0.35, 'whoosh', 0.24], ...Array.from({length: n}, (_, m): [number, string, number] => [at('early', 1) - 0.03 + m * 0.13, 'paper', 0.4]), ...Array.from({length: n}, (_, m): [number, string, number] => [at('free') + 0.08 + m * 0.07, 'thud', 0.5]), [at('free') + 0.2, 'chime', 0.32]]; };
export const p5: Record<string, Def> = {'5.1': {Scene: Early, bg: '#D6DFC0', from: [520, 1150], sfx: cue}, '5.1b': {Scene: Early, bg: '#D6DFC0', from: [520, 1150], sfx: cue}};
