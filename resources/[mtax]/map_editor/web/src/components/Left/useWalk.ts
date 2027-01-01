import { useRef, type KeyboardEvent, type RefObject } from 'react';
import { getEditor } from '../../hooks/useEditor';
import { useCalm } from '../../hooks/useCalm';
import { send } from '../../utils/fetchNui';
import { clamp } from '../../utils/misc';
import type { ListHandle } from '../ui/VirtualList';

/** Between one step and the next while the arrow is held. */
export const STEP_PACE = 140;

/** Standing still for this long counts as having stopped. */
export const REST_TIME = 1200;

/** Moves with ↑ and ↓ from the row `from`; returns whether the key was one of them. */
export const stepRows = (event: KeyboardEvent, total: number, from: number, go: (index: number) => void) => {
  const way = event.key === 'ArrowDown' ? 1 : event.key === 'ArrowUp' ? -1 : 0;
  if (way === 0 || event.ctrlKey || event.altKey) return false;

  const first = way > 0 ? 0 : total - 1;
  const to = from < 0 ? first : clamp(from + way, 0, total - 1);
  if (total > 0 && to !== from) go(to);
  return true;
};

interface WalkOptions<T> {
  rows: T[];
  list: RefObject<ListHandle>;
  keyOf: (row: T) => string | number;
  idsOf: (row: T) => number[];
  /** The row of the item chosen last. */
  isLead: (row: T, id: number | undefined) => boolean;
}

/** Walks through a list of map items, choosing each one in the game. */
export const useWalk = <T>({ rows, list, keyOf, idsOf, isLead }: WalkOptions<T>) => {
  const walked = useRef<{ key: string | number | null; at: number }>({ key: null, at: 0 });
  const choose = useCalm((ids: number[]) => send('choose', { ids, mode: 'set' }), STEP_PACE);

  const current = () => {
    const { key, at } = walked.current;
    const index = performance.now() - at < REST_TIME ? rows.findIndex((row) => keyOf(row) === key) : -1;
    if (index >= 0) return index;

    const { id } = getEditor().selection;
    return rows.findIndex((row) => isLead(row, id));
  };

  return (event: KeyboardEvent) =>
    stepRows(event, rows.length, current(), (index) => {
      walked.current = { key: keyOf(rows[index]), at: performance.now() };
      choose(idsOf(rows[index]));
      list.current?.reveal(index);
    });
};
