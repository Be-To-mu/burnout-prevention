import React from 'react';
import {Composition} from 'remotion';
import {C, Fill, useVid} from './lib';
import {CheckIn, D, Device, HealthAsk, Home, Lock, Note, Onboarding, Profile, Proposal, Relax, Schedule, Settings, Sheet} from './app';
/** Every rebuilt app screen, one per second: node stills.mjs out.png screens@0,1,2 */
const top = D.day.tiers[0].peaks[0].t;
const SCREENS: React.ReactNode[] = [
  <Home />, <Home graph={{pick: top, lit: 'meetings', k: 1}} />, <Home graph={{span: 7 * 86400}} />, <Home graph={{style: 'contours'}} />, <Home graph={{style: 'bars'}} />, <Home graph={{style: 'contours', span: 7 * 86400}} />, <Home y={330} />,
  <Profile />, <Profile y={560} />, <Profile y={1180} />, <Profile y={1800} />, <Profile y={2500} />,
  <Relax />, <Relax y={500} />,
  <><Relax /><Sheet k={1}><Schedule /></Sheet></>, <><Relax /><Sheet k={1}><Schedule done={1} /></Sheet></>,
  <><Home /><Sheet k={1} h={410} grab><CheckIn title="Client call" press={1} /></Sheet></>,
  <><Home /><Sheet k={1}><Proposal /></Sheet></>, <><Home /><Sheet k={1}><Proposal plan={{...D.proposal, mode: 'ask'} as never} /></Sheet></>,
  <Onboarding at={0} hearts={{walk: 1}} />, <Onboarding at={2} hearts={{walk: 1, movie: 0.4}} />,
  <HealthAsk on={() => 1} allow={1} />, <><Profile /><Sheet k={1}><Settings note={1} /></Sheet></>,
  <Lock day="Tuesday 1 December" time="15:02"><Note title="Client call looked stressful. Was it?" body="Your heart rate was well above your normal. Your answer helps me learn." actions={['Very stressful', 'A bit', 'Not really']} open={1} press={[0, 1]} s={{position: 'absolute', left: 16, top: 330}} /></Lock>,
];
const Show: React.FC = () => { const {t} = useVid(), i = Math.min(SCREENS.length - 1, Math.floor(t)); return <Fill s={{background: C.pale}}><Device shots={[{t: 0, y: 437, z: 2.05}]} cy={960} dark={i === 20} time={i === 20 ? '' : '17:40'}>{SCREENS[i]}</Device></Fill>; };
export const Preview = () => <Composition id="vscreens" component={Show} width={1080} height={1920} fps={60} durationInFrames={60 * SCREENS.length} />;
