import { getEditor, patchEditor } from '../../hooks/useEditor';
import { forgetKept } from '../../hooks/useKept';
import { closeAllLayers } from '../../hooks/useLayers';
import { setLanguage } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { clamp } from '../../utils/misc';
import type { Clock, Item, LeftId, Mode, ModelKind, RightId, TransformKey } from '../types';
import { loadCatalogs } from './catalogs';

const RECENT_LIMIT = 40;
const SCALE_MIN = 0.5;
const SCALE_MAX = 1.3;

/** The page shows each change right away; the client script confirms it later. */

export const savePreferences = () => {
  const { favorites, recents, keepPlacing, left, right, before, scale } = getEditor();
  send('preferences', { favorites, recents, keepPlacing, left, right, before, scale });
};

export const setScale = (value: number) => {
  const scale = Math.round(clamp(value, SCALE_MIN, SCALE_MAX) * 100) / 100;
  document.documentElement.style.setProperty('--scale', String(scale));
  patchEditor({ scale });
  send('scale', { value: scale });
};

export const setKeepPlacing = (keepPlacing: boolean) => {
  patchEditor({ keepPlacing });
  savePreferences();
};

export const rememberModel = (kind: ModelKind, id: number) => {
  const { recents } = getEditor();
  const list = [id, ...recents[kind].filter((other) => other !== id)].slice(0, RECENT_LIMIT);
  patchEditor({ recents: { ...recents, [kind]: list } });
  savePreferences();
};

export const toggleFavorite = (kind: ModelKind, id: number) => {
  const { favorites } = getEditor();
  const list = favorites[kind];
  const next = list.includes(id) ? list.filter((other) => other !== id) : [id, ...list];
  patchEditor({ favorites: { ...favorites, [kind]: next } });
  savePreferences();
};

/** Panels */

export const openLeft = (id: LeftId) => {
  const { left, before, swapping, selection } = getEditor();
  patchEditor({ left: id, before: { ...before, left: id }, swapping: swapping && id === selection.item?.type });
  if (left !== id) savePreferences();
};

export const closeLeft = () => {
  patchEditor({ left: '', swapping: false });
  savePreferences();
};

export const openRight = (id: RightId) => {
  const { right, before } = getEditor();
  patchEditor({ right: id, before: { ...before, right: id } });
  if (id === 'review') send('review');
  if (right !== id) savePreferences();
};

export const closeRight = () => {
  patchEditor({ right: '' });
  savePreferences();
};

export const startSwapping = (kind: ModelKind) => {
  patchEditor({ swapping: true });
  openLeft(kind);
  patchEditor({ request: 'focus' });
};

/** Language */

/** The client script answers with the names it knows, in the new language. */
export const changeLanguage = (code: string) => {
  closeAllLayers();
  forgetKept('object.path', 'vehicle.path', 'ped.path');
  setLanguage(code);
  loadCatalogs();
  send('language', { code });
  if (getEditor().review) send('review');
};

/** Tools and world */

export const setTool = <K extends keyof Mode>(key: K, value: Mode[K]) => {
  patchEditor({ mode: { ...getEditor().mode, [key]: value } });
  send('tool', { key, value });
};

export const setView = (fields: Pick<Mode, 'far' | 'fog'>) => {
  patchEditor({ mode: { ...getEditor().mode, ...fields } });
  send('world', { ...fields });
};

export const setClock = (fields: Partial<Clock>) => {
  patchEditor({ clock: { ...getEditor().clock, ...fields } });
  send('world', { ...fields });
};

/** Chosen item */

export const patchItem = (fields: Partial<Item>) => {
  const { selection } = getEditor();
  if (!selection.item) return;
  patchEditor({ selection: { ...selection, item: { ...selection.item, ...fields } } });
};

/** The chosen items stop differing in what was just set on all of them. */
const settleMixed = (...names: string[]) => {
  const { selection } = getEditor();
  const mixed = { ...selection.mixed };
  names.forEach((name) => delete mixed[name]);
  patchEditor({ selection: { ...selection, mixed } });
};

export const setFields = (fields: Partial<Item>) => {
  patchItem(fields);
  settleMixed(...Object.keys(fields));
  send('set', { fields });
};

/** `false` takes the attribute out. */
export const setAttribute = (key: string, value: string | false) => {
  const attributes = { ...getEditor().selection.item?.attributes };
  if (value === false) delete attributes[key];
  else attributes[key] = value;

  patchItem({ attributes });
  settleMixed(`@${key}`);
  send('set', { fields: { attributes: { [key]: value } } });
};

export const setTransform = (
  key: TransformKey,
  value: number,
  change: { relative: boolean; amount?: number; done: boolean },
  even?: boolean
) => {
  const shared = change.relative && getEditor().selection.items > 1;
  send('number', { key, value: shared ? change.amount : value, relative: shared, even, done: change.done });
};
