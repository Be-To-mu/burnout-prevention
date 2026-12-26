import type {Def} from '../def';
import {A} from './a';
import {B} from './b';
import {CC} from './c';
export const VIDEOS: Record<string, Def> = {...A, ...B, ...CC};
