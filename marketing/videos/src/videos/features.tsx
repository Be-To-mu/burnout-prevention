import React from 'react';
import {BellOff, CalendarDays, Film, Footprints, Lock, Mic, Presentation, User} from 'lucide-react';
import type {Def} from '../def';
import {Abs, C, Fill, SANS, SERIF, Say, When, clamp, ease, go, lerp, mix, rand, spring, useVid, wobble} from '../lib';
import {Btn, CheckIn, Ecg, Ev, HomeGraph, Hours, Notif, PH, PW, Phone, Photo, Tap, Title, pressAt} from '../ui';

const Pill: React.FC<React.PropsWithChildren<{bg?: string; ink?: string; s?: React.CSSProperties}>> = ({bg = C.pale, ink = C.moss, s, children}) => (
  <div style={{display: 'inline-flex', alignItems: 'center', gap: 16, height: 92, padding: '0 34px', borderRadius: 46, background: bg, color: ink, fontFamily: SANS, fontWeight: 600, fontSize: 44, letterSpacing: '-0.02em', whiteSpace: 'nowrap', ...s}}>{children}</div>
);

// ---------- 3.1 Not meetings. Which meetings. ----------
const MEET = ['Standup', 'Design sync', '1:1', 'Planning', 'Roadmap', 'Retro', 'Client call', 'Demo', 'Hiring', 'Budget', 'Pitch prep', 'All-hands', 'Kick-off', 'Review'];
const HOTS = [1, 6, 10];
const Which: React.FC = () => {
  const {t, R, at} = useVid();
  const w = at('which') - 0.08, pick = go(t, w, 0.35), gather = go(t, R - 0.2, 0.7, ease.inOut), share = at('share') - 0.12, join = spring(t, share, 13, 0.62), next = at('spots') - 0.15, up = go(t, next, 0.6, ease.inOut), flag = spring(t, at('next') + 0.05, 13, 0.6);
  const pos = (i: number) => { const col = i % 2, row = Math.floor(i / 2); return [80 + col * 450, 770 + row * 124] as const; };
  return (
    <>
      <Say lines={[0, 1]} whole hi={['which']} mark="#EDB39A" out={R - 0.28} size={128} />
      <When from={R - 0.1}><Say lines={[2, 3]} hi={['share', 'next']} size={96} /></When>
      {MEET.map((n, i) => {
        const h = HOTS.indexOf(i), [x, y] = pos(i), drift = Math.sin(t * 1.6 + i) * 5, k = spring(t, -1.2 + i * 0.03, 15, 0.7);
        if (h < 0) return t < R + 0.5 && <Ev key={n} x={x} y={y + drift} w={430} h={106} r={28} size={42} title={n} s={{opacity: lerp(k, 0.24, pick) * (1 - gather), transform: `scale(${1 - pick * 0.07})`}} />;
        const X = lerp(x, 80, gather), Y = lerp(y + drift, 800 + h * 166, gather);
        return (
          <Ev key={n} x={X} y={Y} w={lerp(430, 880, gather)} h={lerp(106, 148, gather)} r={lerp(28, 32, gather)} size={lerp(42, 50, gather)} title={n} kind={pick > 0.4 ? 'hot' : 'plain'} s={{transform: `scale(${1 + 0.06 * wobble(t, w + h * 0.07, 4, 6) + pick * 0.03 * (1 - gather)})`, boxShadow: `0 ${pick * 16}px ${pick * 34}px rgba(122,46,28,.16)`, opacity: 1 - go(t, at('coming') + 5, 1)}}>
            <div style={{position: 'absolute', right: 30, top: 29, display: 'flex', gap: 14, opacity: go(t, R + 0.25 + h * 0.08, 0.3)}}>
              {[<Presentation key="a" size={42} />, <Mic key="b" size={42} />, <CalendarDays key="c" size={42} />].slice(h, h + 1).map((ic, j) => <div key={j} style={{width: 90, height: 90, borderRadius: 45, background: '#FBE9E0', color: C.hotLine, display: 'grid', placeItems: 'center', opacity: 1 - go(t, share, 0.25) * 0.6}}>{ic}</div>)}
              <div style={{width: 90, height: 90, borderRadius: 45, background: mix('#FBE9E0', C.most, go(t, share, 0.2)), color: mix(C.hotLine, '#FFFFFF', go(t, share, 0.2)), display: 'grid', placeItems: 'center', transform: `scale(${1 + 0.22 * wobble(t, share, 4, 5)})`}}><User size={48} strokeWidth={2.400} /></div>
            </div>
          </Ev>
        );
      })}
      <When from={share - 0.05}>
        <svg width={1080} height={1920} style={{position: 'absolute', inset: 0}}><line x1={885} x2={885} y1={925} y2={925 + 198 * clamp(join)} stroke={C.most} strokeWidth={9} strokeDasharray="2 20" strokeLinecap="round" opacity={clamp(join * 2)} /></svg>
        <div style={{position: 'absolute', left: 80, top: 1300, width: 880, height: 136, borderRadius: 32, background: C.card, border: `2px solid ${C.line}`, boxSizing: 'border-box', transform: `scale(${clamp(join, 0, 1.1)})`, transformOrigin: '92% 0%', display: 'flex', alignItems: 'center', gap: 24, padding: '0 34px', fontFamily: SANS, color: C.ink}}>
          <User size={50} color={C.most} strokeWidth={2.400} /><div style={{fontSize: 54, fontWeight: 600, letterSpacing: '-0.02em'}}>Jan</div>
          <div style={{marginLeft: 'auto', background: C.stress, color: C.card, fontWeight: 600, fontSize: 38, borderRadius: 40, padding: '10px 28px'}}>Trigger</div>
        </div>
      </When>
      <When from={next}>
        <Ev x={80} y={lerp(1960, 1466, up)} w={880} h={160} r={32} size={50} kind={flag > 0.3 ? 'calm' : 'plain'} title="Vendor pitch" sub="Thu 14:00" s={{boxShadow: '0 -20px 60px rgba(249,248,242,.9), 0 24px 60px rgba(34,37,28,.2)', transform: `scale(${1 + 0.05 * wobble(t, at('next') + 0.05, 4, 5)})`}}>
          <Pill bg={C.moss} ink={C.platinum} s={{position: 'absolute', right: 30, top: 38, height: 84, fontSize: 38, transform: `scale(${flag})`}}><CalendarDays size={38} />coming up</Pill>
        </Ev>
      </When>
    </>
  );
};

