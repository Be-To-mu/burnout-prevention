import React from 'react';
import type {Def} from '../def';
import {C, Fill, SANS, DISPLAY, Say, When, clamp, ease, go, lerp, mix, spring, useVid} from '../lib';
import {AppIcon, D, DayPage, Device, Home, Lock, Note, Springboard, Tap, homePoint, pressAt} from '../app';
import {Caps, Stage, tint, wide} from '../film';
import {AiMail, AllOn, CalendarWall, Cv, Ev, FreeMonths, NightDesk, NoTime, Payslip, PhotoCard, Promoted, Stories, Train} from '../props';
import {Pages, Stress, THU, TOP, zoomed} from './a';

/** A story scene shrunk into a card. */
const Tile: React.FC<React.PropsWithChildren<{k: number; x: number; y: number; w: number; h: number; z: number; ox?: number; oy: number; bg: string; label?: string; off?: number; r?: number}>> = ({k, x, y, w, h, z, ox = 540, oy, bg, label, off = 0, r = 0, children}) => (
  <div style={{position: 'absolute', left: x, top: y, width: w, height: h, borderRadius: 44, overflow: 'hidden', background: bg, opacity: clamp(k * 2), transform: `translateY(${(1 - k) * 260 + off * 60}px) scale(${1 - off * 0.05}) rotate(${r * k}deg)`, boxShadow: `0 ${30 * (1 - off)}px 70px rgba(20,24,14,.28)`, filter: off ? `grayscale(${off}) opacity(${1 - off * 0.55})` : undefined}}>
    <div style={{position: 'absolute', left: w / 2 - ox * z, top: (h - (label ? 96 : 0)) / 2 - oy * z, width: 1080, height: 1920, transform: `scale(${z})`, transformOrigin: '0 0'}}>{children}</div>
    {label && <div style={{position: 'absolute', left: 0, right: 0, bottom: 0, height: 96, background: C.card, color: C.ink, display: 'grid', placeItems: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 44, letterSpacing: '-0.025em', whiteSpace: 'nowrap'}}>{label}</div>}
  </div>
);

