import { byName, plain, wordsOf } from '../../utils/text';
import type { ItemRow, ModelKind } from '../types';

export type SceneFilter = 'all' | 'marks' | ModelKind;

export interface GroupRow {
  kind: 'group';
  key: string;
  name: string;
  ids: number[];
  open: boolean;
  hidden: boolean;
  locked: boolean;
}

export interface SingleRow {
  kind: 'item';
  key: string;
  item: ItemRow;
  ids: number[];
  inside: boolean;
  hidden: boolean;
  locked: boolean;
}

export type SceneRow = GroupRow | SingleRow;

const MARKS = ['pickup', 'marker', 'blip', 'water'];

export const groupKey = (name: string) => `g${name}`;
export const itemKey = (id: number) => `i${id}`;

const matches = (item: ItemRow, filter: SceneFilter, words: string[]) => {
  if (item.type === 'removal') return false;
  if (filter === 'marks' && !MARKS.includes(item.type)) return false;
  if (filter !== 'marks' && filter !== 'all' && item.type !== filter) return false;
  if (words.length === 0) return true;

  const text = plain(`${item.name} ${item.label} ${item.model} ${item.group}`);
  return words.every((word) => text.includes(word));
};

const singleRow = (item: ItemRow, inside: boolean): SingleRow => ({
  kind: 'item',
  key: itemKey(item.id),
  item,
  ids: [item.id],
  inside,
  hidden: item.hidden,
  locked: item.locked,
});

/** Groups by name with their items below, then the items without a group. */
export const buildSceneRows = (
  items: Iterable<ItemRow>,
  query: string,
  filter: SceneFilter,
  closed: Set<string>
): SceneRow[] => {
  const words = wordsOf(query);
  const loose: ItemRow[] = [];
  const groups = new Map<string, ItemRow[]>();

  for (const item of items) {
    if (!matches(item, filter, words)) continue;

    const members = groups.get(item.group);
    if (!item.group) loose.push(item);
    else if (members) members.push(item);
    else groups.set(item.group, [item]);
  }

  const byId = (a: ItemRow, b: ItemRow) => a.id - b.id;
  const rows: SceneRow[] = [];

  for (const name of [...groups.keys()].sort(byName)) {
    const members = groups.get(name)!.sort(byId);
    const open = !closed.has(name) || words.length > 0;

    rows.push({
      kind: 'group',
      key: groupKey(name),
      name,
      ids: members.map((item) => item.id),
      open,
      hidden: members.every((item) => item.hidden),
      locked: members.every((item) => item.locked),
    });

    if (open) rows.push(...members.map((item) => singleRow(item, true)));
  }

  return [...rows, ...loose.sort(byId).map((item) => singleRow(item, false))];
};