// ---------- 3.2 After, never during ----------
const After: React.FC = () => {
  const {t, R, at} = useVid();
  const end = at('never') - 0.02, p = clamp(t / end) * 0.8 + 0.2, over = go(t, end, 0.3), ding = spring(t, end + 0.12, 14, 0.66), sheet = go(t, R - 0.1, 0.65), tap = at('feel', 0, 1) + 0.2, picked = spring(t, tap + 0.03, 18, 0.55);
  const mm = Math.round(p * 60), clock = p >= 1 ? '15:02' : `14:${String(Math.min(59, mm)).padStart(2, '0')}`;
  const s3 = at('your') - 0.3, split = go(t, s3, 0.55, ease.inOut), a = spring(t, at('answer') - 0.12, 13, 0.64), plus = spring(t, at('plus') - 0.06, 16, 0.5), b = spring(t, at('heart') - 0.12, 13, 0.64);
  return (
    <>
      <Fill s={{background: mix('#DDE4CB', C.platinum, go(t, R - 0.2, 0.6))}} />
      <Say lines={[0, 1]} whole hi={['after', 'never']} mark={C.platinum} out={R - 0.28} size={124} />
      <When from={R - 0.1} to={s3 + 0.4}><Say lines={[2]} hi={['one', 'tap']} out={s3 - 0.02} /></When>
      <When from={s3 + 0.2}><Say lines={[3]} hi={['answer', 'heart', 'rate']} size={124} /></When>
      <When to={s3 + 0.7}>
        <Fill s={{transform: `translateY(${split * 1300}px)`}}>
          <Phone x={148} y={lerp(960, 760, go(t, R - 0.25, 0.7, ease.inOut))} z={1.94} dark bar={false} bg="#28321E"
            overlay={<Tap at={tap} x={180} y={468} from={[120, 170]} size={50} />}>
            <div style={{position: 'absolute', inset: 0, background: 'linear-gradient(170deg,#4A5A36,#28321E 55%,#1B2215)'}} />
            <div style={{position: 'absolute', left: 0, right: 0, top: 74, textAlign: 'center', color: '#F3F4E8'}}>
              <div style={{fontSize: 19, fontWeight: 600, opacity: 0.85}}>Tuesday 24 November</div>
              <div style={{fontSize: 96, fontWeight: 600, letterSpacing: '-0.04em', lineHeight: 1.05, fontVariantNumeric: 'tabular-nums'}}>{clock}</div>
            </div>
            <div style={{position: 'absolute', left: 0, right: 0, top: 262, display: 'grid', placeItems: 'center', color: '#C9D2B6', opacity: 1 - over}}><BellOff size={40} strokeWidth={1.700} /></div>
            <div style={{position: 'absolute', left: 14, right: 14, top: 244, transform: `translateY(${(1 - ding) * -40}px) scale(${lerp(0.86, 1, ding)})`, opacity: clamp(ding * 1.600)}}><Notif title="Client call looked stressful. Was it?" body="Your heart rate was well above your normal." when="" /></div>
            <div style={{position: 'absolute', left: 0, right: 0, top: 236 + (1 - sheet) * 660, bottom: 0, background: C.platinum, borderRadius: '30px 30px 0 0', boxShadow: '0 -20px 50px rgba(0,0,0,.25)'}}><CheckIn title="Client call" pick={picked} pressed={pressAt(t, tap)} /></div>
          </Phone>
        </Fill>
      </When>
      <When to={R + 0.1}>
        <div style={{position: 'absolute', left: 80, top: 770, width: 880, height: 138, borderRadius: 36, background: mix(C.card, C.olive, over), overflow: 'hidden', transform: `translateY(${-go(t, R - 0.28, 0.35, ease.in) * 200}px) scale(${1 + 0.03 * wobble(t, end, 4, 6)})`, opacity: 1 - go(t, R - 0.28, 0.3), boxShadow: '0 18px 44px rgba(34,37,28,.12)'}}>
          <div style={{position: 'absolute', left: 0, top: 0, bottom: 0, width: `${p * 100}%`, background: mix(C.hot, C.olive, over)}} />
          <div style={{position: 'absolute', left: 0, bottom: 4, opacity: 0.5 * (1 - over), clipPath: `inset(0 ${(1 - p) * 100}% 0 0)`}}><Ecg w={880} h={130} t={t} bpm={116} color={C.hotLine} sw={6} /></div>
          <div style={{position: 'absolute', left: 40, top: 38, fontFamily: SANS, fontWeight: 600, fontSize: 50, letterSpacing: '-0.02em', color: mix(C.most, C.ink, over)}}>Client call</div>
          <svg width={70} height={70} viewBox="0 0 24 24" style={{position: 'absolute', right: 36, top: 34, transform: `scale(${spring(t, end, 16, 0.5)})`}}><circle cx={12} cy={12} r={11} fill={C.moss} /><path d="M7 12.500l3.300 3.300L17 9" stroke="#fff" strokeWidth={2.400} fill="none" strokeLinecap="round" strokeLinejoin="round" /></svg>
        </div>
      </When>
      <When from={s3}>
        <div style={{position: 'absolute', left: 80, top: 800, width: 880, height: 240, borderRadius: 48, background: C.olive, display: 'flex', alignItems: 'center', gap: 36, padding: '0 50px', boxSizing: 'border-box', fontFamily: SANS, fontWeight: 600, fontSize: 58, letterSpacing: '-0.025em', color: C.ink, transform: `translateX(${(1 - a) * -500}px)`, opacity: clamp(a * 2)}}>
          <svg width={96} height={96} viewBox="0 0 24 24"><circle cx={12} cy={12} r={11} fill={C.moss} /><path d="M7 12.500l3.300 3.300L17 9" stroke="#fff" strokeWidth={2.400} fill="none" strokeLinecap="round" strokeLinejoin="round" /></svg>A little stressed</div>
        <div style={{position: 'absolute', left: 470, top: 1064, width: 100, height: 100, transform: `scale(${plus}) rotate(${(1 - plus) * 120}deg)`}}><div style={{position: 'absolute', left: 42, top: 8, width: 16, height: 84, borderRadius: 8, background: C.moss}} /><div style={{position: 'absolute', left: 8, top: 42, width: 84, height: 16, borderRadius: 8, background: C.moss}} /></div>
        <div style={{position: 'absolute', left: 80, top: 1188, width: 880, height: 300, borderRadius: 48, background: C.hot, overflow: 'hidden', transform: `translateX(${(1 - b) * 500}px)`, opacity: clamp(b * 2), color: C.most, fontFamily: SANS}}>
          <div style={{position: 'absolute', left: 50, top: 40, fontWeight: 600, fontSize: 104, letterSpacing: '-0.04em'}}>118<span style={{fontSize: 48, letterSpacing: '-0.02em', marginLeft: 14}}>bpm</span></div>
          <div style={{position: 'absolute', left: 0, bottom: 14}}><Ecg w={880} h={150} t={t} bpm={118} color={C.hotLine} sw={9} /></div>
        </div>
      </When>
    </>
  );
};

