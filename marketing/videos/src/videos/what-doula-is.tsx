import React from 'react';
import type {Def} from '../def';
import {Abs, C, Fill, SANS, SERIF, Say, When, ease, go, lerp, spring, useVid, wobble} from '../lib';
import {Ecg, Ev, HomeScreen, Phone, ProposalScreen, Tap, Watch} from '../ui';
import {Type, mix} from '../lib';
import {WeekStrip} from '../week';
import board from './tetris.json';

// 1.1 The watch knows, the calendar doesn't. Doula joins them.
const Explainer: React.FC = () => {
  const {t, R, at} = useVid();
  const cal = at('your', 1) - 0.1, side = go(t, cal, 0.6, ease.inOut), away = go(t, R - 0.32, 0.42, ease.in);
  const hr = Math.round(lerp(78, 124, go(t, 0.1, 1.7, ease.soft))), beat = Math.max(0, Math.sin(t * 13)) ** 3;
  const up = go(t, R - 0.12, 0.75), swap = go(t, at('then') - 0.12, 0.55, ease.inOut), pick = spring(t, at('meetings') - 0.05, 14, 0.65);
  const zoom = go(t, at('spikes') - 0.25, 0.7, ease.inOut) * (1 - swap), scroll = go(t, at('protects') + 0.35, 0.7, ease.inOut);
  const tap = at('week', 0, 1) + 0.12;
  return (
    <>
      <Say lines={[0, 1]} whole hi={['stressed', "doesn't"]} out={R - 0.3} />
      <When to={R + 0.15}>
        <Fill s={{transform: `translateY(${away * 1300}px)`}}>
          <Abs x={lerp(310, -10, side)} y={lerp(800, 850, side)}>
            <div style={{position: 'relative', transform: `scale(${lerp(1.04, 0.8, side)})`, transformOrigin: '50% 50%', width: 460, height: 860}}>
              {[0, 1, 2].map((i) => { const p = (t * 1.1 + i / 3) % 1; return <div key={i} style={{position: 'absolute', left: 230 - 330, top: 430 - 330, width: 660, height: 660, borderRadius: 660, border: `10px solid ${C.hotLine}`, opacity: (1 - p) * 0.4, transform: `scale(${0.75 + p * 0.65})`}} />; })}
              <Watch x={0} y={0}>
                <div style={{position: 'absolute', left: 44, top: 58, fontSize: 34, fontWeight: 600, color: C.ember}}>Heart rate</div>
                <div style={{position: 'absolute', left: 40, top: 104, fontSize: 168, fontWeight: 600, letterSpacing: '-0.05em', transform: `scale(${1 + beat * 0.03})`, transformOrigin: '20% 60%', fontVariantNumeric: 'tabular-nums'}}>{hr}</div>
                <div style={{position: 'absolute', left: 0, top: 310}}><Ecg w={432} h={130} t={t} bpm={hr} sw={7} /></div>
              </Watch>
            </div>
          </Abs>
          <Abs x={lerp(1120, 500, side)} y={985} w={510} h={600} s={{background: C.card, borderRadius: 44, boxShadow: '0 40px 80px rgba(34,37,28,.16)', transform: `rotate(${lerp(9, 3, side)}deg)`, overflow: 'hidden'}}>
            <div style={{background: C.moss, color: C.platinum, height: 104, display: 'flex', alignItems: 'center', padding: '0 38px', fontFamily: SERIF, fontWeight: 560, fontSize: 52, letterSpacing: '-0.03em'}}>Tuesday</div>
            {[['Standup', 26, 78], ['Planning', 120, 108], ['Client call', 244, 128], ['Review', 388, 82]].map(([n, y, h], i) => <Ev key={i} x={34} y={104 + (y as number)} w={442} h={h as number} title={n as string} size={36} />)}
          </Abs>
        </Fill>
      </When>
      <When from={R - 0.15}>
        <Say lines={[2, 3]} hi={['spikes', 'meetings', 'week']} size={100} />
        <div style={{position: 'absolute', inset: 0, transform: `scale(${1 + zoom * 0.13})`, transformOrigin: '62% 58%'}}>
          <Phone x={116} y={lerp(1950, 808, up)} ry={(1 - up) * -16} rx={(1 - up) * 14} time="15:02"
            overlay={swap > 0.9 ? <Tap at={tap} x={78} y={316} /> : null}>
            <div style={{position: 'absolute', inset: 0, transform: `translateX(${-swap * 120}px)`, opacity: 1 - swap}}><HomeScreen draw={go(t, R + 0.05, at('meetings') - R - 0.15, ease.soft)} pick={pick} /></div>
            <div style={{position: 'absolute', inset: 0, background: C.platinum, transform: `translateX(${(1 - swap) * 390}px)`, boxShadow: '-10px 0 40px rgba(34,37,28,.12)'}}>
              <div style={{transform: `translateY(${-scroll * 196}px)`}}><ProposalScreen tapAt={tap} inn={at('then')} /></div>
            </div>
          </Phone>
        </div>
      </When>
    </>
  );
};