// ---------- 09 What people wrote ----------
const Wrote: React.FC = () => {
  const {t, at, R} = useVid();
  const doc = at('no') - 0.4, good = at('being') - 0.4, boss = at('manager') - 0.5, ride = at('minutes') - 0.75, cant = at('doula') - 0.45, show = at('it') - 0.4, day = at('and') - 0.35, which = at('which') - 0.45;
  const prep = spring(t, at('protect') - 0.05, 13, 0.66), rec = spring(t, at('time', 2) - 0.1, 13, 0.66), n = Math.round(1450 * go(t, 0.1, at('burnout') - 0.05, ease.soft)), dark = (x: number) => x < doc || (x > ride && x < cant) || x > which;
  const pick = Math.floor((t - which - 0.7) / 0.24) % 4, lit = (i: number) => (t > which + 0.65 && pick === i ? 1 : 0);
  return (
    <>
      <Fill s={{background: tint(t, [[0, C.mossDeep], [doc, C.platinum], [good, C.pale], [boss, '#DFE3EA'], [ride, '#262B22'], [cant, C.platinum], [day, '#DDE4CB'], [which, C.mossDeep]], mix)}} />
      <When to={R + 0.2}><Stories t={t} out={go(t, R - 0.35, 0.4, ease.in)} /></When>
      <Say lines={[0, 1]} whole hi={['1,450', 'drained']} mark="#5F7A3F" color={C.platinum} dim={0.42} out={R - 0.3} />
      <When to={R}><div style={{position: 'absolute', left: 80, top: 1330, padding: '20px 46px 26px', borderRadius: 60, background: C.platinum, color: C.ink, fontFamily: DISPLAY, fontWeight: 540, fontSize: 150, letterSpacing: '-0.022em', lineHeight: 1, fontVariantNumeric: 'tabular-nums', boxShadow: '0 30px 70px rgba(10,14,6,.4)', opacity: 1 - go(t, R - 0.35, 0.25)}}>{n.toLocaleString('en-GB')}<span style={{fontFamily: SANS, fontWeight: 600, fontSize: 46, letterSpacing: '-0.02em', marginLeft: 24}}>stories read</span></div></When>
      <Caps hi={['eat', 'pee', 'doctor', 'on', 'ai', 'harder', '75', 'five', "can't", 'drains', 'protect', 'which']} color={(x) => (dark(x) ? C.platinum : C.ink)} mark={(x) => (dark(x) ? '#5F7A3F' : x > boss && x < ride ? '#BCC6DD' : x > day ? C.olive : '#EDB39A')} />
      <When from={doc - 0.05} to={good + 0.35}><Fill s={{opacity: go(t, doc, 0.3)}}><NoTime t={t - doc} out={go(t, good, 0.3)} /></Fill></When>
      <When from={good} to={boss + 0.35}><AllOn t={t - good} on={at('on') - good - 0.05} out={go(t, boss, 0.3)} /></When>
      <When from={boss} to={ride + 0.35}><AiMail t={t - boss} out={go(t, ride, 0.3)} /></When>
      <When from={ride - 0.05} to={cant + 0.35}><Train t={t - ride} eve={go(t, ride + 0.4, 3, ease.lin)} o={go(t, ride, 0.35) * (1 - go(t, cant, 0.3))} /></When>
      <When from={cant} to={show + 0.4}><Fill s={{opacity: 1 - go(t, show, 0.3)}}>
        <Tile k={spring(t, cant + 0.12, 14, 0.75)} x={80} y={680} w={440} h={640} z={0.5} oy={1180} bg="#262B22" label="Commute" r={-2} off={go(t, at('commute') + 0.1, 0.4)}><Train t={t - ride} eve={0.6} o={1} /></Tile>
        <Tile k={spring(t, cant + 0.24, 14, 0.75)} x={560} y={720} w={440} h={640} z={0.46} oy={1130} bg="#DFE3EA" label="Manager" r={2} off={go(t, at('manager', 1) + 0.1, 0.4)}><AiMail t={2.1} out={0} /></Tile>
      </Fill></When>
      <When from={show} to={which + 0.45}>
        <Stage o={1 - go(t, which, 0.3)}><Device dy={(1 - go(t, show, 0.65)) * 1500} shots={[wide(0), zoomed(at('drains') + 0.15, 215, 2.6), wide(day + 0.35, 2.1, 0.45), zoomed(at('time', 2) + 0.1, 330, 2.5, undefined, 0.8)]}>
          <Pages list={[{at: 0, el: <Stress k={(i) => spring(t, show + 0.3 + i * 0.16, 14, 0.7)} badge={3} />}, {at: day, el: <DayPage day="Thursday 3 Dec" rows={THU} hot="Client call" show={(i) => (THU[i].title.startsWith('Prep') ? prep : THU[i].title.startsWith('Recover') ? rec : 1)} />}]} /></Device></Stage>
      </When>
      <When from={which}>
        {[[<NoTime key="a" t={t - which} out={0} />, 'No break', C.platinum, 1000, 0.42], [<AllOn key="b" t={2 + t - which} on={0} out={0} />, 'Always on', C.pale, 1100, 0.42], [<AiMail key="c" t={2.1 + (t - which) * 0.3} out={0} />, 'Work harder', '#DFE3EA', 1120, 0.42], [<Train key="d" t={t - which + 2} eve={0.7} o={1} />, 'The commute', '#262B22', 1200, 0.46]].map(([el, l, bg, oy, z], i) => <div key={i} style={{transform: `scale(${1 + 0.035 * lit(i)})`, transformOrigin: `${i % 2 ? 775 : 305}px ${i < 2 ? 750 : 1250}px`}}><Tile k={spring(t, which + 0.05 + i * 0.09, 14, 0.7)} x={80 + (i % 2) * 470} y={500 + Math.floor(i / 2) * 500} w={450} h={476} z={z as number} oy={oy as number} bg={bg as string} label={l as string}>{el}</Tile></div>)}
      </When>
    </>
  );
};

