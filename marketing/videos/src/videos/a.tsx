import React from 'react';
import type {Def} from '../def';
import {C, Fill, SANS, DISPLAY, Say, When, clamp, ease, go, lerp, mix, spring, useVid} from '../lib';
import {CheckIn, D, DayPage, Device, Fallback, Home, HomeProps, Lock, Note, Proposal, Row, Section, Sheet, Stressor, Tap, Triggers, Scroll, homePoint, stylePoint, pressAt, Photo, CheckInCard} from '../app';
import {Caps, Stage, tint, wide} from '../film';
import {Bubble, Envelope, Ev, Feed, Lights, MeetGrid, WatchVsCalendar} from '../props';

// ---------- helpers for app flows ----------
type Page = {at: number; el: React.ReactNode; how?: 'push' | 'fade' | 'cut'; d?: number};
/** One screen after another, moving the way iOS moves them. */
export const Pages: React.FC<{list: Page[]}> = ({list}) => {
  const {t} = useVid(); let i = 0; list.forEach((p, j) => { if (t >= p.at) i = j; });
  const cur = list[i], prev = list[i - 1], how = cur.how ?? 'push', k = i && how !== 'cut' ? go(t, cur.at, cur.d ?? 0.42) : 1, box: React.CSSProperties = {position: 'absolute', inset: 0, background: C.platinum};
  return <>{k < 1 && prev && <div key={i - 1} style={{...box, transform: how === 'push' ? `translateX(${-k * 30}%)` : undefined}}>{prev.el}</div>}<div key={i} style={{...box, ...(how === 'push' ? {transform: `translateX(${(1 - k) * 100}%)`, boxShadow: k < 1 ? '-8px 0 30px rgba(20,22,15,.12)' : undefined} : {opacity: k})}}>{cur.el}</div></>;
};
/** A notification sliding in from the top of the screen. */
export const Banner: React.FC<{at: number; to?: number; title: string; body: string}> = ({at, to = 1e9, title, body}) => { const {t} = useVid(), k = spring(t, at, 13, 0.75) * (1 - go(t, to, 0.3, ease.in)); return k > 0.001 ? <div style={{position: 'absolute', left: 16, top: lerp(-120, 58, k), zIndex: 50}}><Note title={title} body={body} /></div> : null; };
/** A notification landing on the lock screen, opening, and being answered. */
export const LockNote: React.FC<{day: string; time: string; at: number; open?: number; tap?: number; pick?: number; title: string; body: string; actions?: string[]; y?: number; photo?: string}> = ({day, time, at, open = 1e9, tap = 1e9, pick = 0, title, body, actions, y = 232, photo}) => {
  const {t} = useVid(), k = spring(t, at, 13, 0.72), o = go(t, open, 0.35);
  return <Lock day={day} time={time} blur={o} photo={photo}><div style={{position: 'absolute', left: 16, top: y, opacity: clamp(k * 2), transform: `translateY(${(1 - k) * 40}px) scale(${lerp(0.9, 1, k) + 0.02 * o})`}}><Note title={title} body={body} actions={actions} open={o} press={[pick, t >= tap - 0.1 ? Math.max(pressAt(t, tap), go(t, tap, 0.15)) : 0]} /></div></Lock>;
};
/** "What stresses you" at the top of the Profile tab. */
export const Stress: React.FC<{y?: number; k?: (i: number) => number; j?: (i: number) => number; live?: [number, number]; badge?: number}> = ({y = 0, k, j, live, badge = 2}) => <Scroll y={y} tab={2} badge={badge}><Section text="What stresses you" s={{marginBottom: 16}} /><div style={{display: 'flex', flexDirection: 'column', gap: 16}}><Triggers k={k} live={live} /><Stressor k={j} /></div></Scroll>;
export const THU: Row[] = (() => { const r = D.days.thu as Row[], i = r.findIndex((x) => x.title === 'Client call'); return [...r.slice(1, i), {title: 'Prep: Client call', a: '12:45', b: '13:00', new: true}, r[i], {title: 'Recover after Client call', a: '14:00', b: '14:20', new: true}, ...r.slice(i + 1, i + 3)]; })();
export const TOP = D.day.tiers[0].peaks[0].t;
const zoomed = (t: number, y: number, z = 2.7, x?: number, d?: number) => ({t, y, z, x, d});
export {zoomed};
const DARK = '#14160F';