// 1.2 A score is not an answer.
const DAYLIST: [string, string, number, number][] = [['Standup', '09:00', 0, 120], ['Planning', '10:00', 138, 170], ['1:1', '11:30', 326, 120], ['Client call', '14:00', 464, 210], ['Review', '16:00', 692, 130]];
const ThenWhat: React.FC = () => {
  const {t, R, at} = useVid();
  const q = at('then') - 0.05, flip = go(t, q, 0.4, ease.inOut), day = go(t, R - 0.28, 0.5, ease.inOut), found = at('meeting') - 0.05, hit = go(t, found, 0.3);
  const score = Math.round(lerp(31, 82, go(t, 0.05, 1.5, ease.soft))), week = go(t, at('changes') - 0.2, 0.6, ease.inOut), move = go(t, at('next') - 0.1, 0.7, ease.inOut);
  const lens = [[0, 60], [0.28, 223], [0.56, 386], [0.86, 569]] as const, span = found - R - 0.1;
  const ly = lens.slice(1).reduce((y, [k, v], i) => lerp(y, v, go(t, R + 0.1 + lens[i][0] * span, span * 0.24, ease.inOut)), 60);
  return (
    <>
      <Fill s={{background: mix(C.mossDeep, C.platinum, day)}} />
      <Say lines={[0, 1]} whole color={C.platinum} mark="#52663C" hi={['score', 'what']} out={R - 0.3} dim={0.42} />
      <When to={R + 0.2}>
        <Fill s={{transform: `translateY(${day * 1200}px)`}}>
          <Watch x={310} y={840} k={1.2} r={wobble(t, q, 5, 5) * 5}>
            <svg viewBox="0 0 432 512" width={432} height={512} style={{position: 'absolute', inset: 0}}>
              <circle cx={216} cy={262} r={150} fill="none" stroke="#2A2D23" strokeWidth={30} /><circle cx={216} cy={262} r={150} fill="none" stroke={mix(C.olive, C.ember, score / 82)} strokeWidth={30} strokeLinecap="round" strokeDasharray={`${(score / 100) * 942} 942`} transform="rotate(-90 216 262)" opacity={1 - flip * 0.75} />
            </svg>
            <div style={{position: 'absolute', left: 0, right: 0, top: 176, textAlign: 'center', fontSize: 146, fontWeight: 600, letterSpacing: '-0.05em', transform: `scaleX(${Math.abs(Math.cos(flip * Math.PI))})`}}>{flip > 0.5 ? '?' : score}</div>
            <div style={{position: 'absolute', left: 0, right: 0, top: 330, textAlign: 'center', fontSize: 32, fontWeight: 600, color: '#A9AE9C', opacity: 1 - flip}}>Stress</div>
          </Watch>
        </Fill>
      </When>
      <When from={R - 0.15}>
        <Say lines={[2, 3]} hi={['meeting', 'next']} />
        <Fill s={{opacity: 1 - go(t, at('changes') - 0.2, 0.35, ease.in), transform: `scale(${1 - week * 0.35})`, transformOrigin: '30% 60%'}}>
          {DAYLIST.map(([n, h, y, hh], i) => {
            const k = go(t, R - 0.1 + i * 0.05, 0.5), me = n === 'Client call';
            return <React.Fragment key={n}>
              <Abs x={80} y={800 + y + 14} s={{fontFamily: SANS, fontSize: 38, fontWeight: 600, color: C.muted, opacity: k * (me ? 1 : 1 - hit * 0.7)}}>{h}</Abs>
              <Ev x={226} y={800 + y} w={734} h={hh} r={30} size={50} title={n} kind={me && hit > 0.4 ? 'hot' : 'plain'} s={{transform: `translateX(${(1 - k) * 300}px) scale(${me ? 1 + 0.045 * spring(t, found, 16, 0.5) : 1})`, opacity: k * (me ? 1 : 1 - hit * 0.62), boxShadow: me ? `0 ${26 * hit}px ${60 * hit}px rgba(122,46,28,.22)` : undefined}}>
                {me && <div style={{position: 'absolute', right: 20, bottom: 30, opacity: hit}}><Ecg w={400} h={120} t={t} bpm={118} color={C.hotLine} sw={7} /></div>}
              </Ev></React.Fragment>;
          })}
          <Abs x={226 + 560} y={800 + ly - 150} s={{opacity: go(t, R + 0.05, 0.2) * (1 - go(t, found + 0.1, 0.25))}}>
            <svg width={260} height={260} viewBox="0 0 26 26" style={{filter: 'drop-shadow(0 16px 22px rgba(34,37,28,.25))'}}><circle cx={11} cy={11} r={8} fill="rgba(255,255,255,.32)" stroke={C.moss} strokeWidth={2} /><path d="M17 17l6.500 6.500" stroke={C.moss} strokeWidth={3.200} strokeLinecap="round" /></svg>
          </Abs>
        </Fill>
        <When from={at('changes') - 0.2}>
          <WeekStrip y={800} label="This week" k={week} events={[[0, 0.1, 0.12], [0, 0.4, 0.2], [1, 0.05, 0.1], [1, 0.55, 0.24, 'hot'], [2, 0.2, 0.2], [3, 0.08, 0.14], [3, 0.5, 0.2], [4, 0.3, 0.16]]} />
          <WeekStrip y={1240} label="Next week" k={go(t, at('changes') - 0.02, 0.6)} events={[[0, 0.06, 0.12], [0, 0.35, 0.2], [2, 0.12, 0.14], [2, 0.45, 0.16], [3, 0.72, 0.14], [4, 0.1, 0.14], [4, 0.34, 0.18]]}
            mover={{from: [2, 0.66], to: [1, 0.3], h: 0.24, k: move}} />
        </When>
      </When>
    </>
  );
};

