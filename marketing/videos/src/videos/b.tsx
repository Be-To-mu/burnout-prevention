import React from 'react';
import {Heart, LockSimple} from '@phosphor-icons/react';
import type {Def} from '../def';
import {C, Fill, Say, When, clamp, ease, go, lerp, mix, rand, spring, useVid, wobble} from '../lib';
import {D, DayPage, Device, Fallback, HealthAsk, Home, Mail, Onboarding, Plan, Profile, Proposal, Relax, Row, Schedule, Settings, Sheet, Tap, homePoint, pressAt} from '../app';
import {Caps, Stage, tint, wide} from '../film';
import {Advice, Battery, BeforeAfter, Boss, Code, Monday, NoSignUp, PhotoCard, Pile, RunawayDecline, Tetris} from '../props';
import {WE, WeekStrip} from '../week';
import {LockNote, Pages, THU, zoomed} from './a';

const NIGHT = '#1F2438';
const own = D.proposal as Plan, ask = {...D.ask, after: 'Product demo', why: 'A pattern in similar events: +6% heart rate across 4 meetings.', mode: 'ask'} as unknown as Plan;
const HEADS = 'Block 15 min to prepare at Thu 3 Dec 12:45–13:00 and 20 min to recover at Thu 3 Dec 14:00–14:20? · Work';

// ---------- 05 Can't move it ----------
const CantMove: React.FC = () => {
  const {t, at, R} = useVid();
  const phone = at('if') - 0.35, move = at('week') - 0.1, two = at('someone') - 0.45, send = at('runs') + 0.35, mail = send + 0.2, three = at('move') - 0.45, cant = at('all') - 0.12, add = at('fifteen') + 0.42, day = add + 0.2, four = at('or') - 0.4, keep = at('or', 0, 1) + 0.3, lock = at('reminder') - 0.45, open = at('nothing') - 0.2, yes = at('tap', 0, 1) - 0.1;
  const prep = spring(t, at('prepare') - 0.12, 13, 0.66), rec = spring(t, at('recover') - 0.12, 13, 0.66), scr = go(t, phone + 0.95, 0.55, ease.inOut) * 214, scr2 = go(t, two + 0.42, 0.4, ease.inOut) * 192;
  const sheet = (el: React.ReactNode, a: number) => <><Home /><Sheet k={go(t, a, 0.45)}>{el}</Sheet></>;
  return (
    <>
      <Fill s={{background: tint(t, [[0, '#F6E7DC'], [phone, C.platinum], [lock, '#DDE4CB']], mix)}} />
      <Say lines={[0]} whole hi={['drain']} mark="#EDB39A" out={R - 0.28} size={118} />
      <When to={R + 0.2}><Battery t={t} out={go(t, R - 0.25, 0.4, ease.in)} /></When>
      <When from={R - 0.15} to={phone + 0.45}><RunawayDecline t={t - R + 0.1} out={go(t, phone, 0.4, ease.in)} /></When>
      <Caps hi={["can't", 'yours', 'free', 'someone', 'email', 'prepare', 'recover', 'keep', 'reminder', 'nothing', 'tap']} mark={(x) => (x < phone ? '#EDB39A' : C.olive)} />
      <When from={phone - 0.1}>
        <Stage><Device dy={(1 - go(t, phone, 0.7)) * 1500} dark={t > lock + 0.2} time={t > lock ? '19:00' : '17:40'} shots={[wide(0), zoomed(at('finds') - 0.1, 470, 2.4), zoomed(move - 0.05, 590, 2.55, 185, 0.6), zoomed(move + 0.6, 300, 2.35, undefined, 0.55), wide(two + 0.4, 2.02, 0.5), zoomed(send - 0.05, 560, 2.5, 185, 0.6), wide(mail + 0.5, 2.1, 0.5), zoomed(at('email') + 0.7, 350, 2.45, undefined, 1.2), zoomed(three + 0.35, 480, 2.1, undefined, 0.45), zoomed(cant + 0.05, 590, 2.45, 185, 0.6), zoomed(cant + 0.7, 345, 2.5, undefined, 0.55), zoomed(day + 0.5, 330, 2.4, undefined, 0.6), wide(four + 0.4, 2.02, 0.5), zoomed(keep - 0.05, 600, 2.4, 185, 0.6), wide(lock + 0.4, 2.02, 0.6), zoomed(open + 0.6, 345, 2.42, undefined, 0.8)]}
          over={<><Tap on="Move it" at={move} x={79} y={622} /><Tap on="Ask to move" at={send} x={96} y={622} /><Tap on="Can't move this" at={cant} x={108} y={676} /><Tap on="Add to Calendar" at={add} x={112} y={384} from={[60, 90]} /><Tap on="Keep it" at={keep} x={78} y={730} from={[60, 60]} /><Tap on="Add prep" at={yes} x={150} y={372} from={[90, 190]} /></>}>
          <Pages list={[
            {at: 0, el: sheet(<Proposal plan={own} y={scr} k={spring(t, at('free') - 0.15, 13, 0.6)} press={[0, pressAt(t, move)]} />, 0)},
            {at: move + 0.2, how: 'fade', el: <DayPage day="Monday 7 Dec" rows={own.rows as Row[]} label="Moved" show={(i) => (i === 1 ? spring(t, move + 0.3, 13, 0.62) : 1)} />},
            {at: two, how: 'fade', el: sheet(<Proposal plan={ask} y={scr2} press={[0, pressAt(t, send)]} />, two)},
            {at: mail, how: 'fade', el: sheet(<Mail title="Product demo" to="tom@example.com" slot={D.ask.toShort} typed={clamp((t - mail - 0.25) / 1.7)} send={0} />, mail)},
            {at: three, how: 'fade', el: sheet(<Proposal plan={own} y={214} press={[1, pressAt(t, cant)]} />, three)},
            {at: cant + 0.18, how: 'fade', d: 0.25, el: sheet(<Fallback title="Client call" prep={`${D.proposal.prep.a}–${D.proposal.prep.b}`} recover={`${D.proposal.recover.a}–${D.proposal.recover.b}`} press={pressAt(t, add)} />, 0)},
            {at: day, how: 'push', el: <DayPage day="Thursday 3 Dec" rows={THU} hot="Client call" show={(i) => (THU[i].title.startsWith('Prep') ? prep : THU[i].title.startsWith('Recover') ? rec : 1)} />},
            {at: four, how: 'fade', el: sheet(<Proposal plan={own} y={214} press={[2, pressAt(t, keep)]} />, four)},
            {at: lock, how: 'fade', el: <LockNote day="Wednesday 2 December" time="19:00" at={at('reminder') - 0.05} open={open} tap={yes} title="Tomorrow: Client call" body={HEADS} actions={['Add prep + recovery', 'Dismiss']} />},
          ]} />
        </Device></Stage>
      </When>
    </>
  );
};

