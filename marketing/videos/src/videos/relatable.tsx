import React from 'react';
import type {Def} from '../def';
import {Abs, C, Fill, SANS, SERIF, Say, Type, When, clamp, ease, go, lerp, mix, rand, spring, useVid, wobble} from '../lib';
import {Ev, Hours, Leaf, Photo} from '../ui';
import {Face, Stones} from '../brand';

// ---------- 4.1 Six meetings later ----------
const SIX = ['Standup', 'Sync', 'Client call', '1:1', 'Sync', 'Review'];
const hitAt = (i: number, beat: number) => (i + 1) * beat - 0.02;
const FourPm: React.FC = () => {
  const {t, R, beat} = useVid();
  const n = SIX.reduce((s, _, i) => s + go(t, hitAt(i, beat), 0.28), 0), back = spring(t, R - 0.03, 12, 0.46), sq = (n / 6) * (1 - back), jolt = SIX.reduce((s, _, i) => s + wobble(t, hitAt(i, beat), 7, 8), 0), up = go(t, R - 0.05, 0.3);
  const place = (i: number) => { // Every meeting presses the whole pile a little flatter.
    const f = Math.max(0, sq) ** 1.25; const sy = lerp(1, [0.62, 0.42, 0.34, 0.4][i], f) * (1 - jolt * 0.09), sx = lerp(1, [1.34, 1.5, 1.42, 1.3][i], f) * (1 + jolt * 0.05);
    return {y: f * [44, 170, 272, 380][i] + jolt * -8 * i, sx, sy, r: Math.sin(t * 2 + i) * (1 - f) * 1.200 + f * [0, -3, 4, 7][i], x: f * [0, 20, -26, 46][i]};
  };
  const mins = 9 * 60 + Math.round(clamp(n / 6) * 420), clock = `${String(Math.floor(mins / 60)).padStart(2, '0')}:${String(Math.floor((mins % 60) / 5) * 5).padStart(2, '0')}`;
  const faceY = lerp(300, 690, Math.max(0, sq) ** 1.25);
  return (
    <>
      <Fill s={{background: mix(C.platinum, '#EBD6C8', clamp(sq * 1.100))}} />
      <Type items={[{text: 'me at 4pm after 6 back-to-back meetings', at: -1, hi: ['6']}]} out={R - 0.32} size={122} mark="#EDB39A" />
      <When from={R - 0.05}>
        <Type items={[{text: "there's an app for that now", at: R + 0.05}]} size={138} />
        <Abs x={0} y={0} s={{zIndex: 21, transform: `scale(${spring(t, R + 0.5, 13, 0.5)})`, transformOrigin: '625px 455px'}}><Abs x={572} y={388}><Leaf size={112} /></Abs></Abs>
      </When>
      <Abs x={700} y={742} w={300} s={{fontFamily: SANS, fontWeight: 600, fontSize: 82, letterSpacing: '-0.04em', color: mix(C.muted, C.most, sq), fontVariantNumeric: 'tabular-nums', textAlign: 'right', opacity: 1 - up, paddingRight: 20}}>{clock}</Abs>
      <Abs x={230} y={880}><Stones size={620} place={place}><Face y={faceY} tired={sq} happy={back} /></Stones></Abs>
      <div style={{position: 'absolute', left: 90, right: 90, top: 1466, height: 5, borderRadius: 3, background: C.ink, opacity: 0.14}} />
      {SIX.map((m, i) => { // Each one lands, sits a moment, then gets knocked off by the next.
        const h = hitAt(i, beat), top = lerp(912, 1318, ((i + 0.45) / 6) ** 1.25), drop = go(t, h - 0.3, 0.3, ease.in), off = go(t, h + beat * 0.72, 0.34, ease.in), d = i % 2 ? 1 : -1;
        if (t < h - 0.3 || off >= 1) return null;
        return <Ev key={i} x={330} y={lerp(top - 1100, top - 118, drop)} w={430} h={118} r={30} size={50} kind="hot" title={m} s={{transform: `translate(${off * 700 * d}px, ${off * off * 260}px) rotate(${off * 60 * d + wobble(t, h, 6, 9) * 4}deg)`, boxShadow: '0 20px 40px rgba(122,46,28,.2)'}} />;
      })}
    </>
  );
};

