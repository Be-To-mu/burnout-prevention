import React from 'react';
import type {Def} from '../def';
import {Abs, C, Fill, SANS, SERIF, Say, When, clamp, ease, go, lerp, mix, rand, spring, useVid, wobble} from '../lib';
import {Cursor, Ev, Photo, pressAt} from '../ui';
import {WE, WeekStrip} from '../week';

// ---------- 2.1 Advice meets a real week ----------
const PACKED: WE[] = [[0, .02, .13], [0, .17, .2], [0, .39, .1], [0, .51, .24], [0, .77, .2], [1, .02, .22], [1, .26, .12], [1, .4, .26], [1, .68, .13], [1, .83, .14], [2, .02, .1], [2, .14, .26], [2, .66, .15], [2, .83, .14], [3, .02, .17], [3, .21, .16], [3, .39, .2], [3, .61, .12], [3, .75, .22], [4, .02, .24], [4, .28, .14], [4, .44, .12], [4, .72, .1], [4, .84, .13]];
const Advice: React.FC = () => {
  const {t, R, at} = useVid();
  const sw = at('your') - 0.05, swipe = go(t, sw, 0.5, ease.in), week = go(t, sw + 0.12, 0.7), fits = at('fits'), drop = go(t, at('recovery') - 0.1, fits - at('recovery') + 0.14, ease.in), hit = spring(t, fits + 0.02, 18, 0.45);
  const z = 1 + 0.5 * go(t, at('doula') - 0.15, 0.8, ease.inOut) * (1 - go(t, fits + 0.18, 0.7, ease.inOut)), more = (i: number) => spring(t, at('week') - 0.15 + i * 0.14, 15, 0.6);
  const Y = 780, H = 780, cw = 184, gap = {x: 72 + 2 * cw, y: Y + 46 + 0.415 * H};
  return (
    <>
      <Say lines={[0, 1]} whole hi={['rest', 'otherwise']} out={R - 0.28} mark={C.olive} />
      <When from={R - 0.1}><Say lines={[2, 3]} hi={['recovery', 'fits']} /></When>
      <When from={sw}>
        <Fill s={{transform: `scale(${z})`, transformOrigin: `${gap.x + cw / 2}px ${gap.y + 60}px`}}>
          <WeekStrip x={72} w={920} y={Y} h={H} k={week} events={PACKED} dim={0.35 * go(t, R, 0.4)} show={(i) => spring(t, sw + 0.12 + rand(i) * 0.4, 15, 0.65)} />
          <div style={{position: 'absolute', left: gap.x + 6, top: gap.y, width: cw - 12, height: 0.225 * H, borderRadius: 16, border: `5px dashed ${C.calm}`, boxSizing: 'border-box', opacity: go(t, at('doula'), 0.3) * (1 - go(t, fits, 0.1))}} />
          {drop > 0 && <Ev x={gap.x + 6} y={gap.y + 4 - (1 - drop) * 300} w={cw - 12} h={0.225 * H - 8} r={16} kind="calm" size={36} title="Walk" sub="30 min" s={{transform: `scale(${1 + (1 - hit) * 0.12 * clamp((t - fits) * 20)})`, opacity: clamp(drop * 12), boxShadow: `0 ${(1 - drop) * 40}px 50px rgba(34,37,28,.25)`}} />}
          {t > fits && <div style={{position: 'absolute', left: gap.x + 6, top: gap.y, width: cw - 12, height: 0.225 * H, borderRadius: 20, border: `8px solid ${C.olive}`, boxSizing: 'border-box', opacity: 1 - go(t, fits, 0.6), transform: `scale(${1 + go(t, fits, 0.6) * 0.7})`}} />}
          <Ev x={72 + 4 * cw + 6} y={Y + 46 + 0.575 * H} w={cw - 12} h={0.13 * H} r={16} kind="calm" size={34} title="Run" s={{transform: `scale(${more(0)})`, opacity: clamp(more(0) * 2)}} />
        </Fill>
      </When>
      <When to={sw + 0.6}>
        <Abs x={90} y={800} w={900} h={860} s={{background: C.card, borderRadius: 48, overflow: 'hidden', boxShadow: '0 50px 100px rgba(34,37,28,.2)', transform: `translate(${-swipe * 1300}px, ${swipe * 60}px) rotate(${-1.500 - swipe * 16}deg) scale(${lerp(0.97, 1, go(t, -0.2, 0.8))})`}}>
          <div style={{height: 480, overflow: 'hidden'}}><Photo name="yoga" s={{transform: `scale(${1.08 + t * 0.02})`}} /></div>
          <div style={{padding: '44px 54px'}}><div style={{fontFamily: SERIF, fontWeight: 580, fontSize: 82, letterSpacing: '-0.035em', color: C.ink, lineHeight: 1}}>Take more breaks</div>
            {[790, 720, 430].map((w, i) => <div key={i} style={{width: w, height: 22, borderRadius: 11, background: '#E6E6DB', marginTop: i ? 24 : 44}} />)}</div>
        </Abs>
      </When>
    </>
  );
};