// ---------- 01 Working Christmas ----------
const Christmas: React.FC = () => {
  const {t, at, R, beat} = useVid();
  const rota = R + 0.12, out = go(t, R - 0.3, 0.45, ease.in), day = go(t, at('move') - 0.75, 0.6, ease.inOut), extra = at('extra') - 0.05;
  const cant = at('shift') + 0.18, add = at('after') + 0.1, lock = at('then') - 0.3, book = at('tap') + 0.12, page2 = at('twenty') - 0.18;
  const why = {title: 'Shift', from: 'Fri 25 Dec 07:00–19:00', after: 'Shift'};
  const xmas: Row[] = [{title: 'Prep: Shift', a: '06:45', b: '07:00', new: true}, {title: 'Shift', a: '07:00', b: '19:00'}, {title: 'Recover after Shift', a: '19:00', b: '19:20', new: true}];
  const rec = spring(t, at('recover') - 0.2, 13, 0.66), walk = spring(t, at('time') - 0.35, 13, 0.66), ink = day > 0.5 ? C.ink : C.platinum;
  return (
    <>
      <Fill s={{background: mix(C.night, C.platinum, day)}} />
      <Fill s={{background: 'radial-gradient(900px 700px at 50% 68%, rgba(233,139,102,.20), transparent 70%)', opacity: 1 - day}} />
      <Lights t={t} beat={beat} y={92} o={1 - day} />
      <Say lines={[0, 1]} whole hi={['christmas']} mark="#8E3B2E" color={C.platinum} dim={0.45} y={262} out={R - 0.3} />
      <Caps hi={['zero', "can't", 'after', 'twenty', 'calms', 'yours']} color={ink} mark={day > 0.5 ? C.olive : '#8E3B2E'} y={day > 0.5 ? 232 : 280} />
      <When to={R + 0.2}><Device shots={[{t: 0, y: 270, z: 1.86}]} tilt={-2.5 + t * 0.35} dark bg="#22261D" time="23:48" dy={out * 1300 + (1 - go(t, -0.3, 0.6)) * 60} cy={1340}><Feed t={t} beat={beat} /></Device></When>
      <When from={rota} to={at('move') + 0.2}>
        <Fill s={{opacity: 1 - day, transform: `translateY(${-day * 200}px)`}}>
          {['Friday 25', 'Saturday 26', 'Sunday 27'].map((d, i) => { const k = spring(t, R + 0.15 + i * 0.55, 13, 0.7); return <div key={d} style={{position: 'absolute', left: 80, top: 680 + i * 196, width: 880, opacity: clamp(k * 2), transform: `translateY(${(1 - k) * 220}px)`}}>
            <div style={{position: 'absolute', left: 6, top: 48, width: 300, fontFamily: DISPLAY, fontWeight: 540, fontSize: 48, letterSpacing: '-0.022em', color: C.platinum}}>{d}</div><Ev x={300} y={0} w={580} h={168} r={34} kind="hot" size={54} title="Shift" sub="07:00–19:00" /></div>; })}
          <div style={{position: 'absolute', left: 80, top: 1296, width: 880, height: 150, borderRadius: 34, border: '4px dashed #8E3B2E', boxSizing: 'border-box', display: 'flex', alignItems: 'center', justifyContent: 'space-between', padding: '0 44px', color: C.platinum, fontFamily: SANS, fontWeight: 600, fontSize: 54, letterSpacing: '-0.02em', opacity: go(t, extra - 0.35, 0.25)}}><span>Extra pay</span><span style={{fontSize: 84, color: C.ember, transform: `scale(${spring(t, extra, 14, 0.5)})`}}>£0</span></div>
        </Fill>
      </When>
      <When from={at('move') - 0.8}>
        <Stage><Device dy={(1 - go(t, at('move') - 0.75, 0.7)) * 1500} dark={t > lock + 0.2 && t < book + 0.5} time={t > lock ? '19:24' : '08:10'} shots={[wide(0), zoomed(cant + 0.05, 400, 2.5, undefined, 0.7), zoomed(add - 0.15, 350, 2.5), zoomed(at('recover') + 0.1, 310, 2.72), wide(lock + 0.3, 2.02, 0.6), zoomed(at('one', 0) - 0.05, 345, 2.55), wide(book + 0.75, 2.02, 0.7)]}
          over={<><Tap on="Can't move this" at={cant} x={108} y={432} /><Tap on="Add to Calendar" at={add} x={112} y={384} /><Tap on="Book it" at={book} x={90} y={352} /></>}>
          <Pages list={[
            {at: 0, el: <><Home /><Sheet k={1}><Proposal plan={why} press={[1, pressAt(t, cant)]} /></Sheet></>},
            {at: cant + 0.22, how: 'fade', d: 0.3, el: <><Home /><Sheet k={1}><Fallback title="Shift" prep="Fri 25 Dec 06:45–07:00" recover="Fri 25 Dec 19:00–19:20" press={pressAt(t, add)} /></Sheet></>},
            {at: page2, el: <DayPage day="Friday 25 Dec" rows={xmas} hot="Shift" show={(i) => (i === 0 ? 1 : i === 2 ? rec : 1)} />},
            {at: lock, how: 'fade', el: <LockNote day="Sunday 27 December" time="19:24" at={at('finds') - 0.1} open={at('whatever') - 0.1} tap={book} title="Time to recover" body={'Book Walk Mon 28 Dec 10:00–10:30? · Work'} actions={['Book it', 'Not now']} />},
            {at: book + 0.35, how: 'fade', el: <DayPage day="Monday 28 Dec" rows={[{title: 'Walk', a: '10:00', b: '10:30', new: true}]} show={() => walk} note={<div style={{height: 250, borderRadius: 24, overflow: 'hidden', marginBottom: 18}}><Photo id="walk" /></div>} />},
          ]} />
        </Device></Stage>
      </When>
    </>
  );
};