// ---------- 10 On paper ----------
const Paper: React.FC = () => {
  const {t, at, R} = useVid();
  const cut = at('now') - 0.25, cv = R - 0.2, night = at('i') - 0.45, many = at('people') - 0.35, quit = at('so') - 0.4, swipe = at('quit') + 0.05, stay = at('doula') - 0.35, graph = at('it', 0) - 0.45, day = at('and') - 0.4;
  const links = go(t, at('links') - 0.05, 0.3), prep = spring(t, at('protects') - 0.05, 13, 0.66), rec = spring(t, at('around') - 0.05, 13, 0.66), [px, py] = homePoint(TOP), dark = (x: number) => x > night && x < stay;
  const typed = 'I can’t afford to stop working. But I probably should.', q1 = clamp((t - at('i') + 0.05) / (at('working') + 0.4 - at('i'))), q2 = clamp((t - at('but') + 0.05) / (at('should') + 0.35 - at('but'))), shown = typed.slice(0, Math.round(31 * q1 + 23 * q2));
  return (
    <>
      <Fill s={{background: tint(t, [[0, C.olive], [cut, '#F2DED2'], [cv, C.platinum], [night, '#12151C'], [many, '#1B1F16'], [stay, C.platinum]], mix, 0.35)}} />
      <When to={cut + 0.4}><Fill s={{opacity: 1 - go(t, cut, 0.3)}}><Promoted t={t} pop={0.55} /></Fill></When>
      <When from={cut} to={cv + 0.35}><Fill s={{opacity: go(t, cut + 0.05, 0.25) * (1 - go(t, cv, 0.25))}}><Payslip t={t} less={at('less') - 0.1} stress={at('20x') - 0.15} /></Fill></When>
      <Say lines={[0, 1]} whole hi={['promoted', 'less', '20x']} mark={t < cut ? C.platinum : '#EDB39A'} out={R - 0.3} size={92} />
      <Caps skip={[3, 4]} hi={["doesn't", 'writing', 'quit', 'stay', 'links', 'protects', "can't"]} color={(x) => (dark(x) ? C.platinum : C.ink)} mark={(x) => (dark(x) ? '#8E3B2E' : x < night ? '#EDB39A' : C.olive)} />
      <When from={cv} to={night + 0.4}><Cv t={t - cv} slashAt={at('cv') - cv - 0.15} out={go(t, night, 0.4, ease.in)} /></When>
      <When from={night} to={many + 0.4}><Fill s={{opacity: go(t, night + 0.1, 0.3) * (1 - go(t, many, 0.3))}}><NightDesk t={t - night} />
        <div style={{position: 'absolute', left: 80, top: 236, width: 920, fontFamily: DISPLAY, fontWeight: 540, fontSize: 104, letterSpacing: '-0.022em', lineHeight: 1.06, color: C.platinum}}>“{shown}{q2 >= 1 ? '”' : <span style={{opacity: Math.sin(t * 9) > 0 ? 0.9 : 0.15}}>|</span>}</div></Fill></When>
      <When from={many} to={quit + 0.4}><Fill s={{opacity: 1 - go(t, quit, 0.3)}}>
        {[[90, 520, 1], [330, 730, 0.8], [120, 940, 0.62], [380, 1130, 0.46], [90, 1310, 0.32]].map(([x, y, o], i) => { const k = spring(t, many + 0.12 + i * 0.17, 14, 0.62); return <div key={i} style={{position: 'absolute', left: x, top: y - 20, width: 620, padding: '34px 44px 42px', borderRadius: i % 2 ? '52px 52px 16px 52px' : '52px 52px 52px 16px', background: i % 2 ? '#5C6450' : '#363B2E', color: C.platinum, fontFamily: DISPLAY, fontWeight: 540, fontSize: 60, letterSpacing: '-0.022em', lineHeight: 1.02, opacity: clamp(k * 2) * o, transform: `scale(${k})`, transformOrigin: i % 2 ? '100% 100%' : '0% 100%', boxSizing: 'border-box', whiteSpace: 'nowrap'}}>I can’t afford to stop.</div>; })}
      </Fill></When>
      <When from={quit}>
        <Stage><Device dy={(1 - go(t, quit, 0.65)) * 1500} dark={t < graph + 0.2} time={t < graph ? '19:24' : '17:40'} shots={[wide(0), zoomed(at('app') + 0.1, 300, 2.4), wide(swipe + 0.5, 2.1, 0.5), zoomed(at('stay') + 0.1, 310, 2.4), wide(graph + 0.35, 1.95, 0.5), zoomed(at('stress', 1) + 0.1, 330, 2.42, 215, 0.8), wide(day + 0.4, 2.1, 0.5), zoomed(at('meetings') + 0.1, 330, 2.5)]}
          over={<><Tap at={swipe} x={250} y={270} drag={[150, 0, 0.3]} from={[-40, 150]} /><Tap at={at('calendar') - 0.1} x={px} y={py} from={[-60, 120]} /></>}>
          <Pages list={[
            {at: 0, el: <Lock day="Sunday 29 November" time="19:24">
              {[{a: quit + 0.55, z: swipe, n: <Note title="Life coach app" body="Have you tried quitting?" icon={<div style={{width: 38, height: 38, borderRadius: 10, background: '#8D93A3', color: '#fff', display: 'grid', placeItems: 'center', fontSize: 23, fontWeight: 700}}>?</div>} />}, {a: at('people', 1) - 0.1, z: 1e9, n: <Note title="Time to recover" body={'Book Walk Mon 30 Nov 17:45–18:15? · Work'} />}].map(({a, z, n: el}, i) => { const k = spring(t, a, 13, 0.72); return <div key={i} style={{position: 'absolute', left: 16, top: 232, opacity: clamp(k * 2) * (1 - go(t, z + 0.18, 0.2)), transform: `translate(${go(t, z, 0.32, ease.in) * 420}px, ${(1 - k) * 40}px) scale(${lerp(0.9, 1, k)})`}}>{el}</div>; })}</Lock>},
            {at: graph, how: 'fade', el: <Home graph={{upTo: D.now - 86400 + 86400 * go(t, graph + 0.1, 1.1, ease.inOut), ...(t > at('links') ? {upTo: undefined} : {}), lit: 'meetings', k: links, pick: t > at('calendar') - 0.1 ? TOP : null, pickK: go(t, at('calendar') - 0.1, 0.25)}} />},
            {at: day, el: <DayPage day="Thursday 3 Dec" rows={THU} hot="Client call" show={(i) => (THU[i].title.startsWith('Prep') ? prep : THU[i].title.startsWith('Recover') ? rec : 1)} />},
          ]} />
        </Device></Stage>
      </When>
    </>
  );
};