// ---------- 2.2 The pattern was there all along ----------
const HOT = [1, 6, 11, 16] as const;
const TooLate: React.FC = () => {
  const {t, R, at} = useVid();
  const day = go(t, R - 0.2, 0.7, ease.inOut), page = clamp(t / (R - 0.25)) ** 0.8 * 17, spot = at('pattern') - 0.2, n = HOT.length, change = at('change') - 0.1, mv = go(t, change, 0.65, ease.inOut);
  const cw = 176, ch = 176, gx = 80, gy = 850, cell = (i: number) => [gx + (i % 5) * cw, gy + Math.floor(i / 5) * ch] as const;
  const pts = HOT.map((i) => { const [x, y] = cell(i); return [x + cw / 2 - 6, y + 100] as const; }), drawn = go(t, spot, 0.7, ease.soft);
  const heat = clamp(page / 17);
  return (
    <>
      <Fill s={{background: mix(mix(C.mossDeep, '#5E2417', heat), C.platinum, day)}} />
      <Say lines={[0, 1]} whole color={C.platinum} mark="#A2482F" hi={['here']} out={R - 0.3} dim={0.45} size={120} />
      <When to={R + 0.15}>
        <Fill s={{opacity: 1 - go(t, R - 0.2, 0.3), transform: `scale(${1 - go(t, R - 0.3, 0.45, ease.in) * 0.5})`, transformOrigin: '50% 62%'}}>
          {Array.from({length: 19}, (_, i) => 18 - i).map((i) => {
            const fly = clamp(page - i), e = ease.in(fly); if (fly >= 1 || i > page + 3) return null;
            const hot = i / 17;
            return (
              <Abs key={i} x={240} y={860 + Math.max(0, i - page) * 12} w={600} h={680} s={{transformOrigin: '50% 0%', transform: `translate(${e * (i % 2 ? 900 : -900)}px, ${-e * 460}px) rotate(${e * (i % 2 ? 62 : -62) + (rand(i) - 0.5) * 3}deg)`, background: mix(C.card, '#F0B79F', hot), borderRadius: 44, boxShadow: '0 20px 50px rgba(0,0,0,.28)', overflow: 'hidden', textAlign: 'center', fontFamily: SERIF, color: C.ink}}>
                <div style={{height: 120, background: mix(C.moss, C.most, hot)}} />
                <div style={{fontSize: 350, fontWeight: 560, letterSpacing: '-0.05em', lineHeight: 1.3, color: mix(C.ink, C.most, hot)}}>{i + 6}</div>
              </Abs>
            );
          })}
        </Fill>
      </When>
      <When from={R - 0.1}>
        <Say lines={[2, 3]} hi={['pattern', 'change']} size={108} />
        {['Mon', 'Tue', 'Wed', 'Thu', 'Fri'].map((d, i) => <Abs key={d} x={gx + i * cw} y={gy - 54} w={cw - 12} s={{textAlign: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 36, color: mix(C.muted, C.most, i === 1 ? go(t, spot + 0.4, 0.3) : 0), opacity: go(t, R, 0.3)}}>{d}</Abs>)}
        {Array.from({length: 20}, (_, i) => {
          const [x, y] = cell(i), k = spring(t, R - 0.05 + (i % 5) * 0.03 + Math.floor(i / 5) * 0.05, 15, 0.7), hi = (HOT as readonly number[]).indexOf(i), future = i >= 15, lit = hi >= 0 ? go(t, spot + (hi / n) * 0.62, 0.24) : 0, moved = i === 16 ? mv : 0;
          return (
            <div key={i} style={{position: 'absolute', left: x, top: y, width: cw - 12, height: ch - 12, borderRadius: 24, background: future ? '#FFFEFB' : '#EFEFE5', border: future ? `4px dashed ${mix('#C9CCBB', C.calm, go(t, change - 0.3, 0.3))}` : '4px solid transparent', boxSizing: 'border-box', transform: `scale(${k})`, opacity: clamp(k * 2) * (1 - 0.35 * go(t, spot, 0.3) * (hi < 0 && !future ? 1 : 0))}}>
              <div style={{position: 'absolute', left: 14, right: 14, top: 14, height: 36, borderRadius: 9, background: '#D3DBBE', opacity: rand(i + 3) > 0.25 ? 1 : 0}} />
              <div style={{position: 'absolute', left: 14, right: 14, top: 60, height: 74, borderRadius: 12, background: mix('#D3DBBE', C.hotLine, lit), opacity: 1 - moved, boxShadow: `0 0 ${lit * 34}px rgba(196,104,74,${0.55 * lit})`}} />
            </div>
          );
        })}
        <svg width={1080} height={1920} style={{position: 'absolute', inset: 0}}><polyline points={pts.map((p) => p.join(',')).join(' ')} fill="none" stroke={C.most} strokeWidth={9} strokeLinecap="round" strokeLinejoin="round" pathLength={1} strokeDasharray="1 1" strokeDashoffset={1 - drawn} opacity={drawn > 0 ? 1 - go(t, change + 0.2, 0.3) : 0} /></svg>
        {mv > 0 && (() => { const [ax, ay] = cell(16), [bx, by] = cell(18), l = Math.sin(Math.PI * mv); return <div style={{position: 'absolute', left: lerp(ax, bx, mv) + 18, top: lerp(ay, by, mv) + 64 - l * 110, width: cw - 48, height: 74, borderRadius: 12, background: mix(C.hotLine, C.olive, mv), transform: `scale(${1 + l * 0.35}) rotate(${l * 5}deg)`, boxShadow: `0 ${l * 40}px ${l * 50}px rgba(34,37,28,.3)`}} />; })()}
      </When>
    </>
  );
};