// ---------- 02 Review week ----------
const Review: React.FC = () => {
  const {t, at, R} = useVid();
  const chat = at('can') - 0.12, calm = at('cancel') - 0.65, keep = at('week') + 0.12, lock = at('but') - 0.25, open = at('heads-up') + 0.05, add = at('heads-up', 0, 1) + 0.18, day = at('fifteen') - 0.22;
  const dread = clamp((t - chat) / (calm - chat)), typing = go(t, at('no') - 0.05, 0.2) * (1 - go(t, at('agenda') + 0.4, 0.2)), light = go(t, calm, 0.5, ease.inOut);
  const body = 'Block 15 min to prepare at Thu 3 Dec 13:45–14:00 and 20 min to recover at Thu 3 Dec 14:45–15:05? · Work';
  const rows: Row[] = [{title: 'Supplier sync', a: '11:15', b: '12:00'}, {title: 'Prep: Year-end review', a: '13:45', b: '14:00', new: true}, {title: 'Year-end review', a: '14:00', b: '14:45'}, {title: 'Recover after Year-end review', a: '14:45', b: '15:05', new: true}, {title: 'Marketing catch-up', a: '15:15', b: '16:00'}, {title: 'All hands', a: '16:15', b: '17:00'}];
  const prep = spring(t, at('prepare') - 0.2, 13, 0.66), rec = spring(t, at('recover') - 0.2, 13, 0.66);
  return (
    <>
      <Fill s={{background: tint(t, [[0, C.olive], [R - 0.25, DARK], [calm, C.platinum]], mix)}} />
      <Say lines={[0]} whole hi={["can't", 'open']} mark={C.platinum} out={R - 0.3} size={107} />
      <When to={R + 0.3}><Envelope t={t} out={go(t, R - 0.3, 0.5, ease.in)} /></When>
      <Caps skip={[2]} hi={['no', "can't", 'heads-up', 'fifteen', 'twenty', "don't"]} color={light > 0.5 ? C.ink : C.platinum} mark={light > 0.5 ? C.olive : '#8E3B2E'} />
      <When from={R - 0.1} to={calm + 0.5}><Fill s={{opacity: 1 - light, transform: `scale(${1 + dread * 0.1})`, transformOrigin: '42% 46%'}}><Bubble t={t} text="can we chat tomorrow?" at={chat} typing={typing} dread={dread} bpm={76} /></Fill></When>
      <When from={calm}>
        <Stage><Device dy={(1 - go(t, calm, 0.7)) * 1500} dark={t > lock + 0.2 && t < day + 0.2} time={t > lock && t < day + 0.2 ? '19:00' : '17:40'} shots={[wide(0), zoomed(keep - 0.1, 400, 2.5), wide(lock + 0.35, 2.02, 0.6), zoomed(open + 0.35, 350, 2.45), wide(day + 0.4, 2.1), zoomed(at('recover') + 0.1, 330, 2.6), zoomed(at('straight') - 0.05, 400, 2.6)]}
          over={<><Tap on="Keep it" at={keep} x={78} y={485} /><Tap on="Add prep" at={add} x={124} y={372} /></>}>
          <Pages list={[
            {at: 0, el: <><Home /><Sheet k={1}><Proposal plan={{title: 'Year-end review', from: 'Thu 3 Dec 14:00–14:45', after: 'Year-end review'}} press={[2, pressAt(t, keep)]} /></Sheet></>},
            {at: lock, how: 'fade', el: <LockNote day="Wednesday 2 December" time="19:00" at={at('evening') - 0.1} open={open} tap={add} title="Tomorrow: Year-end review" body={body} actions={['Add prep + recovery', 'Dismiss']} />},
            {at: day, how: 'fade', el: <DayPage day="Thursday 3 Dec" rows={rows} hot="Year-end review" show={(i) => (i === 1 ? prep : i === 3 ? rec : 1)} />},
          ]} />
        </Device></Stage>
      </When>
    </>
  );
};

