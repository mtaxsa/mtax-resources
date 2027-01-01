import { createContext, useContext } from 'react';
import { EMPTY_SELECTION } from '../../hooks/useEditor';
import type { Item, Selection } from '../types';

export const SelectionContext = createContext<Selection>(EMPTY_SELECTION);

/** The chosen items, for the fields of the item tab. */
export const useSelection = () => {
  const selection = useContext(SelectionContext);
  const item = selection.item as Item;
  const many = selection.count > 1;
  const isMixed = (key: string) => many && Boolean(selection.mixed?.[key]);

  return {
    selection,
    item,
    many,
    isMixed,
    /** `null` when the chosen items differ. */
    field: <K extends keyof Item>(key: K) => (isMixed(key) ? null : item[key]),
    attribute: (key: string) => (isMixed(`@${key}`) ? null : item.attributes[key]),
  };
};