// ---------- 4.2 Lunch ----------
const Lunch: React.FC = () => {
  const {t, R, beat} = useVid();
  const hits = [2, 3, 4].map((k) => k * beat + 0.02), pan = go(t, R - 0.2, 0.75, ease.inOut), shake = hits.reduce((s, h) => s + wobble(t, h, 10, 9), 0);
  const pop = spring(t, R + beat * 2, 13, 0.55), gapGlow = go(t, R + 0.5, 0.3) * (1 - go(t, R + beat * 2, 0.15)), Y = 830;
  const y = -pan * 560;
  const later: [string, number, number][] = [['Sync', 560, 140], ['1:1', 718, 120], ['Review', 1200, 150]];
  return (
    <>
      <Type items={[{text: 'lunch is not a meeting you can decline', at: -1, hi: ['lunch']}]} out={R - 0.3} size={122} />
      <When from={R - 0.05}><Type items={[{text: 'Doula books a break into the gap', at: R + 0.05, hi: ['break']}]} size={130} stagger={0.09} /></When>
      <Fill s={{clipPath: 'inset(760px 0 0 0)'}}><Fill s={{transform: `translateY(${y + shake * 14}px)`}}>
        <Hours y={Y - 12} n={12} gap={157} />
        <Abs x={80} y={Y + 10} s={{fontFamily: SANS, fontWeight: 600, fontSize: 38, color: C.muted}}>12:00</Abs>
        <div style={{position: 'absolute', left: 220, top: Y, width: 740, height: 470, borderRadius: 44, overflow: 'hidden', transform: `scale(${1 - 0.03 * Math.abs(shake)})`}}>
          <Photo name="lunch" s={{transform: `scale(${1.05 + t * 0.02})`}} /><div style={{position: 'absolute', inset: 0, background: 'linear-gradient(180deg,rgba(0,0,0,.05) 40%,rgba(0,0,0,.6))'}} />
          <div style={{position: 'absolute', left: 40, bottom: 30, color: '#fff', fontFamily: SERIF, fontWeight: 560, fontSize: 84, letterSpacing: '-0.035em'}}>Lunch</div>
        </div>
        {hits.map((h, i) => { const k = go(t, h - 0.2, 0.2, ease.in); return k > 0 && <Ev key={i} x={220 + [-14, 16, -6][i]} y={Y + 8 + i * 154} w={740} h={150} r={34} size={62} kind="hot" title={['Sync', 'Sync', 'Sync'][i]} s={{transform: `translateY(${(1 - k) * -900}px) rotate(${[-2.500, 1.800, -1.200][i] + wobble(t, h, 7, 8) * 2}deg) scale(${lerp(1.3, 1, k)})`, boxShadow: '0 24px 50px rgba(122,46,28,.28)'}} />; })}
        <When from={R - 0.3}>
          {later.map(([n, yy, h]) => <Ev key={n + yy} x={220} y={Y + yy} w={740} h={h} r={34} size={54} title={n} />)}
          <Abs x={80} y={Y + 868} s={{fontFamily: SANS, fontWeight: 600, fontSize: 38, color: C.muted}}>15:30</Abs>
          <div style={{position: 'absolute', left: 220, top: Y + 858, width: 740, height: 322, borderRadius: 44, border: `6px dashed ${C.calm}`, boxSizing: 'border-box', opacity: gapGlow}} />
          <div style={{position: 'absolute', left: 220, top: Y + 858, width: 740, height: 322, borderRadius: 44, background: C.olive, overflow: 'hidden', transform: `scale(${pop})`, opacity: clamp(pop * 2)}}>
            <div style={{position: 'absolute', right: 26, top: 26, bottom: 26, width: 270, borderRadius: 30, overflow: 'hidden'}}><Photo name="lunch" /></div>
            <div style={{position: 'absolute', left: 46, top: 88, fontFamily: SERIF, fontWeight: 560, fontSize: 92, letterSpacing: '-0.035em', color: C.ink, lineHeight: 1}}>Break<div style={{fontFamily: SANS, fontSize: 44, fontWeight: 600, letterSpacing: '-0.02em', color: C.calm, marginTop: 16}}>30 min</div></div>
          </div>
        </When>
      </Fill></Fill>
      <div style={{position: 'absolute', left: 0, right: 0, top: 740, height: 60, background: `linear-gradient(${C.platinum},rgba(249,248,242,0))`}} />
    </>
  );
};