// ---------- 03 Meet Doula ----------
const Meet: React.FC = () => {
  const {t, at, R} = useVid();
  const out = go(t, R - 0.32, 0.42, ease.in), tap = at('peak') + 0.05, lock = at('after') - 0.3, open = at('asks') + 0.3, feel = at('feel', 0, 1) + 0.12, weeks = at('give') - 0.25, prop = at('offers') - 0.15, move = at('once') + 0.14, moved = at('moves') - 0.15, usual = at('people') - 0.35, contour = at('this', 1) - 0.05;
  const [px, py] = homePoint(TOP), draw = D.now - 86400 + 86400 * go(t, R + 0.15, 1.6, ease.inOut), wk = lerp(1, 7, go(t, usual + 0.3, 1.5, ease.inOut)) * 86400;
  const sleepLit = go(t, at('sleep') - 0.1, 0.25) * (1 - go(t, at('health', 0, 1) + 0.1, 0.4)), meetLit = go(t, at('meetings') - 0.1, 0.25) * (1 - go(t, at('behind', 0, 1) + 0.2, 0.4));
  const picked = t > tap, scr = go(t, prop + 0.75, 0.6, ease.inOut) * 214;
  const graph: HomeProps['graph'] = t < at('puts') - 0.2 ? {upTo: draw, lit: 'recovery', k: sleepLit} : {lit: 'meetings', k: meetLit, pick: picked ? TOP : null, pickK: go(t, tap, 0.25)};
  const pat = [0, 1, 2].reduce((s, i) => { const x = t - at('pattern') + 0.1 - i * 0.75; return s + (x > 0 && x < 0.7 ? Math.sin((x / 0.7) * Math.PI) : 0); }, 0);
  return (
    <>
      <Fill s={{background: tint(t, [[0, C.platinum], [lock, '#DDE4CB'], [weeks, C.platinum], [usual, C.mossDeep]], mix)}} />
      <Say lines={[0, 1]} whole hi={['stressed', "doesn't"]} out={R - 0.3} />
      <When to={R + 0.15}><WatchVsCalendar t={t} cal={at('your', 1) - 0.1} out={out} /></When>
      <Caps hi={['connects', 'heart', 'sleep', 'meetings', 'client', 'stressed', 'keeps', 'next', 'better', 'once', 'moves', 'here', 'change']} color={t > usual ? C.platinum : C.ink} mark={t > usual ? '#5F7A3F' : C.olive} />
      <When from={R - 0.2}>
        <Stage><Device dy={(1 - go(t, R - 0.12, 0.75)) * 1500} dark={t > lock + 0.2 && t < feel - 0.7} time={t < lock ? '17:40' : t < weeks ? '15:02' : '17:40'}
          shots={[wide(0, 1.72), zoomed(at('sleep') + 0.1, 330, 2.42, 190, 1.4), zoomed(at('meetings') + 0.2, 330, 2.42, 212, 1.2), zoomed(tap - 0.05, py + 20, 3.3, px - 36, 0.7), zoomed(at('client') - 0.1, 690, 2.55, undefined, 0.75), wide(lock + 0.3, 2.02, 0.6), zoomed(feel - 0.35, 600, 2.4, undefined, 0.6), wide(weeks + 0.35, 2.02, 0.6), zoomed(at('keeps') + 0.1, 220, 2.6), zoomed(at('spots') + 0.2, 380, 2.6), wide(prop + 0.3, 2.02, 0.5), zoomed(at('better') + 0.1, 560, 2.35), zoomed(move - 0.05, 600, 2.7, 180, 0.6), wide(moved + 0.5, 2.1), wide(usual + 0.4, 1.85), zoomed(at('while') + 0.6, 340, 2.42, undefined, 2.2)]}
          over={<><Tap at={tap} x={px} y={py} /><Tap on="Client call looked" at={open + 0.28} x={250} y={286} /><Tap on="Very stressed" at={feel} x={120} y={650} /><Tap at={prop - 0.2} x={130} y={430} from={[60, 120]} /><Tap on="Move it" at={move} x={82} y={622} /><Tap at={contour} x={stylePoint('contours')[0]} y={stylePoint('contours')[1]} /><Banner at={moved + 0.15} to={usual - 0.1} title="Moved Client call to Mon 7 Dec 10:00." body="Book Walk Tue 1 Dec 17:45–18:15? · Work" /></>}>
          <Pages list={[
            {at: 0, el: <Home graph={graph} />},
            {at: lock, how: 'fade', el: <LockNote day="Tuesday 1 December" time="15:02" at={at('meeting') - 0.1} title="Client call looked stressful. Was it?" body="Your heart rate was well above your normal. Your answer helps me learn." />},
            {at: open + 0.34, how: 'fade', d: 0.25, el: <><Home /><Sheet k={go(t, open + 0.36, 0.5)} h={410} grab><CheckIn title="Client call" press={pressAt(t, feel)} done={go(t, feel, 0.15)} /></Sheet></>},
            {at: weeks, el: <><Stress k={(i) => spring(t, weeks + 0.25 + i * 0.12, 14, 0.75)} y={0} /><Sheet k={go(t, prop, 0.5)}><Proposal y={scr} k={spring(t, at('time') - 0.3, 13, 0.6)} press={[0, pressAt(t, move)]} /></Sheet></>},
            {at: moved, how: 'fade', el: <DayPage day="Monday 7 Dec" rows={D.proposal.rows as Row[]} label="Moved" show={(i) => (i === 1 ? spring(t, moved + 0.12, 13, 0.62) : 1)} />},
            {at: usual, how: 'fade', el: <Home graph={{span: wk, style: t > contour ? 'contours' : 'line', lit: 'peaks', k: pat}} />},
          ]} />
        </Device></Stage>
      </When>
    </>
  );
};

