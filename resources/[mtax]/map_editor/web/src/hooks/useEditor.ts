import { useSyncExternalStore } from 'react';
import type {
  Action,
  Catalog,
  Clock,
  Hover,
  ItemRow,
  MapList,
  MapState,
  Mode,
  ModelKind,
  Preferences,
  Realm,
  Review,
  Selection,
  Status,
} from '../components/types';

export interface EditorState extends Preferences {
  status: Status;
  /** Changed in place; `itemsVersion` tells when to draw it again. */
  items: Map<number, ItemRow>;
  itemsVersion: number;
  selection: Selection;
  chosen: Set<number>;
  map: MapState;
  maps: MapList;
  mode: Mode;
  clock: Clock;
  realm: Realm;
  actions: Action[];
  actionById: Record<string, Action | undefined>;
  catalogs: Partial<Record<ModelKind, Catalog>>;
  hover: Hover | null;
  review: Review | null;
  swapping: boolean;
  /** What the panel that is about to open must do. */
  request: 'focus' | 'rename' | null;
}

export const EMPTY_SELECTION: Selection = { count: 0, items: 0, ids: [] };

let state: EditorState = {
  status: 'off',
  items: new Map(),
  itemsVersion: 0,
  selection: EMPTY_SELECTION,
  chosen: new Set(),
  map: { name: '', unsaved: false, counts: {}, others: 0, canUndo: false, canRedo: false, editors: 1 },
  maps: { names: [], current: '', autosave: '_autosave', recoverable: false },
  mode: {
    tool: 'move',
    step: 0.25,
    turnStep: 15,
    snapTo: 'steps',
    pivot: 'middle',
    speed: 30,
    sensitivity: 1,
    placing: '',
  },
  clock: { hour: 12, minute: 0, weather: 0, frozen: false },
  realm: { interior: 0, dimension: 0 },
  actions: [],
  actionById: {},
  catalogs: {},
  hover: null,
  review: null,
  swapping: false,
  request: null,
  favorites: { object: [], vehicle: [], ped: [] },
  recents: { object: [], vehicle: [], ped: [] },
  keepPlacing: false,
  left: 'scene',
  right: 'item',
  before: { left: 'scene', right: 'item' },
  scale: 0.75,
};

const listeners = new Set<() => void>();

const subscribe = (listener: () => void) => {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
};

export const getEditor = () => state;

export const patchEditor = (fields: Partial<EditorState>) => {
  state = { ...state, ...fields };
  listeners.forEach((listener) => listener());
};

/** `pick` must return a piece of the state as it is, never a new object. */
export const useEditor = <T,>(pick: (editor: EditorState) => T): T =>
  useSyncExternalStore(subscribe, () => pick(state));
