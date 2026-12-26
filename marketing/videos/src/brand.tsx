import React from 'react';
import {Abs, C, Fill, DISPLAY, clamp, ease, go, lerp, spring, useVid} from './lib';

/** The app icon, traced from App/Assets.xcassets/AppIcon.appiconset/AppIcon.png. Bottom stone first. */
type Shape = [string, string, number];
const G = '#889b6b';
export const STONES: Shape[][] = [
  [['M214 600C214 572 256 558 306 558C396 558 446 588 506 618C546 638 576 652 612 652C690 652 690 588 742 548C782 530 806 552 806 574C806 610 780 650 744 678C680 736 560 804 482 804C420 804 384 780 362 746C338 706 306 694 276 673C240 648 214 622 214 600Z', G, 0.52],
    ['M274 559C300 557 366 556 416 577C480 606 540 652 606 652C690 652 690 591 744 591C764 591 772 606 772 625C772 646 760 662 744 678C704 710 640 737 566 737C500 737 440 706 396 672C350 636 310 594 274 559Z', '#7d9a56', 0.5]],
  [['M750 472C790 470 814 500 814 540C814 554 811 564 806 574C806 552 782 536 742 556C730 566 722 584 716 597C680 598 640 590 590 566C572 558 562 553 556 549C640 540 706 512 750 472Z', '#7c8558', 0.22],
    ['M233 490C233 462 272 448 322 448C396 448 444 462 484 492C516 516 540 540 590 566C640 590 680 598 716 597C692 624 660 652 606 652C540 652 480 612 416 584C366 564 320 558 274 559C250 532 233 510 233 490Z', G, 0.52]],
  [['M490 349C540 340 580 331 634 331C716 331 770 372 770 422C770 446 762 460 750 472C716 476 680 468 640 448C596 424 566 397 538 378C522 366 508 357 490 349Z', '#7c8558', 0.22],
    ['M282 380C282 350 326 332 380 332C456 332 498 350 538 378C566 397 596 424 640 448C680 468 716 476 750 472C716 510 640 553 500 553C420 553 370 508 322 455C300 428 282 402 282 380Z', G, 0.52]],
  [['M358 288C358 243 432 217 520 217C640 217 745 268 745 322C745 372 650 413 540 413C462 413 418 378 380 333C368 318 358 303 358 288Z', G, 0.52]],
];
/** place(i) returns the transform of stone i (0 = bottom), in icon units. */
export const Stones: React.FC<{size: number; place?: (i: number) => {x?: number; y?: number; r?: number; sx?: number; sy?: number; o?: number}; tint?: string; boost?: number; children?: React.ReactNode}> = ({size, place, tint, boost = 1, children}) => (
  <svg viewBox="180 180 664 664" width={size} height={size} style={{overflow: 'visible', display: 'block'}}>
    {STONES.map((shapes, i) => {
      const p = place?.(i) ?? {}, cy = [690, 550, 440, 315][i];
      return (
        <g key={i} opacity={p.o ?? 1} transform={`translate(${p.x ?? 0} ${p.y ?? 0}) translate(512 ${cy}) rotate(${p.r ?? 0}) scale(${p.sx ?? 1} ${p.sy ?? 1}) translate(-512 ${-cy})`}>
          {shapes.map(([d, fill, a], j) => <path key={j} d={d} fill={tint ?? fill} fillOpacity={Math.min(1, a * boost)} />)}
        </g>
      );
    })}
    {children}
  </svg>
);

/** The pile, with feelings. Draw inside <Stones>, in icon units. tired: 0 awake → 1 flat out. */
export const Face: React.FC<{x?: number; y: number; tired?: number; happy?: number; look?: [number, number]; blink?: boolean; k?: number}> = ({x = 545, y, tired = 0, happy = 0, look = [0, 0], blink, k = 1}) => {
  const shut = tired > 0.92 || blink, lid = Math.max(0.004, clamp(tired) * 0.62);
  return (
    <g transform={`translate(${x} ${y}) scale(${k})`} stroke={C.ink} strokeWidth={9} strokeLinecap="round" fill="none">
      {[-62, 62].map((ex) => <g key={ex} transform={`translate(${ex + look[0] * 16} ${look[1] * 12})`}>
        {shut ? <path d="M-20 0h40" /> : happy > 0.5 ? <path d="M-20 7q20 -26 40 0" /> : <>
          <path d={`M${-18 * Math.cos(Math.asin(2 * lid - 1))} ${-18 + 36 * lid}A18 18 0 ${lid > 0.5 ? 0 : 1} 0 ${18 * Math.cos(Math.asin(2 * lid - 1))} ${-18 + 36 * lid}Z`} fill={C.ink} stroke="none" />
          {tired > 0.15 && <path d={`M-21 ${-18 + 36 * lid}h42`} strokeWidth={7} />}</>}
      </g>)}
      <path d={`M-26 ${44 + tired * 6}q26 ${lerp(20, -22, clamp(tired))} 52 0`} />
    </g>
  );
};

/** Signature transition: a soft stone grows out of the action, then the four stones settle on four notes. */
export const EndCard: React.FC<{from?: [number, number]}> = ({from = [540, 1150]}) => {
  const {t, L} = useVid();
  if (t < L - 0.4) return null;
  const grow = go(t, L - 0.4, 0.5, ease.inOut), R = grow * 2350;
  const drop = (i: number) => {
    const at = L + i * 0.13 - 0.13, k = spring(t, at, 17, 0.62), land = Math.max(0, t - at - 0.11);
    const sq = Math.exp(-land * 11) * Math.sin(land * 30) * 0.09;
    return {y: (1 - k) * -520, r: (1 - k) * (i % 2 ? 16 : -16), sx: 1 + sq, sy: 1 - sq, o: clamp((t - at) / 0.08)};
  };
  const word = 'Doula'.split('');
  const drift = 1 + (t - L) * 0.012;
  // Sits above every caption: the end card is the logo and nothing else.
  return (
    <Fill s={{zIndex: 100}}>
      <svg width={1080} height={1920} style={{position: 'absolute', inset: 0}}>
        <g transform={`translate(${from[0]} ${from[1]}) rotate(${lerp(-20, 0, grow)})`}><ellipse rx={R * 1.12} ry={R} fill={C.platinum} /></g>
      </svg>
      <Fill s={{transform: `scale(${drift})`}}>
        <Abs x={540 - 260} y={560}><Stones size={520} place={drop} /></Abs>
        <Abs x={0} y={1130} w={1080} s={{textAlign: 'center', fontFamily: DISPLAY, fontWeight: 300, fontSize: 176, letterSpacing: '0.01em', color: C.moss, lineHeight: 1}}>
          {word.map((c, i) => {
            const k = go(t, L + 0.42 + i * 0.04, 0.5);
            return <span key={i} style={{display: 'inline-block', opacity: k, transform: `translateY(${(1 - k) * 60}px)`}}>{c}</span>;
          })}
        </Abs>
      </Fill>
    </Fill>
  );
};