// ---------- 06 What calms you ----------
const PACKED: WE[] = [[0, .02, .13], [0, .17, .2], [0, .39, .1], [0, .51, .24], [0, .77, .2], [1, .02, .22], [1, .26, .12], [1, .4, .26], [1, .68, .13], [1, .83, .14], [2, .02, .1], [2, .14, .26], [2, .42, .2], [2, .66, .15], [2, .83, .14], [3, .02, .17], [3, .21, .16], [3, .39, .2], [3, .61, .12], [3, .75, .22], [4, .02, .24], [4, .28, .14], [4, .44, .12], [4, .58, .12], [4, .72, .1], [4, .84, .13]];
const Calms: React.FC = () => {
  const {t, at, R} = useVid();
  const sw = at('your') - 0.05, tell = at('so') - 0.35, h1 = at('tell') + 0.3, swipe = h1 + 0.22, h2 = at('like', 0, 1) + 0.02, cmp = at('compares') - 0.6, tries = at('after', 1) - 0.4, works = at('shows') - 0.15, one = at('for', 1) - 0.35, two = at('another') - 0.25, gap = at('then') - 0.4, plus = at('books') + 0.15;
  const pos = 2 * go(t, swipe, 0.55, ease.inOut), row = (i: number) => spring(t, at('least') - 0.1 + i * 0.16, 14, 0.7);
  return (
    <>
      <Fill s={{background: tint(t, [[0, C.pale], [R - 0.2, C.platinum], [tell, '#DDE4CB'], [cmp, C.platinum], [one, '#EEF1E0'], [gap, C.platinum]], mix)}} />
      <Say lines={[0, 1]} whole hi={['rest', 'otherwise']} out={R - 0.28} />
      <When to={R + 0.3}><Advice t={t} swipe={go(t, sw, 0.5, ease.in)} /></When>
      <When from={sw} to={R + 0.45}><Fill s={{opacity: 1 - go(t, R - 0.15, 0.4)}}><WeekStrip x={72} w={920} y={820} h={640} k={go(t, sw + 0.12, 0.7)} events={PACKED} show={(i) => spring(t, sw + 0.12 + rand(i) * 0.5, 15, 0.65)} /></Fill></When>
      <Caps hi={["coworker's", 'not', 'like', 'heart', 'before', 'during', 'after', 'three', 'works', 'movie', 'really', 'books']} />
      <When from={R - 0.05} to={tell + 0.35}><Fill s={{opacity: 1 - go(t, tell, 0.3)}}><BeforeAfter t={t} enter={R + 0.05} at={[at('might') - 0.75, at('might') - 0.1, at('calm') - 0.1]} end={at('down', 0, 1) + 0.1} drop={0} photo="walk" name="Their walk" result="♥ ±0%" resultAt={at('calm')} /></Fill></When>
      <When from={tell - 0.05} to={cmp + 0.4}>
        <Stage><Device dy={(1 - go(t, tell, 0.65)) * 1500 + go(t, cmp, 0.4, ease.in) * 1500} shots={[wide(0, 2.02), zoomed(h1 - 0.02, 400, 2.3, undefined, 0.6)]} over={<><Tap at={h1} x={326} y={252} from={[-30, 170]} /><Tap at={swipe} x={300} y={470} drag={[-210, 0, 0.42]} from={[20, 80]} /><Tap at={h2} x={326} y={252} from={[-60, 150]} /></>}><Onboarding at={pos} hearts={{walk: go(t, h1, 0.2), movie: go(t, h2, 0.2)}} /></Device></Stage>
      </When>
      <When from={cmp} to={tries + 0.4}><Fill s={{opacity: 1 - go(t, tries, 0.3)}}><BeforeAfter t={t} enter={cmp + 0.05} at={[at('before') - 0.1, at('during') - 0.1, at('after') - 0.1]} end={at('after') + 0.75} drop={1} photo="walk" name="Your walk" result="♥ ↓ 12%" resultAt={at('after') + 0.4} /></Fill></When>
      <When from={tries} to={one + 0.4}>
        <Stage o={1 - go(t, one, 0.3)}><Device dy={(1 - go(t, tries, 0.6)) * 1500} shots={[zoomed(0, 330, 2.2), zoomed(at('three') + 0.2, 330, 2.45), zoomed(works + 0.4, 330, 2.5)]}>
          <Pages list={[{at: 0, el: <Relax y={500 + 24 * (1 - row(2))} />}, {at: works, el: <Profile y={2080} />}]} /></Device></Stage>
      </When>
      <When from={one} to={gap + 0.4}><Fill s={{opacity: 1 - go(t, gap, 0.3)}}>
        <PhotoCard k={spring(t, one + 0.1, 14, 0.75)} x={70} y={620 + 40 * go(t, two, 0.5)} w={460} h={820} r={-2.5} photo="walk" name="Walk" result={'♥ ↓ 12%\n12 sessions'} pos="52% 40%" />
        <PhotoCard k={spring(t, two, 14, 0.75)} x={550} y={660 - 40 * go(t, two, 0.5)} w={460} h={820} r={2.5} photo="movie" name="Movie" result={'♥ ↓ 14%\n4 sessions'} />
      </Fill></When>
      <When from={gap}>
        <Stage><Device dy={(1 - go(t, gap, 0.65)) * 1500} shots={[wide(0), zoomed(at('gap') + 0.15, 270, 2.5, undefined, 0.9), zoomed(plus - 0.05, 275, 2.7, 230, 0.6), wide(plus + 0.9, 2.02, 0.7)]} over={<Tap at={plus} x={352} y={246} from={[-60, 170]} />}><Relax /><Sheet k={go(t, gap + 0.45, 0.45)}><Schedule press={pressAt(t, plus)} done={t > plus + 0.12 ? spring(t, plus + 0.12, 13, 0.7) : 0} /></Sheet></Device></Stage>
      </When>
    </>
  );
};

