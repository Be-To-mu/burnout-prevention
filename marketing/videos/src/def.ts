import type React from 'react';
import type {At, Tm} from './lib';
/** [seconds, file in public/sfx, volume] */
export type Cue = [number, string, number?];
export type Def = {Scene: React.FC; bg?: string; /** Where the closing stone grows from. */ from?: [number, number]; sfx?: (h: {tm: Tm; at: At; R: number; L: number; beat: number}) => Cue[]};