// 1.3 Falling meetings. The board is a real, playable stack with one gap.
type Piece = [string, [number, number][]];
const PIECES = board as Piece[], CELL = 88, COLS = 10, BX = 100, FLOOR = 1566;
const TINT: Record<string, [string, string]> = {I: [C.olive, C.calm], O: ['#D9DEC6', C.moss], T: ['#E7C3B0', C.most], L: ['#C9D2B0', C.moss], J: ['#DCD9C8', '#5D5F52'], S: ['#EBD0B4', '#7A4A2A'], Z: ['#BCC8C2', '#35696C']};
const Mino: React.FC<{cells: [number, number][]; kind: string; dy?: number; label?: string; o?: number}> = ({cells, kind, dy = 0, label, o = 1}) => {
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
const NAMES = ['Sync', '1:1', 'Call', 'Sync', 'Demo', 'Sync', 'Call', '1:1', 'Sync', 'Pitch', 'Call', 'Sync', 'Demo', '1:1', 'Sync'];
const pieceAt = (i: number, beat: number) => (i < 4 ? -1 : beat * (0.6 + (i - 4) * 1.04));
const Tetris: React.FC = () => {
  const {t, R, beat} = useVid();
  const lands = R + 0.02, clear = go(t, lands + 0.34, 0.34, ease.inOut), flash = go(t, lands + 0.04, 0.12) * (1 - go(t, lands + 0.2, 0.2)), settle = lands + 0.56, sink = spring(t, settle, 13, 0.8) * 4 * CELL;
  const shake = PIECES.reduce((s, _, i) => s + wobble(t, pieceAt(i, beat) + 0.3, 11, 16) * 5, 0) + wobble(t, lands + 0.02, 10, 7) * 18, crowd = go(t, R - 1.6, 1.4, ease.soft);
  const text = (at: number, out: number, s: string, hi: string[] = []) => ({at, out, s, hi});
  const beats = [text(-1, 1.75, 'if your calendar looks like tetris', ['tetris']), text(2.05, 2.8, 'managers'), text(3.0, 3.75, 'consultants'), text(3.95, 4.7, 'founders'), text(4.9, 6.25, 'anyone who forgot lunch', ['lunch'])];
  return (
    <>
      <Fill s={{background: mix(C.platinum, '#F6E4DA', crowd * (1 - go(t, R, 0.5)))}} />
      {beats.map((b) => t < b.out + 0.36 && t >= b.at - 0.1 && <Type key={b.s} items={[{text: b.s, at: b.at, hi: b.hi}]} out={b.out} size={b.s.length < 14 ? 150 : 124} mark={C.olive} />)}
      <Fill s={{transform: `translateY(${shake}px)`}}>
        {['Mon', 'Tue', 'Wed', 'Thu', 'Fri'].map((d, i) => <React.Fragment key={d}>
          <Abs x={BX + i * 2 * CELL} y={760} w={CELL * 2} s={{textAlign: 'center', fontFamily: SANS, fontWeight: 600, fontSize: 36, color: C.muted}}>{d}</Abs>
          {i > 0 && <Abs x={BX + i * 2 * CELL - 1.500} y={820} w={3} h={FLOOR - 820} s={{background: C.line}} />}</React.Fragment>)}
        <Abs x={BX - 6} y={820} w={COLS * CELL + 12} h={FLOOR - 814} s={{borderRadius: '0 0 26px 26px', border: `6px solid ${C.moss}`, borderTop: 0}} />
        <div style={{position: 'absolute', left: 0, top: 816, width: 1080, height: FLOOR - 816, overflow: 'hidden'}}><div style={{position: 'absolute', left: 0, top: -816}}>
          {PIECES.map(([k, cells], i) => {
            const a = pieceAt(i, beat); if (t < a) return null;
            const fall = go(t, a, 0.3, ease.in), dy = -(1 - fall) * 900;
            const keep = cells.filter((c) => c[1] >= 4), gone = cells.filter((c) => c[1] < 4);
            return t < lands + 0.34 ? <Mino key={i} kind={k} cells={cells} dy={dy} label={NAMES[i % NAMES.length]} /> : <React.Fragment key={i}>{keep.length > 0 && <Mino kind={k} cells={keep} dy={sink} />}{gone.length > 0 && clear < 1 && <Mino kind={k} cells={gone} o={1 - clear} />}</React.Fragment>;
          })}
          {t > R - 0.36 && clear < 1 && <Mino kind="I" cells={[[6, 0], [6, 1], [6, 2], [6, 3]]} dy={-(1 - go(t, R - 0.36, 0.38, ease.in)) * 1000} o={1 - clear} />}
          {(flash > 0 || (clear > 0 && clear < 1)) && [0, 1, 2, 3].map((r) => <div key={r} style={{position: 'absolute', left: BX + (COLS * CELL * clear) / 2, top: FLOOR - (r + 1) * CELL, width: COLS * CELL * (1 - clear), height: CELL, background: mix(C.olive, '#FFFFFF', flash)}} />)}
        </div></div>
      </Fill>
      <When from={R}><Type items={[{text: 'this is for you', at: R + 0.1, hi: ['you']}]} size={150} /></When>
    </>
  );
};

export const p1: Record<string, Def> = {
  '1.1': {Scene: Explainer, sfx: ({at, R}) => [[0.05, 'heart', 0.5], [0.6, 'heart', 0.5], [1.15, 'heart', 0.5], [at('your', 1) - 0.12, 'whoosh', 0.3], [R - 0.2, 'whooshbig', 0.32], [at('spikes'), 'riser', 0.12], [at('meetings') + 0.02, 'pop', 0.5], [at('then') - 0.1, 'whoosh', 0.28], [at('week', 0, 1) + 0.12, 'tap', 0.55], [at('week', 0, 1) + 0.25, 'chime', 0.32]]},
  '1.2': {Scene: ThenWhat, bg: C.mossDeep, from: [400, 1390], sfx: ({at, R}) => [[0.1, 'riser', 0.14], [1.5, 'tick', 0.4], [at('then') - 0.05, 'boing', 0.32], [R - 0.25, 'whoosh', 0.3], [at('meeting') - 0.05, 'pop', 0.55], [at('meeting'), 'heart', 0.4], [at('changes') - 0.2, 'whoosh', 0.25], [at('next') - 0.1, 'whoosh', 0.2], [at('next') + 0.5, 'pop', 0.5], [at('next') + 0.6, 'chime', 0.28]]},
  '1.3': {Scene: Tetris, from: [670, 1500], sfx: ({R, beat}) => [...PIECES.map((_, i): [number, string, number] => [pieceAt(i, beat) + 0.27, 'thud', 0.34]).filter((c) => c[0] > 0), [R - 0.36, 'whoosh', 0.3], [R, 'slam', 0.6], [R + 0.08, 'shimmer', 0.5], [R + 0.36, 'whooshbig', 0.3], [R + 0.72, 'thud', 0.5]]},
};