// ---------- 07 Your data stays ----------
const kw = '#D99A7C', ty = '#9CC2B4', pl = '#E9EBDD', st = '#C5D598';
const CODE: [string, string][][] = [
  [['func ', kw], ['requestAuthorization', st], ['() …', pl]],
  [['  // …', '#7E8570']],
  [['  try await ', kw], ['store', pl]],
  [['    .', pl], ['requestAuthorization', st], ['(', pl]],
  [['    toShare: ', pl], ['source == .', pl], ['demo', ty]],
  [['      ? ', kw], ['Set', ty], ['(types) ', pl], [': ', kw], ['[],', pl]],
  [['    read: ', pl], ['Set', ty], ['(types.', pl], ['map', st], [' {', pl]],
  [['      $0 ', pl], ['as ', kw], ['HKObjectType', ty]],
  [['    } + extra)', pl]],
  [['  )', pl]],
];
const Stays: React.FC = () => {
  const {t, at, R} = useVid();
  const shut = R - 0.55, set = at('doula') - 0.25, askk = at('you') - 0.4, off = at('off') + 0.05, stay = at('your', 2) - 0.4, acc = at('no') - 0.35, cal = at('your', 4) - 0.45, tap = at('tap', 0, 1) - 0.15, code = at('and', 1) - 0.4;
  const blind = go(t, shut, 0.32, ease.in) * (1 - go(t, set + 0.25, 0.5, ease.inOut)), on = (i: number) => (i === 5 ? go(t, at('choose') - 0.35 + 5 * 0.13, 0.22) * (1 - go(t, off, 0.22)) : go(t, at('choose') - 0.35 + i * 0.13, 0.22));
  return (
    <>
      <Fill s={{background: tint(t, [[0, C.olive], [set, C.platinum], [stay, C.mossDeep], [acc, C.platinum], [cal, '#DDE4CB'], [code, C.platinum]], mix)}} />
      <Say lines={[0]} whole hi={['none']} mark={C.platinum} out={R - 0.25} size={118} />
      <Caps hi={['reads', 'choose', 'off', 'phone', 'no', 'never', 'tap', 'open', 'check']} color={(x) => (x > stay && x < acc ? C.platinum : C.ink)} mark={(x) => (x > stay && x < acc ? '#5F7A3F' : C.olive)} />
      <When to={stay + 0.05}>
        <Stage top={lerp(560, 438, go(t, set, 0.4))}><Device tilt={-3 * (1 - go(t, set, 0.5))} dy={wobble(t, shut + 0.32, 9, 8) * 16 + 170 * (1 - go(t, set, 0.55))} shots={[{t: 0, y: 330, z: 1.9, x: 230}, wide(set + 0.6, 2.02, 0.6), zoomed(at('apple') - 0.05, 270, 2.55), wide(askk + 0.4, 2.02, 0.5), zoomed(at('choose') + 0.5, 430, 2.35, undefined, 0.8), zoomed(off - 0.05, 560, 2.75, 230, 0.7)]}
          over={<><div style={{position: 'absolute', inset: 0, overflow: 'hidden', borderRadius: 55}}><div style={{position: 'absolute', left: 0, right: 0, top: 0, height: `${blind * 100}%`, background: `repeating-linear-gradient(${C.moss} 0 34px, ${C.mossDeep} 34px 37px)`, overflow: 'hidden'}}><div style={{position: 'absolute', left: 0, right: 0, bottom: 380, textAlign: 'center', color: C.platinum}}><LockSimple size={120} weight="fill" /></div></div></div><Tap at={off} x={342} y={591} from={[-90, 130]} /></>}>
          <Pages list={[{at: 0, el: <Home graph={{lit: 'peaks', k: 0}} />}, {at: set + 0.05, how: 'cut', el: <><Profile /><Sheet k={go(t, set + 0.55, 0.45)}><Settings note={go(t, at('only') - 0.1, 0.4)} /></Sheet></>}, {at: askk, how: 'fade', el: <HealthAsk on={on} allow={go(t, at('choose'), 0.3)} />}]} />
        </Device></Stage>
        {t < R + 0.8 && <Boss t={t} shut={shut} />}
      </When>
      <When from={stay - 0.05} to={acc + 0.45}>
        <Stage o={1 - go(t, acc, 0.35)}><Device dy={(1 - go(t, stay, 0.6)) * 1400} shots={[{t: 0, y: 330, z: 1.72}]} cy={1100} over={<div style={{position: 'absolute', inset: 0, overflow: 'hidden', borderRadius: 55}}><div style={{position: 'absolute', inset: 0, background: 'rgba(249,248,242,.72)'}} />{Array.from({length: 9}, (_, i) => { const u = t - stay, tri = (x: number) => Math.abs((((x % 2) + 2) % 2) - 1), x = 34 + tri(rand(i) * 2 + u * (0.5 + rand(i + 9) * 0.5)) * 300, y = 90 + tri(rand(i + 3) * 2 + u * (0.32 + rand(i + 5) * 0.34)) * 590, s = 34 + rand(i + 2) * 34; return <div key={i} style={{position: 'absolute', left: x, top: y, transform: `scale(${spring(t, stay + 0.1 + i * 0.05, 14, 0.6) * (1 + Math.max(0, Math.sin(t * 8 + i)) * 0.08)})`}}><Heart size={s} weight="fill" color={[C.hotLine, C.calm, C.stress][i % 3]} /></div>; })}</div>}><Home /></Device></Stage>
      </When>
      <When from={acc} to={cal + 0.4}><NoSignUp t={t - acc} strike={at('no') - acc + 0.05} /></When>
      <When from={cal} to={code + 0.45}>
        <Stage o={1 - go(t, code, 0.35)}><Device dy={(1 - go(t, cal, 0.6)) * 1500} shots={[wide(0), zoomed(at('never') - 0.1, 520, 2.4), zoomed(tap + 0.1, 560, 2.55, 185)]} over={<Tap on="Move it" at={tap} x={79} y={622} from={[110, 170]} />}>
          <Pages list={[{at: 0, el: <><Home /><Sheet k={1}><Proposal y={214} press={[0, pressAt(t, tap)]} /></Sheet></>}, {at: tap + 0.18, how: 'fade', el: <DayPage day="Monday 7 Dec" rows={own.rows as Row[]} label="Moved" show={(i) => (i === 1 ? spring(t, tap + 0.24, 13, 0.62) : 1)} />}]} /></Device></Stage>
      </When>
      <When from={code}><Code t={t} at={code + 0.1} file="App/HealthStore.swift" lines={CODE} lit={go(t, at('check') - 0.35, 0.35)} mark={[6, 7, 8]} /></When>
    </>
  );
};