// ---------- 3.3 What calms you ----------
const Trace: React.FC<{w: number; h: number; k: number; fall: number; color: string}> = ({w, h, k, fall, color}) => {
  const y = (x: number) => h * 0.2 + fall * h * 0.62 * ease.soft(clamp((x - 0.2) / 0.6)) + Math.sin(x * 34) * 5 + Math.sin(x * 71) * 4;
  const pts = Array.from({length: 90}, (_, i) => i / 89).filter((x) => x <= k).map((x) => `${x * w},${y(x)}`);
  return <svg width={w} height={h} style={{overflow: 'visible'}}><polyline points={pts.join(' ')} fill="none" stroke={color} strokeWidth={11} strokeLinecap="round" strokeLinejoin="round" />{pts.length > 0 && <circle cx={k * w} cy={y(k)} r={16} fill={color} />}</svg>;
};
const Calms: React.FC = () => {
  const {t, R, at} = useVid();
  const y2 = at('might') - 0.1, out = go(t, R - 0.3, 0.5, ease.inOut), walk = spring(t, at('walk', 1) - 0.12, 13, 0.64), movie = spring(t, at('movie') - 0.12, 13, 0.64), book = at('books') - 0.1, bk = go(t, book, 0.65, ease.inOut), land = spring(t, book + 0.6, 17, 0.5);
  const row = (k: number, y: number, name: string, photo: string, drop: string, who: string, n: number, dim: number, Ic: typeof Film) => (
    <div style={{position: 'absolute', left: 80, top: y, width: 880, height: 264, borderRadius: 48, background: C.card, border: `2px solid ${C.line}`, boxSizing: 'border-box', transform: `translateY(${(1 - k) * 260}px) scale(${lerp(0.92, 1, k)})`, opacity: clamp(k * 2) * dim, display: 'flex', alignItems: 'center', gap: 36, padding: 30, fontFamily: SANS, color: C.ink}}>
      <div style={{width: 204, height: 204, borderRadius: 34, overflow: 'hidden', flex: 'none'}}><Photo name={photo} /></div>
      <div><div style={{display: 'flex', alignItems: 'center', gap: 12, fontSize: 38, fontWeight: 600, color: C.muted}}><Ic size={36} />{who}</div>
        <div style={{fontSize: 62, fontWeight: 600, letterSpacing: '-0.03em', margin: '6px 0 8px'}}>{name}</div>
        <div style={{fontSize: 38, fontWeight: 600, color: C.calm, whiteSpace: 'nowrap'}}>{drop} heart rate · {n} sessions</div></div>
    </div>
  );
  return (
    <>
      <When to={R + 0.3}>
        <Fill s={{transform: `translateY(${-out * 1920}px)`, overflow: 'hidden'}}>
          <Fill s={{transform: `scale(${1.05 + t * 0.025})`}}><Photo name="walk" /></Fill>
          <Fill s={{background: 'linear-gradient(180deg,rgba(20,24,14,.9),rgba(20,24,14,.5) 42%,rgba(20,24,14,.72))'}} />
          <Say lines={[0, 1]} whole color={C.platinum} mark="#5C7340" hi={['walk']} out={R - 0.3} dim={0.55} size={122} />
          {[['coworker', 0.15, 1, C.olive, 870], ['you', y2, 0.04, '#F2A688', 1230]].map(([who, a, fall, c, y]) => (
            <Abs key={who as string} x={80} y={y as number} w={880} h={300} s={{opacity: who === 'you' ? go(t, (a as number) - 0.1, 0.3) : 1}}>
              <div style={{fontFamily: SANS, fontWeight: 600, fontSize: 50, letterSpacing: '-0.02em', color: '#fff', marginBottom: 22}}>{who === 'you' ? 'you' : <User size={64} strokeWidth={2.4} style={{display: 'block'}} />}</div>
              <Trace w={860} h={190} k={go(t, a as number, 1.200, ease.soft)} fall={fall as number} color={c as string} />
            </Abs>
          ))}
        </Fill>
      </When>
      <When from={R - 0.3}>
        <Fill s={{transform: `translateY(${(1 - out) * 1920}px)`}}>
          <Say lines={[2, 3]} hi={['calms', 'books']} size={106} />
          {row(walk, 800, 'Walk', 'walk', '−18%', 'Walker', 9, 1 - bk * 0.72, Footprints)}
          <div style={{position: 'absolute', inset: 0, transform: `translateY(${-bk * 0}px)`}}>{row(movie, 1092, 'Movie night', 'movie', '−14%', 'Movie lover', 6, 1, Film)}</div>
          <Ev x={80} y={1392} w={880} h={176} r={40} kind="calm" size={54} title="Movie night" sub="Fri 19:00–21:00" s={{transform: `translateY(${(1 - bk) * -230}px) scale(${lerp(0.82, 1, bk) + (land - 1) * 0.05 * clamp((t - book - 0.6) * 30)})`, opacity: clamp(bk * 3), boxShadow: `0 ${20 + (1 - bk) * 30}px 60px rgba(34,37,28,.2)`}}>
            <svg width={92} height={92} viewBox="0 0 24 24" style={{position: 'absolute', right: 40, top: 42, transform: `scale(${land})`}}><circle cx={12} cy={12} r={11} fill={C.moss} /><path d="M7 12.500l3.300 3.300L17 9" stroke="#fff" strokeWidth={2.400} fill="none" strokeLinecap="round" strokeLinejoin="round" /></svg>
          </Ev>
        </Fill>
      </When>
    </>
  );
};

