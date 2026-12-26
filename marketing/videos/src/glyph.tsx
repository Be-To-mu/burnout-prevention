import React from 'react';
import {Barbell, Bed, BookOpen, CookingPot, FilmStrip, ForkKnife, Leaf, MusicNote, PersonSimpleRun, PersonSimpleSwim, PersonSimpleTaiChi, PersonSimpleWalk, Phone, Plant} from '@phosphor-icons/react';

/** App/Views/ActivityLibrary.swift, same order and lengths. Phosphor icons stand in for Apple's symbols, which only Apple platforms may show. */
export const CATALOG = {
  walk: ['Walk', 30, PersonSimpleWalk], yoga: ['Yoga', 45, PersonSimpleTaiChi], movie: ['Movie night', 120, FilmStrip], gym: ['Gym', 60, Barbell], run: ['Run', 30, PersonSimpleRun],
  reading: ['Reading', 30, BookOpen], lunch: ['Lunch away', 45, ForkKnife], meditate: ['Meditation', 15, PersonSimpleTaiChi], garden: ['Gardening', 45, Plant], music: ['Music', 30, MusicNote],
  swim: ['Swim', 45, PersonSimpleSwim], friend: ['Call a friend', 20, Phone], cook: ['Cooking', 45, CookingPot], nap: ['Nap', 20, Bed],
} as const;
export type ActId = keyof typeof CATALOG;
export const ActIcon: React.FC<{id: string; size: number; color?: string}> = ({id, size, color}) => { const I = CATALOG[id as ActId]?.[2] ?? Leaf; return <I size={size} color={color} weight="regular" />; };