// ---------- 11 Early access ----------
const DAY = [['Standup', 26, 86], ['Client call', 124, 128], ['1:1', 264, 74], ['Pitch', 350, 110], ['Sync', 472, 72], ['Budget', 556, 104]] as const;
const Early: React.FC = () => {
  const {t, at, R} = useVid();
  const lunch = at('anyone') - 0.35, app = at('doula') - 0.4, icon = at('iphone') + 0.15, read = at('it', 0) - 0.3, tap = at('behind') + 0.05, day = at('and') - 0.35, early = at("it's") - 0.4, free = at('early', 1) - 0.35, [px, py] = homePoint(TOP);
  const prep = spring(t, at('protects') - 0.05, 13, 0.66), rec = spring(t, at('around') - 0.05, 13, 0.66), open = go(t, icon + 0.08, 0.42, ease.inOut), meet = go(t, at('meetings', 1) - 0.1, 0.25) * (1 - go(t, day, 0.2));
  return (
    <>
      <Fill s={{background: tint(t, [[0, C.pale], [R, '#F2DED2'], [lunch, C.platinum], [app, C.pale], [read, C.platinum], [early, '#DDE4CB']], mix)}} />
      <When to={R + 0.3}><Fill s={{maskImage: 'linear-gradient(transparent 560px, #000 700px)'}}><CalendarWall t={t} dive={go(t, R - 0.42, 0.42, ease.in)} /></Fill></When>
      <Say lines={[0]} whole hi={['too', 'many']} out={R - 0.25} size={99} />
      <Caps hi={['managers', 'consultants', 'founders', 'lunch', 'iphone', 'heart', 'behind', 'protects', 'early', 'three']} mark={(x) => (x < lunch ? '#EDB39A' : C.olive)} />
      <When from={R} to={lunch + 0.4}><Fill s={{opacity: 1 - go(t, lunch, 0.3)}}>
        {['Manager', 'Consultant', 'Founder'].map((n, i) => { const a = at(['managers', 'consultants', 'founders'][i]) - 0.12, k = spring(t, a, 14, 0.7); return <div key={n} style={{position: 'absolute', left: 56 + i * 330, top: 640 + (i % 2) * 44, width: 308, height: 800, borderRadius: 40, background: C.card, overflow: 'hidden', opacity: clamp(k * 2), transform: `translateY(${(1 - k) * 420}px) rotate(${(i - 1) * 2 * k}deg)`, boxShadow: '0 34px 70px rgba(122,46,28,.16)'}}><div style={{height: 96, background: C.moss, color: C.platinum, display: 'grid', placeItems: 'center', fontFamily: DISPLAY, fontWeight: 540, fontSize: 50, letterSpacing: '-0.022em'}}>{n}</div>{DAY.map(([title, y, h], j) => { const q = spring(t, a + 0.12 + j * 0.05, 15, 0.6); return <Ev key={j} x={20} y={96 + y} w={268} h={h} r={20} size={36} title={DAY[(j + i * 2) % 6][0]} kind={(j + i) % 3 === 1 ? 'hot' : 'plain'} s={{opacity: clamp(q * 2), transform: `scale(${lerp(0.7, 1, q)})`}} />; })}</div>; })}
      </Fill></When>
      <When from={lunch} to={app + 0.4}><Fill s={{opacity: 1 - go(t, app, 0.3)}}>
        <PhotoCard k={spring(t, lunch + 0.05, 14, 0.75)} x={150} y={600} w={780} h={820} r={-1.5} photo="lunch" name="Lunch" result="planned 12:30" />
        <div style={{position: 'absolute', left: 560, top: 540, padding: '18px 40px 22px', borderRadius: 60, background: C.stress, color: '#fff', fontFamily: SANS, fontWeight: 600, fontSize: 66, letterSpacing: '-0.03em', fontVariantNumeric: 'tabular-nums', transform: `rotate(4deg) scale(${spring(t, lunch + 0.35, 14, 0.6)})`}}>now {(() => { const m = Math.round(lerp(750, 940, go(t, lunch + 0.35, 1.1, ease.inOut))); return `${Math.floor(m / 60)}:${String(m % 60).padStart(2, '0')}`; })()}</div>
      </Fill></When>
      <When from={app} to={early + 0.45}>
        <Stage o={1 - go(t, early, 0.35)}><Device dy={(1 - go(t, app, 0.65)) * 1500} dark={open < 0.5} shots={[wide(0), zoomed(icon - 0.05, 300, 2.5, 180, 0.7), wide(icon + 0.7, 1.95, 0.6), zoomed(at('heart') + 0.1, 330, 2.42, undefined, 0.8), zoomed(tap - 0.05, py + 40, 3.0, px - 40, 0.7), wide(day + 0.4, 2.1, 0.5), zoomed(at('around') + 0.2, 330, 2.5, undefined, 0.7)]} over={<><Tap at={icon} x={155} y={225} /><Tap at={tap} x={px} y={py} /></>}>
          <Pages list={[
            {at: 0, el: <><Springboard press={pressAt(t, icon)} open={open} />{open > 0 && <div style={{position: 'absolute', left: lerp(122, 0, open), top: lerp(192, 0, open), width: lerp(66, 402, open), height: lerp(66, 874, open), borderRadius: lerp(17, 55, open), overflow: 'hidden', background: C.platinum, opacity: clamp(open * 5)}}><div style={{width: 402, height: 874, position: 'relative', transform: `scale(${lerp(66 / 402, 1, open)})`, transformOrigin: '0 0'}}><Home graph={{upTo: D.now - 86400 + 86400 * go(t, icon + 0.4, 1.6, ease.inOut), lit: 'meetings', k: meet, ...(t > tap ? {pick: TOP, pickK: go(t, tap, 0.25)} : {})}} /></div></div>}</>},
            {at: day, el: <DayPage day="Thursday 3 Dec" rows={THU} hot="Client call" show={(i) => (THU[i].title.startsWith('Prep') ? prep : THU[i].title.startsWith('Recover') ? rec : 1)} />},
          ]} />
        </Device></Stage>
      </When>
      <When from={early} to={free + 0.4}><Fill s={{opacity: 1 - go(t, free, 0.3)}}><div style={{position: 'absolute', left: 300, top: 760, transform: `scale(${spring(t, early + 0.05, 13, 0.6)})`}}><AppIcon size={480} /></div><div style={{position: 'absolute', left: 0, right: 0, top: 1310, textAlign: 'center', opacity: go(t, at('early') - 0.1, 0.25)}}><span style={{display: 'inline-block', padding: '20px 52px 26px', borderRadius: 70, background: C.moss, color: C.platinum, fontFamily: SANS, fontWeight: 600, fontSize: 60, letterSpacing: '-0.025em', transform: `scale(${spring(t, at('early') - 0.08, 14, 0.55)})`}}>Early access</span></div></Fill></When>
      <When from={free}><FreeMonths t={t - free} fill={0.45} stamp={at('free') - free - 0.1} /></When>
    </>
  );
};

