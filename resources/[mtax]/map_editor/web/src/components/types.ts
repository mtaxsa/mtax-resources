export type ModelKind = 'object' | 'vehicle' | 'ped';
export type Kind = ModelKind | 'pickup' | 'marker' | 'blip' | 'water' | 'removal';

export type LeftId = 'scene' | ModelKind | 'marks' | 'removed' | 'maps';
export type RightId = 'item' | 'arrange' | 'repeat' | 'world' | 'review';

export type Status = 'off' | 'edit' | 'sight' | 'test';
export type Axis = 'x' | 'y' | 'z';
export type Rgb = [number, number, number];

export interface Choice<T> {
  value: T;
  name: string;
}

export interface ItemRow {
  id: number;
  type: Kind;
  name: string;
  label: string;
  model: number;
  group: string;
  locked: boolean;
  hidden: boolean;
}

export type TransformKey = 'x' | 'y' | 'z' | 'rx' | 'ry' | 'rz' | 'sx' | 'sy' | 'sz';
export type Attributes = Record<string, string | undefined>;

export interface Item extends Record<TransformKey, number> {
  type: Kind;
  name: string;
  label: string;
  typeName: string;
  model?: number;
  group: string;
  locked?: boolean;
  interior: number;
  dimension: number;
  attributes: Attributes;
  points?: number[][];
}

export interface Selection {
  count: number;
  items: number;
  ids: number[];
  kind?: 'item' | 'world' | 'foreign';
  id?: number;
  item?: Item;
  size?: number[];
  mixed?: Record<string, boolean>;
}

export interface MapState {
  name: string;
  unsaved: boolean;
  counts: Partial<Record<Kind, number>>;
  others: number;
  canUndo: boolean;
  canRedo: boolean;
  editors: number;
  npcs?: boolean;
}

export interface MapList {
  names: string[];
  current: string;
  autosave: string;
  recoverable: boolean;
}

export interface Mode {
  tool: string;
  step: number;
  turnStep: number;
  snapTo: string;
  pivot: string;
  speed: number;
  sensitivity: number;
  placing: string;
  axis?: string;
  far?: number;
  fog?: boolean;
  own?: boolean;
  snap?: boolean;
  slide?: boolean;
  lean?: boolean;
  sight?: boolean;
  passThrough?: boolean;
  onlyMap?: boolean;
  boxes?: boolean;
  grid?: boolean;
  ball?: boolean;
  measuring?: boolean;
  looking?: boolean;
  fresh?: boolean;
  holding?: boolean;
}

export interface Clock {
  hour: number;
  minute: number;
  weather: number;
  frozen: boolean;
}

export interface Realm {
  interior: number;
  dimension: number;
}

export interface Action {
  id: string;
  name: string;
  group: string;
  keys: string[];
}

export interface ModelEntry {
  id: number;
  name: string;
  key: string;
  registered?: boolean;
}

export interface Folder {
  name: string;
  list: ModelEntry[];
  parts: Folder[];
  parent?: Folder;
}

export interface Catalog {
  list: ModelEntry[];
  byId: Map<number, ModelEntry>;
  folders: Folder[];
}

export interface CatalogPayload {
  registered?: LuaList<{ id: number; name: string }>;
  stock?: LuaList<{ id: number; name: string }>;
}

export interface Preferences {
  favorites: Record<ModelKind, number[]>;
  recents: Record<ModelKind, number[]>;
  keepPlacing: boolean;
  left: LeftId | '';
  right: RightId | '';
  before: { left: LeftId | ''; right: RightId | '' };
  scale: number;
}

export interface EnterPayload {
  language?: string;
  actions: LuaList<Omit<Action, 'keys'> & { keys?: LuaList<string> }>;
  preferences?: Partial<Preferences>;
  objects?: CatalogPayload;
  vehicles?: CatalogPayload;
  people?: CatalogPayload;
  clock?: Partial<Clock>;
  interior: number;
  dimension: number;
}

export interface Hover {
  name?: string;
  label: string;
  kind: 'item' | 'world' | 'foreign';
  owner: string;
  model: number;
  distance: number;
}

export interface Issue {
  id: number;
  kind: string;
  name: string;
  text: string;
}

export interface Review {
  total: number;
  issues: Issue[];
}

/** An empty Lua table arrives as `[]` or `{}`, and one with holes as an object. */
export type LuaList<T> = T[] | Record<string, T>;

export const asArray = <T,>(list?: LuaList<T> | null): T[] => Object.values(list ?? {});