// ---------- 3.5 Protect the edges ----------
const Edges: React.FC = () => {
  const {t, R, at} = useVid();
  const tap = at('move') + 0.12, zoomIn = go(t, R - 0.32, 0.6, ease.inOut), p = go(t, at('fifteen') - 0.05, at('prep') - at('fifteen') + 0.2, ease.soft), r = go(t, at('twenty') - 0.05, at('recovery') - at('twenty') + 0.3, ease.soft);
  const Y = 1090, H = 210, M = 12.5, prep = Math.round(p * 15), rec = Math.round(r * 20);
  const ticks = (n: number, k: number, up: boolean) => Array.from({length: n}, (_, i) => <div key={i} style={{position: 'absolute', right: 34, width: i % 5 === 4 ? 66 : 34, height: 5, borderRadius: 3, background: C.calm, opacity: (i + 1) / n <= k + 0.001 ? 0.6 : 0, ...(up ? {bottom: (i + 1) * M - 6} : {top: (i + 1) * M - 6})}} />);
  return (
    <>
      <Say lines={[0, 1]} whole hi={["can't", 'around']} out={R - 0.3} size={120} />
      <When from={R - 0.1}><Say lines={[2, 3]} hi={['prep', 'recovery']} size={106} /></When>
      <When to={R + 0.4}>
        <Fill s={{opacity: 1 - go(t, R - 0.2, 0.35), transform: `scale(${1 + zoomIn * 0.5})`, transformOrigin: '46% 52%'}}>
          <Abs x={110} y={790} w={860} s={{background: C.card, border: `2px solid ${C.line}`, borderRadius: 54, boxShadow: '0 40px 90px rgba(34,37,28,.16)'}}>
            <div style={{zoom: 2.35, padding: 21, fontFamily: SANS, color: C.ink}}>
              <Title size={29} s={{color: C.moss, marginBottom: 13}}>Protect your week</Title>
              <div style={{fontSize: 18, fontWeight: 600}}>Board review</div><div style={{fontSize: 16.500, color: C.muted, margin: '5px 0 18px'}}>Thu 14:00–15:00</div>
              <div style={{display: 'grid', gap: 10, justifyItems: 'start'}}><Btn label="Ask to move" /><Btn label="Can't move this" quiet press={pressAt(t, tap)} /><Btn label="Keep it" quiet /></div>
            </div>
          </Abs>
          <div style={{zoom: 2.35, position: 'absolute', inset: 0}}><Tap at={tap} x={150} y={542} from={[150, 130]} size={50} /></div>
        </Fill>
      </When>
      <When from={R - 0.32}>
        <Fill s={{opacity: go(t, R - 0.25, 0.4)}}>
          <Hours y={822} n={6} gap={150} />
          <Ev x={80} y={Y} w={880} h={H} r={36} kind="hot" size={60} title="Board review" sub="14:00–15:00" s={{transform: `scale(${lerp(0.8, 1, zoomIn)})`}}><Lock size={62} color={C.most} strokeWidth={2.400} style={{position: 'absolute', right: 44, top: 44}} /></Ev>
          <div style={{position: 'absolute', left: 80, top: Y - 12 - 15 * M * p, width: 880, height: 15 * M * p, background: C.olive, borderRadius: 36, overflow: 'hidden'}}>{ticks(15, p, true)}</div>
          <div style={{position: 'absolute', left: 80, top: Y + H + 12, width: 880, height: 20 * M * r, background: C.olive, borderRadius: 36, overflow: 'hidden'}}>{ticks(20, r, false)}</div>
          {([[prep, 'Prep', Y - 12 - 15 * M / 2 - 52, p], [rec, 'Recover', Y + H + 12 + 10 * M - 52, r]] as const).map(([n, l, y, k]) => (
            <Abs key={l} x={124} y={y} w={700} s={{fontFamily: SANS, fontWeight: 600, fontSize: 86, letterSpacing: '-0.04em', color: C.ink, lineHeight: 1.2, opacity: clamp(k * 4 - 1.200), fontVariantNumeric: 'tabular-nums'}}>{n}<span style={{fontSize: 52, letterSpacing: '-0.02em', marginLeft: 16}}>min {l.toLowerCase()}</span></Abs>
          ))}
        </Fill>
      </When>
    </>
  );
};

