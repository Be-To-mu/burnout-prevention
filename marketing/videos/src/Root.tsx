import React from 'react';
import '@fontsource-variable/source-serif-4/opsz.css';
import '@fontsource-variable/inter/wght.css';
import '@fontsource-variable/urbanist/wght.css';
import {Audio, Composition, Sequence, staticFile, useVideoConfig} from 'remotion';
import {C, Fill, TIMING, Tm, TmProvider, atFor, clamp} from './lib';
import {EndCard} from './brand';
import {Cue, Def} from './def';
import {VIDEOS} from './videos';
import {Preview} from './preview';

const FPS = 60;
const Sound: React.FC<{id: string; tm: Tm; cues: Cue[]}> = ({id, tm, cues}) => {
  const {fps} = useVideoConfig();
  // Short pauses count as speech, so the bed does not pump between lines.
  const spoken = tm.lines.map((l) => [l.words[0][1], l.words[l.words.length - 1][2]]).reduce<number[][]>((all, [a, b]) => {
    const last = all[all.length - 1];
    if (last && a - last[1] < 0.8) last[1] = b; else all.push([a, b]);
    return all;
  }, []);
  // The bed sits well under speech and opens up in the gaps and on the logo.
  const bed = (f: number) => {
    const t = f / fps;
    const near = spoken.reduce((m, [a, b]) => Math.max(m, clamp((t - a + 0.18) / 0.18) * clamp((b + 0.45 - t) / 0.45)), 0);
    return 0.54 - 0.4 * near;
  };
  return (
    <>
      <Audio src={staticFile(`music/${id}.wav`)} volume={bed} />
      {tm.voice && <Audio src={staticFile(`vo/${id}.wav`)} volume={1} />}
      {cues.filter(([at]) => at >= 0).map(([at, name, vol = 0.4], i) => (
        <Sequence key={i} from={Math.round(at * fps)} name={name} layout="none"><Audio src={staticFile(`sfx/${name}.wav`)} volume={vol} /></Sequence>
      ))}
    </>
  );
};
const make = (id: string, {Scene, bg = C.platinum, sfx, from}: Def) => {
  const tm = TIMING[id], cues = sfx?.({tm, at: atFor(tm), R: tm.reveal, L: tm.logo, beat: tm.beat}) ?? [];
  const Film = () => (
    <TmProvider value={tm}>
      <Fill s={{background: bg, overflow: 'hidden'}}><Scene /><EndCard from={from} /></Fill>
      <Sound id={id} tm={tm} cues={cues} />
    </TmProvider>
  );
  return <Composition key={id} id={`v${id}`} component={Film} width={1080} height={1920} fps={FPS} durationInFrames={Math.round(tm.end * FPS)} />;
};
export const Root: React.FC = () => <>{Object.entries(VIDEOS).map(([id, d]) => make(id, d))}<Preview /></>;