// ---------- 08 Sunday scaries ----------
const SUN = Date.UTC(2026, 10, 29, 18, 20) / 1000, THUPEAK = D.peaks.filter((p) => p.t > SUN - 7 * 86400 && p.t < SUN).sort((a, b) => b.level - a.level)[0].t;
const Sunday: React.FC = () => {
  const {t, at, R, tm} = useVid();
  const tet = at('next') - 0.35, pile = at('you') - 0.4, home = at('what') - 0.4, pinch = at('pinch'), week = at('see'), hit = at('thursday') - 0.05, prop = at('so') - 0.35, move = at('meeting') + 0.3;
  const talk = tm.lines.slice(0, 2).flatMap((l) => l.words).reduce((o, [, a, b]) => (t >= a && t <= b ? Math.max(o, Math.sin(((t - a) / (b - a)) * Math.PI)) : o), 0);
  const hits = [0, 1, 2, 3, 4, 5].map((i) => lerp(at('know'), at('back-to-backs') + 0.35, i / 5)), z = go(t, pinch + 0.05, week + 0.5 - pinch, ease.inOut), span = lerp(1, 7, z) * 86400;
  const [px, py] = homePoint(THUPEAK, SUN, 7 * 86400), scr = go(t, prop + 0.75, 0.5, ease.inOut) * 214, fingers = go(t, pinch - 0.35, 0.2) * (1 - go(t, week + 0.55, 0.25));
  return (
    <>
      <Fill s={{background: tint(t, [[0, NIGHT], [tet, C.platinum], [pile, '#F2E3D6'], [home, NIGHT], [prop, C.platinum]], mix)}} />
      <Say lines={[0, 1]} whole hi={['scaries', 'talking']} mark="#4A5486" color={C.platinum} dim={0.42} out={R - 0.3} />
      <When to={R + 0.3}><Monday t={t} open={talk} out={go(t, R - 0.3, 0.45, ease.in)} /></When>
      <Caps hi={['tetris', '4pm', 'six', 'which', 'pinch', 'whole', 'thursday', 'move', 'before']} color={(x) => (x > home && x < prop ? C.platinum : C.ink)} mark={(x) => (x > home && x < prop ? '#4A5486' : x > pile && x < home ? '#EDB39A' : C.olive)} />
      <When from={tet} to={pile + 0.4}><Tetris t={t - tet} every={0.115} out={go(t, pile, 0.35, ease.in)} /></When>
      <When from={pile} to={home + 0.35}><Fill s={{opacity: go(t, pile + 0.05, 0.3)}}><Pile t={t} hits={hits} out={go(t, home, 0.3)} /></Fill></When>
      <When from={home}>
        <Stage><Device dy={(1 - go(t, home, 0.7)) * 1500} time="18:20" shots={[wide(0), zoomed(at('day') + 0.1, 330, 2.35, 206, 0.9), zoomed(pinch, 330, 2.42), zoomed(hit - 0.05, py + 60, 3.1, px, 0.5), wide(prop + 0.35, 2.02, 0.5), zoomed(at('one') + 0.05, 560, 2.35, undefined, 0.6), zoomed(move - 0.02, 595, 2.6, 185, 0.5), wide(move + 0.75, 2.1, 0.6)]}
          over={<>{fingers > 0 && [-1, 1].map((s) => <div key={s} style={{position: 'absolute', left: 201 + s * lerp(120, 26, z) - 21, top: 340 + s * lerp(-70, -14, z) - 21, width: 42, height: 42, borderRadius: 42, background: 'rgba(34,37,28,.30)', border: '1.300px solid rgba(255,255,255,.85)', opacity: fingers, zIndex: 60}} />)}<Tap at={hit} x={px} y={py} from={[30, 130]} /><Tap on="Move it" at={move} x={79} y={622} /></>}>
          <Pages list={[
            {at: 0, el: <><Home badge={1} graph={{end: SUN, span, ...(t > hit ? {pick: THUPEAK, pickK: go(t, hit, 0.25)} : {})}} /><Sheet k={go(t, prop, 0.45)}><Proposal y={scr} k={spring(t, prop + 1, 13, 0.6)} press={[0, pressAt(t, move)]} /></Sheet></>},
            {at: move + 0.18, how: 'fade', el: <DayPage day="Monday 7 Dec" rows={own.rows as Row[]} label="Moved" show={(i) => (i === 1 ? spring(t, move + 0.26, 13, 0.62) : 1)} />},
          ]} />
        </Device></Stage>
      </When>
    </>
  );
};