// ---------- 3.6 None of your boss's business ----------
const Eye: React.FC<{x: number; look: [number, number]; lid: number}> = ({x, look, lid}) => (
  <div style={{position: 'absolute', left: x, top: 0, width: 230, height: 230, borderRadius: 230, background: '#fff', border: `16px solid ${C.ink}`, boxSizing: 'border-box', overflow: 'hidden'}}>
    <div style={{position: 'absolute', left: 58 + look[0] * 44, top: 58 + look[1] * 44, width: 86, height: 86, borderRadius: 86, background: C.ink}}><div style={{position: 'absolute', left: 16, top: 14, width: 24, height: 24, borderRadius: 24, background: '#fff'}} /></div>
    <div style={{position: 'absolute', left: -10, right: -10, top: -10, height: 230 * lid, background: '#D9A58C', borderBottom: `12px solid ${C.ink}`}} />
  </div>
);
const Private: React.FC = () => {
  const {t, R, at} = useVid();
  const peek = spring(t, -0.22, 9, 0.75), shut = at('business') - 0.22, blind = go(t, shut, 0.32, ease.in), slam = wobble(t, shut + 0.32, 9, 8), leave = go(t, shut + 0.5, 0.45, ease.in), open = go(t, R - 0.05, 0.6, ease.inOut);
  const blink = Math.abs(t - 1.25) < 0.08 || (t > shut + 0.3 && Math.abs(t - shut - 0.42) < 0.07) ? 1 : t > shut + 0.3 ? 0.08 : 0.34, scan = Math.sin(t * 2.6);
  const lock = spring(t, at('phone') - 0.08, 15, 0.52), glow = go(t, at('stays') - 0.1, 0.5);
  const PX = 168, PY = 850, z = 1.8, x0 = PX + 12 * z, x1 = PX + (12 + PW) * z, y0 = PY + 12 * z;
  return (
    <>
      <Fill s={{background: mix('#EBC7B4', C.platinum, go(t, R - 0.3, 0.5))}} />
      <Say lines={[0]} whole hi={['none', 'business']} mark="#E09B7C" out={R - 0.35} size={116} />
      <When from={R - 0.1}><Say lines={[1]} hi={['stays']} size={132} /></When>
      <Phone x={PX} y={PY + slam * 16} z={z} time="09:41">
        <div style={{padding: '66px 20px 0'}}>
          <Title size={36} s={{marginBottom: 14}}>Doula</Title>
          <div style={{background: C.card, borderRadius: 25, padding: '14px 16px', border: `0.7px solid ${C.line}`}}><HomeGraph w={318} h={290} draw={1} /></div>
          <div style={{background: C.card, borderRadius: 18, border: `0.7px solid ${C.line}`, marginTop: 14, padding: '4px 16px', fontSize: 17}}><div style={{display: 'flex', justifyContent: 'space-between', padding: '13px 0'}}>Source<span style={{color: C.muted}}>Apple Health</span></div><div style={{fontSize: 14, lineHeight: 1.35, color: C.muted, borderTop: `0.7px solid ${C.line}`, padding: '11px 0 13px'}}>Read-only. Manage access in Health → Profile → Apps and Services → Doula.</div></div>
        </div>
        <div style={{position: 'absolute', left: 0, right: 0, top: 0, height: PH * blind * (1 - open), background: `repeating-linear-gradient(180deg,${C.moss} 0 40px,#2C3A20 40px 44px)`, boxShadow: '0 10px 30px rgba(0,0,0,.3)'}} />
      </Phone>
      <When from={R}>
        {Array.from({length: 9}, (_, i) => { // Beats try to leave. They bounce off the glass.
          const sp = 260 + rand(i) * 200, W = x1 - x0 - 60, tt = (t - R) * sp + rand(i + 5) * 900, px = Math.abs((tt % (2 * W)) - W), yy = y0 + 640 + rand(i + 9) * 330 + Math.sin(t * 3 + i) * 20 - 520 + (i % 3) * 60;
          return <svg key={i} width={54} height={54} viewBox="0 0 24 24" style={{position: 'absolute', left: x0 + px + 3, top: yy, opacity: go(t, R + 0.1 + i * 0.04, 0.3) * 0.92, transform: `scale(${0.8 + 0.25 * Math.sin(t * 12 + i)})`}}><path d="M12 20.500s-8-4.800-8-11a4.500 4.500 0 0 1 8-2.800 4.500 4.500 0 0 1 8 2.800c0 6.200-8 11-8 11z" fill={C.hotLine} /></svg>;
        })}
        <div style={{position: 'absolute', left: PX - 14, top: PY - 14, width: (PW + 24) * z + 28, height: (PH + 24) * z + 28, borderRadius: 66 * z + 14, border: `14px solid ${C.olive}`, boxSizing: 'border-box', opacity: glow, boxShadow: `0 0 90px 20px rgba(197,213,152,.8)`}} />
        <div style={{position: 'absolute', left: 540 - 110, top: 1130, width: 220, height: 220, borderRadius: 220, background: C.moss, display: 'grid', placeItems: 'center', transform: `scale(${lock}) rotate(${(1 - lock) * -40}deg)`, boxShadow: '0 30px 60px rgba(34,37,28,.35)'}}><Lock size={112} color={C.platinum} strokeWidth={2.300} /></div>
      </When>
      <When to={R + 0.2}>
        <Abs x={lerp(1100, 560, peek) + leave * 700} y={780 + Math.sin(t * 2) * 8} w={480} h={230} s={{transform: `rotate(${-7 + slam * 6}deg) scale(${1 + Math.max(0, slam) * 0.12})`, zIndex: 10}}>
          <div style={{position: 'absolute', left: -14, top: -58, width: 210, height: 44, borderRadius: 24, background: C.ink, transform: `rotate(${10 - blind * 22}deg)`}} /><div style={{position: 'absolute', left: 254, top: -58, width: 210, height: 44, borderRadius: 24, background: C.ink, transform: `rotate(${-10 + blind * 22}deg)`}} />
          <Eye x={-20} look={[-0.9, 0.7 + scan * 0.3]} lid={blink} /><Eye x={240} look={[-0.9, 0.7 + scan * 0.3]} lid={blink} />
        </Abs>
      </When>
    </>
  );
};

