import type { Choice, ModelKind, Kind } from '../components/types';
import { t } from '../i18n';
import categories from './categories.json';
import icons from './icons.json';
import keys from './keys.json';
import models from './models.json';
import weapons from './weapons.json';
import enWords from './words/en-US.json';
import ptWords from './words/pt-BR.json';

/** `[id, "1-5,9"]` or `[id, [folders inside]]`; the names are `category.<id>` in the locales. */
export type CategoryEntry = [string, string | CategoryEntry[]];

export type IconName = keyof typeof icons;

export const ICONS: Record<string, string> = icons;
export const KEY_NAMES: Record<string, string> = keys;
export const MODELS: Record<string, string> = models;

/** The words of each language and the pieces of model names they stand for. */
export const SEARCH_WORDS: Record<string, Record<string, string>> = { 'en-US': enWords, 'pt-BR': ptWords };

export const CATEGORIES = categories as unknown as Partial<Record<ModelKind, CategoryEntry[]>>;

const WEATHER_COUNT = 23;

export const weaponChoices = (): Choice<number>[] => weapons.map((value) => ({ value, name: t(`weapon.${value}`) }));

export const weatherChoices = (): Choice<number>[] =>
  Array.from({ length: WEATHER_COUNT }, (_, value) => ({ value, name: t(`weather.${value}`) }));

export const MARKERS = [
  { value: 'cylinder', scale: 1.5, color: '#ff74d7b4', icon: 'marker' },
  { value: 'checkpoint', scale: 4, color: '#ff74d7b4', icon: 'marker' },
  { value: 'ring', scale: 2, color: '#ffd479dc', icon: 'target' },
  { value: 'arrow', scale: 1, color: '#ffd479dc', icon: 'down' },
  { value: 'corona', scale: 1.5, color: '#ffe6b4b4', icon: 'sun' },
] as const;

export const markerChoices = () => MARKERS.map((marker) => ({ ...marker, name: t(`marker.${marker.value}`) }));

export const TYPE_ICONS: Record<Kind, IconName> = {
  object: 'cube',
  vehicle: 'car',
  ped: 'person',
  pickup: 'pickup',
  marker: 'marker',
  blip: 'blip',
  water: 'water',
  removal: 'wreck',
};