// ---------- 04 Which meetings ----------
const Which: React.FC = () => {
  const {t, at, R} = useVid();
  const w = at('which') - 0.08, tap = at('tap') + 0.2, [px, py] = homePoint(TOP), quiet = at('never') - 0.55, after = at('right') - 0.1, card = at('your') - 0.3, ans = at('answer') + 0.2, walk = at('fast') - 0.35, flags = at('three') - 0.3, next = at('then') - 0.1;
  const pulse = (a: number, d = 0.9) => { const x = t - a; return x > 0 && x < d ? Math.sin((x / d) * Math.PI) : 0; }, up = pulse(at('stress') - 0.25, 1.1), down = pulse(at('recovery') - 0.3, 1.3);
  const ticking = clamp((t - quiet - 0.2) / (after - quiet - 0.3)), min = 30 + Math.floor(ticking * 32), clock = min >= 60 ? `15:0${min - 60}` : `14:${min}`, n = 1 + (t > at('flags') - 0.05 ? 1 : 0) + (t > at('calls') - 0.1 ? 1 : 0);
  const live: [number, number] = [n, spring(t, n === 3 ? at('calls') - 0.1 : n === 2 ? at('flags') - 0.05 : flags, 15, 0.5)];
  return (
    <>
      <Fill s={{background: tint(t, [[0, C.platinum], [quiet, '#DDE4CB'], [card, C.platinum], [flags, '#F2DED2'], [next, C.platinum]], mix)}} />
      <Say lines={[0, 1]} whole hi={['which']} mark="#EDB39A" out={R - 0.28} size={118} />
      <When to={R + 0.3}><MeetGrid t={t} which={w} out={go(t, R - 0.25, 0.4, ease.in)} /></When>
      <Caps hi={['stress', 'recovery', 'peak', 'meeting', 'never', 'after', 'answer', 'heart', "doesn't", 'three', 'trigger', 'next']} mark={(x) => (x > flags && x < next ? '#EDB39A' : C.olive)} />
      <When from={R - 0.2}>
        <Stage><Device dy={(1 - go(t, R - 0.12, 0.75)) * 1500} dark={t > quiet + 0.2 && t < card + 0.2} time={t > quiet && t < card ? '' : '17:40'}
          shots={[wide(0, 1.9), zoomed(at('stress') + 0.1, 330, 2.42, 200, 1.1), zoomed(tap, py + 26, 3.2, px - 40, 0.8), zoomed(at('meeting') + 0.1, 690, 2.55, undefined, 0.8), wide(quiet + 0.35, 2.02, 0.6), zoomed(after + 0.5, 230, 2.3), zoomed(card + 0.3, 240, 2.45), zoomed(at('heart') + 0.05, 190, 3.1, 290, 0.6), zoomed(walk + 0.45, 330, 2.5, 175, 0.7), zoomed(at('crisis') - 0.2, 520, 2.5, 190, 1), zoomed(flags + 0.4, 200, 2.7), zoomed(next + 0.5, 420, 2.6)]}
          over={<><Tap at={tap} x={px} y={py} /><Tap on="Very" at={ans} x={80} y={235} /></>}>
          <Pages list={[
            {at: 0, el: <><Home graph={{upTo: D.now - 86400 + 86400 * go(t, R + 0.1, 1.3, ease.inOut), ...(t > at('tap') ? {upTo: undefined, pick: t > tap ? TOP : null, pickK: go(t, tap, 0.25), lit: 'meetings' as const, k: pulse(tap + 0.1, 1.2)} : {}), side: up - down}} /></>},
            {at: quiet, how: 'fade', el: <LockNote day="Tuesday 1 December" time={clock} at={after} title="Client call looked stressful. Was it?" body="Your heart rate was well above your normal. Your answer helps me learn." />},
            {at: card, how: 'fade', el: <Scroll tab={2} badge={3}><Section text="Recent events" s={{marginBottom: 12}} /><div style={{display: 'flex', flexDirection: 'column', gap: 12}}>{[D.open[1], D.open[0], D.open[2]].map((o, i) => <CheckInCard key={o.title} {...o} press={i ? undefined : [0, Math.max(pressAt(t, ans), go(t, ans, 0.15))]} />)}</div></Scroll>},
            {at: walk, how: 'fade', el: <Home graph={{lit: 'active', k: go(t, walk + 0.3, 0.4)}} />},
            {at: flags, el: <Stress live={live} y={go(t, next, 0.7, ease.inOut) * 120} j={(i) => (i < 3 ? 1 : spring(t, at('ones') - 0.1 + (i - 3) * 0.28, 13, 0.66))} />},
          ]} />
        </Device></Stage>
      </When>
    </>
  );
};