type S = [number, string, number][];
export const B: Record<string, Def> = {
  '05': {Scene: CantMove, bg: '#F6E7DC', from: [520, 1100], sfx: ({at, R}): S => [...[0, 1, 2, 3].map((i) => [0.28 + i * 0.4, 'nope', 0.2] as S[0]), [R - 0.2, 'whoosh', 0.28], ...[0.5, 0.85, 1.2].map((a) => [R - 0.1 + a, 'boing', 0.26] as S[0]), [at('if') - 0.35, 'whooshbig', 0.26], [at('free') - 0.1, 'pop', 0.38], [at('week') - 0.1, 'tap', 0.6], [at('week') + 0.22, 'chime', 0.26], [at('someone') - 0.4, 'whoosh', 0.18], [at('runs') + 0.35, 'tap', 0.55], ...Array.from({length: 13}, (_, i) => [at('runs') + 0.8 + i * 0.13, 'key', 0.2] as S[0]), [at('move') - 0.4, 'whoosh', 0.18], [at('all') - 0.12, 'tap', 0.5], [at('fifteen') + 0.42, 'tap', 0.5], [at('prepare') - 0.08, 'pop', 0.45], [at('recover') - 0.08, 'pop', 0.45], [at('recover') + 0.05, 'chime', 0.22], [at('or', 0, 1) + 0.3, 'tap', 0.5], [at('reminder'), 'ding', 0.36], [at('nothing') - 0.15, 'pop', 0.25], [at('tap', 0, 1) - 0.1, 'tap', 0.65]]},
  '06': {Scene: Calms, bg: C.pale, from: [520, 1100], sfx: ({at, R}): S => [[at('your') - 0.05, 'whoosh', 0.3], ...[0, 1, 2, 3, 4].map((i) => [at('your') + 0.12 + i * 0.1, 'tick', 0.26] as S[0]), [R, 'whoosh', 0.2], [at('calm') + 0.02, 'nope', 0.28], [at('so') - 0.35, 'whooshbig', 0.2], [at('tell') + 0.3, 'pop', 0.45], [at('tell') + 0.55, 'paper', 0.22], [at('like', 0, 1) + 0.02, 'pop', 0.48], [at('before') - 0.08, 'heart', 0.5], [at('during') - 0.08, 'heart', 0.5], [at('after') - 0.05, 'heart', 0.45], [at('after') + 0.4, 'chime', 0.24], ...[0, 1, 2].map((i) => [at('three') - 0.15 + i * 0.18, 'tick', 0.32] as S[0]), [at('shows') - 0.1, 'whoosh', 0.18], [at('for', 1) - 0.2, 'pop', 0.4], [at('another') - 0.2, 'pop', 0.42], [at('then') - 0.35, 'whooshbig', 0.18], [at('books') + 0.15, 'tap', 0.6], [at('books') + 0.35, 'chime', 0.3]]},
  '07': {Scene: Stays, bg: C.olive, from: [520, 1100], sfx: ({at, R}): S => [[0.02, 'boing', 0.24], [R - 0.25, 'slam', 0.42], [at('doula') - 0.1, 'paper', 0.24], [at('only') - 0.05, 'pop', 0.34], ...[0, 1, 2, 3, 4, 5, 6].map((i) => [at('choose') - 0.35 + i * 0.13, 'switch', 0.24] as S[0]), [at('off') + 0.05, 'switch', 0.5], [at('your', 2) - 0.4, 'whooshbig', 0.24], [at('phone') - 0.1, 'heart', 0.5], [at('no'), 'paper', 0.36], [at('no') + 0.42, 'whoosh', 0.3], [at('your', 4) - 0.45, 'whoosh', 0.2], [at('tap', 0, 1) - 0.15, 'tap', 0.65], [at('tap', 0, 1) + 0.08, 'chime', 0.24], [at('and', 1) - 0.35, 'whooshbig', 0.2], ...[0, 1, 2, 3, 4, 5].map((i) => [at('and', 1) - 0.1 + i * 0.09, 'key', 0.2] as S[0]), [at('check') - 0.3, 'shimmer', 0.18]]},
  '08': {Scene: Sunday, bg: NIGHT, from: [520, 1100], sfx: ({at, R}): S => [...[0.45, 1.0, 1.5, 2.0, 2.45].map((a) => [a, 'pop', 0.24] as S[0]), [R - 0.28, 'whoosh', 0.28], ...Array.from({length: 11}, (_, i) => [at('next') + i * 0.115, 'thud', 0.2] as S[0]), ...[0, 1, 2, 3, 4, 5].map((i) => [lerp(at('know'), at('back-to-backs') + 0.35, i / 5), 'thud', 0.42 + i * 0.03] as S[0]), [at('what') - 0.4, 'whooshbig', 0.26], [at('pinch') + 0.05, 'paper', 0.2], [at('see'), 'shimmer', 0.18], [at('thursday') - 0.05, 'tap', 0.5], [at('thursday') + 0.02, 'thud', 0.4], [at('so') - 0.3, 'whoosh', 0.18], [at('meeting') + 0.3, 'tap', 0.6], [at('meeting') + 0.55, 'chime', 0.28]]},
};