export const p3: Record<string, Def> = {
  '3.1': {Scene: Which, from: [520, 1500], sfx: ({at, R}) => [[at('which') - 0.06, 'pop', 0.4], [at('which') + 0.02, 'pop', 0.38], [at('which') + 0.1, 'pop', 0.36], [R - 0.2, 'whoosh', 0.3], [at('share') - 0.12, 'heart', 0.5], [at('share') + 0.02, 'pop', 0.45], [at('spots') - 0.15, 'whoosh', 0.28], [at('next') + 0.05, 'ding', 0.32]]},
  '3.2': {Scene: After, bg: '#DDE4CB', from: [520, 1330], sfx: ({at, R}) => [[at('never') + 0.12, 'ding', 0.42], [R - 0.15, 'whoosh', 0.26], [at('feel', 0, 1) + 0.2, 'tap', 0.6], [at('feel', 0, 1) + 0.28, 'chime', 0.22], [at('your') - 0.3, 'whoosh', 0.25], [at('answer') - 0.1, 'pop', 0.45], [at('plus') - 0.05, 'switch', 0.4], [at('heart') - 0.1, 'pop', 0.45], [at('heart') + 0.05, 'heart', 0.45]]},
  '3.3': {Scene: Calms, from: [520, 1480], sfx: ({at, R}) => [[at('might') - 0.1, 'nope', 0.2], [R - 0.3, 'whooshbig', 0.32], [at('walk', 1) - 0.1, 'pop', 0.45], [at('movie') - 0.1, 'pop', 0.45], [at('books') - 0.1, 'whoosh', 0.28], [at('books') + 0.5, 'thud', 0.4], [at('books') + 0.52, 'chime', 0.3]]},
  '3.5': {Scene: Edges, from: [520, 1190], sfx: ({at, R}) => [[at('move') + 0.12, 'tap', 0.6], [R - 0.3, 'whoosh', 0.3], ...Array.from({length: 15}, (_, i): [number, string, number] => [at('fifteen') - 0.02 + (i / 15) * (at('prep') - at('fifteen')), 'tick', 0.2]), [at('prep') + 0.12, 'pop', 0.45], ...Array.from({length: 20}, (_, i): [number, string, number] => [at('twenty') - 0.02 + (i / 20) * (at('recovery') - at('twenty')), 'tick', 0.18]), [at('recovery') + 0.2, 'pop', 0.45], [at('after'), 'chime', 0.26]]},
  '3.6': {Scene: Private, bg: '#EBC7B4', from: [540, 1240], sfx: ({at, R}) => [[0.05, 'boing', 0.18], [at('business') - 0.2, 'whoosh', 0.3], [at('business') + 0.1, 'slam', 0.6], [at('business') + 0.32, 'whoosh', 0.2], [R, 'shimmer', 0.3], [at('stays') - 0.05, 'whooshbig', 0.16], [at('phone') - 0.05, 'switch', 0.7], [at('phone') + 0.02, 'thud', 0.45], [at('phone') + 0.1, 'chime', 0.3]]},
};