export const A: Record<string, Def> = {
  '01': {Scene: Christmas, bg: C.night, from: [520, 1100], sfx: ({at, R, beat}) => [...[0, 1, 2].flatMap((k): [number, string, number][] => [[0.12 + k * beat * 2, 'pop', 0.22], [0.45 + k * beat * 2, 'paper', 0.12]]), [R - 0.25, 'whoosh', 0.28], ...[0, 1, 2].map((i): [number, string, number] => [R + 0.2 + i * 0.55, 'thud', 0.4]), [at('extra'), 'nope', 0.35], [at('move') - 0.75, 'whooshbig', 0.24], [at('shift') + 0.18, 'tap', 0.55], [at('after') + 0.1, 'tap', 0.55], [at('recover') - 0.1, 'pop', 0.45], [at('recover'), 'chime', 0.24], [at('finds') - 0.05, 'ding', 0.36], [at('tap') + 0.12, 'tap', 0.6], [at('time') - 0.3, 'pop', 0.4], [at('time') - 0.2, 'chime', 0.3]]},
  '02': {Scene: Review, bg: C.olive, from: [520, 1100], sfx: ({at, R}) => [[0.72, 'nope', 0.22], [1.5, 'nope', 0.26], [2.3, 'nope', 0.3], [R - 0.28, 'whoosh', 0.3], [at('can') - 0.08, 'ding', 0.35], [at('no') + 0.02, 'tick', 0.28], [at('context'), 'thud', 0.45], [at('agenda'), 'thud', 0.55], [at('cancel') - 0.65, 'whooshbig', 0.28], [at('week') + 0.12, 'tap', 0.55], [at('evening') - 0.05, 'ding', 0.36], [at('heads-up', 0, 1) + 0.18, 'tap', 0.55], [at('prepare') - 0.12, 'pop', 0.45], [at('recover') - 0.12, 'pop', 0.45], [at('recover'), 'chime', 0.24]]},
  '03': {Scene: Meet, from: [520, 1100], sfx: ({at, R}) => [[0.05, 'heart', 0.5], [0.6, 'heart', 0.5], [1.15, 'heart', 0.5], [at('your', 1) - 0.12, 'whoosh', 0.3], [R - 0.2, 'whooshbig', 0.32], [at('sleep') - 0.05, 'shimmer', 0.16], [at('meetings') - 0.05, 'pop', 0.34], [at('peak') + 0.05, 'tap', 0.55], [at('meeting') - 0.05, 'ding', 0.38], [at('asks') + 0.58, 'tap', 0.45], [at('feel', 0, 1) + 0.12, 'tap', 0.55], [at('feel', 0, 1) + 0.2, 'chime', 0.2], [at('give') - 0.25, 'whoosh', 0.2], ...[0, 1, 2, 3].map((i): [number, string, number] => [at('give') + i * 0.12, 'tick', 0.3]), [at('offers') - 0.35, 'tap', 0.4], [at('offers') - 0.15, 'whoosh', 0.2], [at('time') - 0.25, 'pop', 0.4], [at('once') + 0.14, 'tap', 0.6], [at('moves') - 0.05, 'pop', 0.42], [at('moves') + 0.05, 'chime', 0.3], [at('people') - 0.35, 'whooshbig', 0.2], [at('this', 1) - 0.05, 'tap', 0.55], [at('this', 1), 'shimmer', 0.16], [at('pattern') - 0.1, 'heart', 0.5], [at('while') - 0.1, 'heart', 0.45]]},
  '04': {Scene: Which, from: [520, 1100], sfx: ({at, R}) => [[at('which') - 0.06, 'pop', 0.4], [at('which') + 0.02, 'pop', 0.38], [at('which') + 0.1, 'pop', 0.36], [R - 0.2, 'whoosh', 0.3], [at('stress') - 0.1, 'heart', 0.4], [at('tap') + 0.2, 'tap', 0.55], [at('tap') + 0.3, 'pop', 0.3], ...Array.from({length: 9}, (_, i): [number, string, number] => [at('never') - 0.3 + i * 0.2, 'tick', 0.16]), [at('right') - 0.05, 'ding', 0.4], [at('answer') + 0.2, 'tap', 0.55], [at('heart') + 0.02, 'heart', 0.5], [at('fast') - 0.3, 'whoosh', 0.2], [at("doesn't"), 'switch', 0.35], [at('three') - 0.2, 'tick', 0.4], [at('flags') - 0.02, 'tick', 0.45], [at('calls') - 0.05, 'thud', 0.45], [at('ones'), 'pop', 0.4], [at('ones') + 0.28, 'pop', 0.4], [at('coming') + 0.1, 'chime', 0.22]]},
};