// ---------- 2.3 The Decline button that won't be clicked ----------
const NAMES = ['Weekly sync', 'Client call', 'Budget review', 'All-hands'];
const Drain: React.FC = () => {
  const {t, R, at, L} = useVid();
  const s2 = at('so') - 0.2, day = go(t, s2, 0.5, ease.inOut), esc = go(t, R - 0.22, 0.5, ease.inOut);
  const step = (i: number) => 0.32 + i * 0.44, charge = NAMES.reduce((c, _, i) => c - 0.23 * go(t, step(i), 0.3), 0.98);
  // The cursor commits, the button leaves. Three times.
  const hops: [number, number, number][] = [[R - 0.1, 610, 1330], [R + 0.42, 190, 1500], [R + 0.8, 640, 1080], [R + 1.2, 330, 1590]];
  let bx = hops[0][1], by = hops[0][2]; for (let i = 1; i < hops.length; i++) { const k = spring(t, hops[i][0], 20, 0.62); bx = lerp(bx, hops[i][1], k); by = lerp(by, hops[i][2], k); }
  let cx = 1000, cy = 1800; hops.forEach(([a, x, y]) => { const k = go(t, a + 0.02, 0.36, ease.inOut); cx = lerp(cx, x + 150, k); cy = lerp(cy, y + 40, k); });
  const c1 = spring(t, at('protects') - 0.05, 11, 0.62), c2 = spring(t, at('protects') + 0.14, 11, 0.62), breathe = 1 + Math.sin((t - s2) * 3) * 0.015;
  return (
    <>
      <Fill s={{background: mix('#F2D9CC', C.platinum, Math.max(day))}} />
      <Say lines={[0]} whole hi={['drain']} mark="#E9A88B" out={R - 0.3} size={124} />
      <When from={R - 0.1} to={s2 + 0.1}><Say lines={[1]} hi={["can't"]} mark="#E9A88B" size={132} out={s2 - 0.25} /></When>
      <When from={s2}><Say lines={[2]} hi={['protects', 'around']} size={116} /></When>
      <When to={R + 0.3}>
        <Fill s={{opacity: 1 - esc, transform: `translateX(${-esc * 300}px)`}}>
          {NAMES.map((n, i) => { const on = go(t, step(i), 0.18) * (1 - go(t, step(i) + 0.42, 0.25) * 0.55); return <Ev key={n} x={80} y={800 + i * 172} w={590} h={150} r={32} size={54} title={n} kind={on > 0.25 ? 'hot' : 'plain'} s={{transform: `translateX(${on * 26}px)`, display: 'flex', alignItems: 'center', background: on > 0.25 ? '#EDB39A' : C.card}} />; })}
          <div style={{position: 'absolute', left: 770, top: 850, width: 200, height: 560, borderRadius: 52, border: `14px solid ${C.ink}`, boxSizing: 'border-box', padding: 14, transform: `translateX(${NAMES.reduce((s, _, i) => s + wobble(t, step(i), 12, 9) * 10, 0)}px)`}}>
            <div style={{position: 'absolute', left: 42, top: -46, width: 88, height: 30, borderRadius: '14px 14px 0 0', background: C.ink}} />
            <div style={{position: 'absolute', left: 14, right: 14, bottom: 14, height: (560 - 56) * Math.max(0.05, charge), borderRadius: 28, background: mix(C.hotLine, '#8FA768', clamp((charge - 0.15) * 1.500))}} />
          </div>
        </Fill>
      </When>
      <When from={R - 0.25} to={s2 + 0.35}>
        <Fill s={{opacity: 1 - day, transform: `scale(${1 - day * 0.12})`}}>
          <Abs x={90} y={720} w={900} h={1000} s={{background: C.card, borderRadius: 52, boxShadow: '0 50px 100px rgba(122,46,28,.2)', transform: `translateY(${(1 - esc) * 900}px)`}}>
            <div style={{padding: '60px 64px', fontFamily: SERIF, fontWeight: 560, fontSize: 88, letterSpacing: '-0.035em', color: C.ink}}>Client call<div style={{fontFamily: SANS, fontSize: 46, fontWeight: 500, letterSpacing: '-0.02em', color: C.muted, marginTop: 14}}>Every Tuesday, 14:00</div></div>
          </Abs>
          <div style={{position: 'absolute', left: 160, top: 1330, opacity: esc, width: 340, height: 130, borderRadius: 65, background: C.moss, color: C.platinum, display: 'grid', placeItems: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 50}}>Accept</div>
          <div style={{position: 'absolute', left: bx, top: by, opacity: esc, width: 340, height: 130, borderRadius: 65, background: '#EDB39A', color: C.most, display: 'grid', placeItems: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 50, transform: `rotate(${hops.slice(1).reduce((r, [a]) => r + wobble(t, a, 8, 7) * 14, 0)}deg)`, boxShadow: '0 14px 30px rgba(122,46,28,.2)'}}>Decline</div>
          <Cursor x={cx} y={cy} size={130} press={hops.reduce((p, [a]) => Math.max(p, pressAt(t, a + 0.4)), 0)} />
        </Fill>
      </When>
      <When from={s2}>
        <Fill s={{transform: `scale(${breathe})`, transformOrigin: '520px 1200px'}}>
          {[[c1, 1.46], [c1, 1.24], [c2, 1.02]].map(([k, z], i) => <div key={i} style={{position: 'absolute', left: 520 - 330, top: 1200 - 330, width: 660, height: 660, borderRadius: '47% 53% 50% 50% / 52% 48% 54% 46%', background: C.olive, opacity: 0.32, transform: `scale(${(k as number) * (z as number)}) rotate(${i * 40 + t * 8}deg)`}} />)}
          <Ev x={210} y={1070} w={620} h={260} r={40} kind="hot" size={66} title="Client call" sub="Tue 14:00" s={{transform: `scale(${spring(t, s2 + 0.02, 14, 0.66)})`, boxShadow: '0 24px 60px rgba(34,37,28,.18)'}} />
          {t < L && [[c1, 330, 958, 'Prep'], [c2, 330, 1352, 'Recover']].map(([k, x, y, l]) => <Abs key={l as string} x={x as number} y={y as number} w={380} s={{textAlign: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 52, letterSpacing: '-0.02em', color: C.moss, opacity: clamp((k as number) * 1.500 - 0.5)}}>{l as string}</Abs>)}
        </Fill>
      </When>
    </>
  );
};