// ---------- 4.3 The calendar talks ----------
const Sunday: React.FC = () => {
  const {t, tm, R, at} = useVid();
  const open = Math.max(0, ...tm.lines.filter((l) => l.hook).flatMap((l) => l.words).map(([, a, b]) => (t > a && t < b ? Math.abs(Math.sin(((t - a) / Math.max(0.16, b - a)) * Math.PI * Math.max(1, Math.round((b - a) / 0.17)))) : 0)));
  const flip = go(t, R - 0.35, 0.6, ease.inOut), dawn = go(t, R - 0.4, 0.6, ease.soft), which = at('which') - 0.1, hit = spring(t, at('day') - 0.02, 13, 0.55), look = Math.sin(t * 1.300);
  const loads = [0.42, 0.95, 0.55, 0.62, 0.3], scan = t < which ? -1 : Math.min(4, Math.floor((t - which) / 0.09) % 5), on = t > at('day') - 0.02;
  const bubbles: [string, number, number, number][] = [['9:00', 0.55, 90, 900], ['9:30', 1.2, 760, 850], ['10:00', 1.75, 60, 1090], ['11:00', 2.25, 800, 1060], ['11:30', 2.7, 720, 1450]];
  return (
    <>
      <Fill s={{background: `linear-gradient(${mix('#1D2233', '#F6E7D8', dawn)}, ${mix('#3A3F5C', C.platinum, dawn)})`}} />
      {Array.from({length: 26}, (_, i) => <div key={i} style={{position: 'absolute', left: rand(i) * 1080, top: rand(i + 30) * 1000, width: 6, height: 6, borderRadius: 6, background: '#fff', opacity: (1 - dawn) * (0.25 + 0.4 * Math.abs(Math.sin(t * 1.500 + i)))}} />)}
      <div style={{position: 'absolute', left: 838, top: 92 + dawn * 160, width: 112, height: 112, borderRadius: 112, boxShadow: '-26px 16px 0 0 #E9E3CF', opacity: 1 - dawn, transform: 'rotate(-12deg)'}} />
      <Say lines={[0, 1]} whole color={C.platinum} mark="#5D6590" hi={['scaries', 'talking']} out={R - 0.32} dim={0.5} size={120} />
      <When from={R - 0.1}><Say lines={[2, 3]} hi={['which', 'day']} size={112} /></When>
      <div style={{position: 'absolute', left: 190, top: 890, width: 700, height: 720, perspective: 2400}}>
        <div style={{position: 'absolute', inset: 0, transform: `rotateY(${flip * 180}deg) translateY(${Math.sin(t * 2.200) * 8 - open * 14}px) scale(${1 + open * 0.02})`, transformStyle: 'preserve-3d'}}>
          <div style={{position: 'absolute', inset: 0, borderRadius: 64, background: C.card, overflow: 'hidden', boxShadow: '0 40px 90px rgba(10,12,26,.4)', backfaceVisibility: 'hidden'}}>
            <div style={{height: 150, background: C.moss, color: C.platinum, fontFamily: SERIF, fontWeight: 560, fontSize: 72, letterSpacing: '-0.03em', display: 'grid', placeItems: 'center'}}>Monday</div>
            {[190, 420].map((x) => <div key={x} style={{position: 'absolute', left: x, top: 236, width: 92, height: 112 * (Math.abs((t % 2.600) - 1.9) < 0.07 ? 0.1 : 1), marginTop: Math.abs((t % 2.600) - 1.9) < 0.07 ? 50 : 0, borderRadius: 60, background: C.ink}}><div style={{position: 'absolute', left: 20 + look * 10, top: 22, width: 28, height: 28, borderRadius: 28, background: '#fff'}} /></div>)}
            <div style={{position: 'absolute', left: 350 - 120, top: 430, width: 240, height: 34 + open * 170, borderRadius: `${50 + open * 70}px`, background: C.ink, overflow: 'hidden'}}><div style={{position: 'absolute', left: 50, right: 50, bottom: -30, height: 40 + open * 60, borderRadius: 80, background: C.hotLine}} /></div>
          </div>
          <div style={{position: 'absolute', inset: 0, borderRadius: 64, background: C.card, transform: 'rotateY(180deg)', backfaceVisibility: 'hidden', boxShadow: '0 40px 90px rgba(34,37,28,.18)', overflow: 'hidden'}}>
            {loads.map((l, i) => {
              const grow = spring(t, R + 0.1 + i * 0.07, 13, 0.7), tue = i === 1, hot = tue && on ? clamp(hit) : 0, sc = !on && scan === i ? 1 : 0;
              return <React.Fragment key={i}>
                <div style={{position: 'absolute', left: 58 + i * 120, bottom: 118, width: 98, height: 480 * l * grow * (1 + (tue && on ? (hit - 1) * 0.12 + 0.03 : 0)), borderRadius: 26, background: hot ? mix('#D3DBBE', C.hotLine, hot) : mix('#D3DBBE', C.calm, sc * 0.55), opacity: on && !tue ? 0.55 : 1}} />
                <div style={{position: 'absolute', left: 48 + i * 120, bottom: 44, width: 118, textAlign: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 40, color: hot ? C.most : C.muted}}>{['Mon', 'Tue', 'Wed', 'Thu', 'Fri'][i]}</div>
              </React.Fragment>;
            })}
          </div>
        </div>
      </div>
      {bubbles.map(([l, a, x, y]) => { const k = spring(t, a, 14, 0.5), o = 1 - go(t, R - 0.4, 0.25); return <div key={l} style={{position: 'absolute', left: x, top: y - (t - a) * 14, padding: '18px 34px', borderRadius: 46, background: C.platinum, color: C.ink, fontFamily: SANS, fontWeight: 600, fontSize: 50, letterSpacing: '-0.02em', transform: `scale(${k}) rotate(${(rand(a * 9) - 0.5) * 14}deg)`, opacity: t > a ? o : 0, boxShadow: '0 16px 36px rgba(10,12,26,.35)'}}>{l}</div>; })}
    </>
  );
};