type S = [number, string, number][];
export const CC: Record<string, Def> = {
  '09': {Scene: Wrote, bg: C.mossDeep, from: [520, 1100], sfx: ({at, R}): S => [...Array.from({length: 12}, (_, i) => [0.1 + i * 0.12, 'tick', 0.16] as S[0]), [R - 0.3, 'whooshbig', 0.24], ...Array.from({length: 8}, (_, i) => [at('no') - 0.2 + i * 0.3, 'tick', 0.26] as S[0]), [at('being') - 0.35, 'whoosh', 0.18], ...[0, 1, 2, 3, 4, 5].map((i) => [at('on') - 0.05 + i * 0.05, 'switch', 0.3] as S[0]), [at('on') + 0.35, 'buzz', 0.2], ...Array.from({length: 14}, (_, i) => [at('manager') - 0.4 + i * 0.13, 'key', 0.18] as S[0]), [at('minutes') - 0.75, 'whooshbig', 0.24], [at('commute') + 0.1, 'thud', 0.3], [at('manager', 1) + 0.1, 'thud', 0.3], [at('it') - 0.4, 'whooshbig', 0.2], ...[0, 1, 2, 3].map((i) => [at('it') - 0.1 + i * 0.16, 'tick', 0.32] as S[0]), [at('protect'), 'pop', 0.45], [at('time', 2) - 0.06, 'pop', 0.45], [at('time', 2) + 0.05, 'chime', 0.22], ...[0, 1, 2, 3].map((i) => [at('which') - 0.35 + i * 0.09, 'pop', 0.3] as S[0])]},
  '10': {Scene: Paper, bg: C.olive, from: [520, 1100], sfx: ({at, R}): S => [[0.55, 'shimmer', 0.3], [0.55, 'pop', 0.4], [at('now') - 0.25, 'whoosh', 0.26], [at('less'), 'nope', 0.3], [at('20x') - 0.1, 'riser', 0.3], [at('20x') + 0.7, 'slam', 0.3], [R - 0.2, 'paper', 0.3], [at('cv') - 0.1, 'heart', 0.5], ...Array.from({length: 11}, (_, i) => [at('i') - 0.02 + i * 0.13, 'key', 0.24] as S[0]), ...Array.from({length: 8}, (_, i) => [at('but') + i * 0.13, 'key', 0.24] as S[0]), ...[0, 1, 2, 3, 4].map((i) => [at('people') - 0.2 + i * 0.17, 'pop', 0.32] as S[0]), [at('so') + 0.2, 'ding', 0.24], [at('quit') + 0.08, 'whoosh', 0.36], [at('people', 1) - 0.05, 'ding', 0.36], [at('links') - 0.05, 'pop', 0.34], [at('calendar') - 0.1, 'tap', 0.5], [at('protects'), 'pop', 0.45], [at('around'), 'pop', 0.45], [at('around') + 0.1, 'chime', 0.22]]},
  '11': {Scene: Early, bg: C.pale, from: [520, 1100], sfx: ({at, R}): S => [...[0.1, 0.62, 1.14, 1.6].map((a) => [a, 'whoosh', 0.16] as S[0]), [2.02, 'ding', 0.26], [R - 0.25, 'whooshbig', 0.3], ...['managers', 'consultants', 'founders'].map((w) => [at(w) - 0.08, 'thud', 0.34] as S[0]), [at('anyone') - 0.3, 'pop', 0.36], [at('forgot'), 'nope', 0.24], [at('doula') - 0.4, 'whooshbig', 0.2], [at('iphone') + 0.15, 'tap', 0.6], [at('iphone') + 0.25, 'whoosh', 0.24], [at('heart') - 0.1, 'heart', 0.5], [at('meetings', 1) - 0.05, 'pop', 0.34], [at('behind') + 0.05, 'tap', 0.5], [at('protects'), 'pop', 0.45], [at('around'), 'pop', 0.45], [at("it's") - 0.3, 'pop', 0.4], [at('early') - 0.05, 'shimmer', 0.2], ...[0, 1, 2].map((i) => [at('early', 1) - 0.3 + i * 0.13, 'paper', 0.26] as S[0]), ...[0, 1, 2].map((i) => [at('free') - 0.02 + i * 0.09, 'thud', 0.4] as S[0]), [at('free') + 0.3, 'chime', 0.28]]},
};