export const p2: Record<string, Def> = {
  '2.1': {Scene: Advice, from: [530, 1240], sfx: ({at, R}) => [[at('your') - 0.05, 'whoosh', 0.35], ...Array.from({length: 9}, (_, i): [number, string, number] => [at('your') + 0.12 + i * 0.05, i % 2 ? 'tick' : 'tap', 0.22 - i * 0.012]), [R - 0.1, 'whooshbig', 0.2], [at('fits') + 0.02, 'thud', 0.6], [at('fits') + 0.04, 'chime', 0.3], [at('week') - 0.12, 'pop', 0.42]]},
  '2.2': {Scene: TooLate, bg: C.mossDeep, from: [700, 1430], sfx: ({at, R}) => [...Array.from({length: 15}, (_, i): [number, string, number] => [0.05 + ((i / 17) ** 1.25) * (R - 0.25), 'paper', 0.24]), [R - 0.3, 'whooshbig', 0.34], ...[0, 1, 2, 3].map((i): [number, string, number] => [at('pattern') - 0.18 + i * 0.155, 'pop', 0.3 + i * 0.04]), [at('change') - 0.1, 'whoosh', 0.28], [at('change') + 0.5, 'pop', 0.5], [at('change') + 0.56, 'chime', 0.3]]},
  '2.3': {Scene: Drain, bg: '#F2D9CC', from: [520, 1200], sfx: ({at, R}) => [...[0, 1, 2, 3].map((i): [number, string, number] => [0.32 + i * 0.44, 'nope', 0.2 + i * 0.05]), [R - 0.22, 'whoosh', 0.28], ...[0.42, 0.8, 1.2].flatMap((d): [number, string, number][] => [[R + d - 0.02, 'tap', 0.3], [R + d, 'boing', 0.42]]), [at('so') - 0.2, 'whoosh', 0.25], [at('protects') - 0.02, 'pop', 0.45], [at('protects') + 0.14, 'shimmer', 0.4], [at('around'), 'chime', 0.26]]},
};