export const p4: Record<string, Def> = {
  '4.1': {Scene: FourPm, from: [540, 1200], sfx: ({R, beat}) => [...SIX.flatMap((_, i): [number, string, number][] => [[hitAt(i, beat) - 0.02, 'thud', 0.5 + i * 0.03], [hitAt(i, beat) + beat * 0.72, 'whoosh', 0.12]]), [R - 0.04, 'boing', 0.5], [R + 0.5, 'pop', 0.45], [R + 0.55, 'chime', 0.28]]},
  '4.2': {Scene: Lunch, from: [560, 1290], sfx: ({R, beat}) => [...[2, 3, 4].map((k): [number, string, number] => [k * beat, 'slam', 0.42]), [R - 0.2, 'whooshbig', 0.28], [R + beat * 2, 'pop', 0.55], [R + beat * 2 + 0.06, 'chime', 0.32]]},
  '4.3': {Scene: Sunday, bg: '#1D2233', from: [540, 1300], sfx: ({at, R}) => [...[0.55, 1.2, 1.75, 2.25, 2.7].map((a): [number, string, number] => [a, 'pop', 0.24]), [R - 0.33, 'whoosh', 0.32], ...[0, 1, 2, 3, 4].map((i): [number, string, number] => [at('which') - 0.1 + i * 0.09, 'tick', 0.32]), [at('day') - 0.02, 'thud', 0.5], [at('day'), 'pop', 0.4], [at('problem'), 'chime', 0.2]]},
};
