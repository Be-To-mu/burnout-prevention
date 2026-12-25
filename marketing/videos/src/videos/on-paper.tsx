import React from 'react';
import type {Def} from '../def';
import {Abs, C, Fill, SERIF, Say, Type, When, clamp, ease, go, lerp, rand, spring, useVid, wobble} from '../lib';
import {Phone, ProposalScreen, Tap} from '../ui';
import {Face, Stones} from '../brand';

// ---------- 7.1 On paper ----------
const Promoted: React.FC = () => {
  const {t, R, at, beat} = useVid();
  const cut = beat * 4, slash = go(t, at('burnout') + 0.1, 0.75, ease.soft), swap = go(t, at('cv', 0, 1) + 0.05, 0.6, ease.inOut), tap = at('cv', 0, 1) + 1.25;
  const pay = go(t, cut + 0.25, 0.8, ease.inOut), str = go(t, cut + 0.9, 1.300, ease.in);
  if (t < cut) {
    const card = spring(t, -0.25, 12, 0.7), star = spring(t, beat * 2 - 0.05, 13, 0.5);
    return (
      <>
        <Fill s={{background: C.olive}} />
        <Type items={[{text: '32.', at: -1}, {text: 'got promoted.', at: beat * 1.500, ghost: 0.3, hi: ['promoted']}]} mark={C.platinum} size={176} y={230} />
        {Array.from({length: 46}, (_, i) => { const a = t - beat * 2 + 0.05, vx = (rand(i) - 0.5) * 1500, vy = -1500 - rand(i + 20) * 900; return a > 0 && <div key={i} style={{position: 'absolute', left: 540 + vx * a, top: 1250 + vy * a + 2300 * a * a, width: 26, height: 44, borderRadius: 8, background: [C.moss, C.platinum, C.ember, '#E7B84B', '#7F9A56'][i % 5], transform: `rotate(${a * 700 * (rand(i + 7) - 0.5) + i * 40}deg) scaleY(${Math.cos(a * 12 + i)})`}} />; })}
        <Abs x={140} y={840} w={800} h={700} s={{borderRadius: 64, background: C.card, boxShadow: '0 50px 110px rgba(55,71,41,.35)', transform: `translateY(${(1 - card) * 300 - Math.abs(wobble(t, beat * 2, 4, 5)) * 40}px)`}}>
          <Abs x={170} y={70}><Stones size={460} place={(i) => ({r: Math.sin(t * 5 + i) * 1.500})}><Face y={302} happy={star > 0.3 ? 1 : 0} />
            <g transform="translate(545 392) scale(.8)"><path d="M-26 0H26L15 34L36 170L0 214L-36 170L-15 34Z" fill={C.most} /></g></Stones></Abs>
          <div style={{position: 'absolute', left: 180, top: 566, width: 440, height: 40, borderRadius: 20, background: '#DADCCE'}} /><div style={{position: 'absolute', left: 250, top: 626, width: 300, height: 26, borderRadius: 13, background: '#E8E9DE'}} />
          <svg width={210} height={210} viewBox="0 0 24 24" style={{position: 'absolute', right: -50, top: -60, transform: `scale(${star}) rotate(${(1 - star) * -120 + 10}deg)`}}><path d="M12 1.500l2.800 3 4-.6.6 4 3 2.800-3 2.800-.6 4-4-.6-2.800 3-2.800-3-4 .6-.6-4-3-2.800 3-2.800.6-4 4 .6z" transform="translate(0 1.300)" fill="#E7B84B" /><path d="M8 12.300l2.800 2.700L16 9.600" stroke="#fff" strokeWidth={2.200} fill="none" strokeLinecap="round" strokeLinejoin="round" /></svg>
        </Abs>
      </>
    );
  }
  return (
    <>
      <Fill s={{background: t < R - 0.05 ? '#14160F' : C.platinum}} />
      <When to={R - 0.05}>
        <Type items={[{text: 'now earns less per\u00a0hour,', at: cut - 0.4, hi: ['less']}, {text: 'with 20x the stress.', at: cut + 0.85, hi: ['20x']}]} color={C.platinum} mark="#8E3B2E" size={122} stagger={0.05} />
        <Fill s={{transform: `translate(${Math.sin(t * 71) * str * 7}px, ${Math.cos(t * 67) * str * 7}px)`}}>
          <div style={{position: 'absolute', left: 80, right: 80, top: 1500, height: 6, borderRadius: 3, background: '#3A3F31'}} />
          <div style={{position: 'absolute', left: 170, top: 1500 - lerp(420, 300, pay), width: 280, height: lerp(420, 300, pay), borderRadius: '36px 36px 0 0', background: '#7F9A56', display: 'grid', placeItems: 'start center', paddingTop: 40, boxSizing: 'border-box', fontFamily: SERIF, fontSize: 130, fontWeight: 560, color: C.platinum, lineHeight: 1}}>£</div>
          <div style={{position: 'absolute', left: 170, top: 1080, width: 280, height: 120, borderRadius: 36, border: '5px dashed #5C6450', boxSizing: 'border-box', borderBottom: 0, opacity: pay}} />
          <div style={{position: 'absolute', left: 590, top: 1500 - lerp(40, 800, str), width: 280, height: lerp(40, 800, str), borderRadius: '36px 36px 0 0', background: `linear-gradient(#E2502E, ${C.hotLine})`, boxShadow: `0 0 ${120 * str}px rgba(226,80,46,.5)`}} />
          <Abs x={570} y={1500 - Math.min(lerp(40, 800, str), 330) + 10} s={{opacity: go(t, cut + 1.55, 0.2)}}><Stones size={320} boost={0}><Face y={330} tired={0.7} /></Stones></Abs>
        </Fill>
      </When>
      <When from={R - 0.05}>
        <Say lines={[0]} hi={["doesn't", 'cv']} size={136} />
        <Fill s={{transform: `translateX(${-swap * 1100}px) rotate(${-swap * 8}deg)`, opacity: swap > 0.98 ? 0 : 1}}>
          <Abs x={170} y={740} w={740} h={920} s={{background: C.card, borderRadius: 30, boxShadow: '0 50px 100px rgba(34,37,28,.2)', transform: `translateY(${(1 - spring(t, R - 0.1, 13, 0.75)) * 700}px) rotate(-2deg)`, overflow: 'hidden'}}>
            <div style={{position: 'absolute', left: 60, top: 60, width: 130, height: 130, borderRadius: 34, background: C.pale, overflow: 'hidden'}}><Stones size={130}><Face y={302} happy={1} /></Stones></div>
            <div style={{position: 'absolute', left: 224, top: 78, width: 350, height: 40, borderRadius: 20, background: C.moss}} /><div style={{position: 'absolute', left: 224, top: 140, width: 240, height: 26, borderRadius: 13, background: '#DADCCE'}} />
            {[0, 1, 2, 3].map((i) => { const k = spring(t, R + 0.15 + i * 0.08, 16, 0.5); return <div key={i} style={{position: 'absolute', left: 60, top: 270 + i * 154, right: 60}}><div style={{width: [380, 300, 420, 340][i], height: 32, borderRadius: 16, background: '#C9CDBB'}} /><div style={{width: [500, 460, 520, 400][i], height: 22, borderRadius: 11, background: '#E6E7DC', marginTop: 20}} /><svg width={76} height={76} viewBox="0 0 24 24" style={{position: 'absolute', right: 0, top: 0, transform: `scale(${k})`}}><circle cx={12} cy={12} r={11} fill="#8FA768" /><path d="M7 12.500l3.300 3.300L17 9" stroke="#fff" strokeWidth={2.400} fill="none" strokeLinecap="round" strokeLinejoin="round" /></svg></div>; })}
          </Abs>
          <svg width={1080} height={1920} style={{position: 'absolute', inset: 0}}><path d="M-20 1270H210L250 1210L290 1270H350L392 1330L450 850L530 1610L590 1220L630 1270H690L730 1205L770 1270H830L880 960L950 1450L985 1270H1100" fill="none" stroke="#E2502E" strokeWidth={17} strokeLinejoin="round" strokeLinecap="round" pathLength={1} strokeDasharray="1 1" strokeDashoffset={1 - slash} opacity={slash > 0 ? 1 : 0} /></svg>
        </Fill>
        <Phone x={148 + (1 - swap) * 1100} y={740} z={1.94} time="15:02" overlay={<Tap at={tap} x={78} y={312} />}>
          <div style={{transform: `translateY(${-go(t, at('cv', 0, 1) + 0.6, 0.6, ease.inOut) * 178}px)`}}><ProposalScreen tapAt={tap} inn={at('cv', 0, 1) + 0.3} why="Client calls go with a higher heart rate for you." /></div>
        </Phone>
      </When>
    </>
  );
};
export const p7: Record<string, Def> = {
  '7.1': {Scene: Promoted, bg: C.olive, from: [520, 1100], sfx: ({at, R, beat}) => [[beat * 2 - 0.05, 'pop', 0.5], [beat * 2, 'chime', 0.4], [beat * 4, 'slam', 0.7], [beat * 4 + 0.3, 'nope', 0.3], [beat * 4 + 0.95, 'riser', 0.34], [R - 0.05, 'thud', 0.5], ...[0, 1, 2, 3].map((i): [number, string, number] => [R + 0.15 + i * 0.08, 'tick', 0.32]), [at('burnout') + 0.35, 'heart', 0.7], [at('cv', 0, 1) + 0.05, 'whoosh', 0.3], [at('cv', 0, 1) + 1.25, 'tap', 0.55], [at('cv', 0, 1) + 1.38, 'chime', 0.32]]},
};
