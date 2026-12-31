import { useRef } from 'react';
import { EMPTY_SELECTION, getEditor, patchEditor } from '../../hooks/useEditor';
import { closeAllLayers } from '../../hooks/useLayers';
import { useNuiEvent } from '../../hooks/useNuiEvent';
import { showToast, type ToastKind } from '../../hooks/useToasts';
import { setLanguage } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { escape, leaveField } from '../../utils/focus';
import {
  asArray,
  type Action,
  type CatalogPayload,
  type EnterPayload,
  type Hover,
  type Issue,
  type Item,
  type ItemRow,
  type LeftId,
  type LuaList,
  type MapList,
  type MapState,
  type Mode,
  type Preferences,
  type RightId,
  type Selection,
} from '../types';
import { loadCatalogs } from './catalogs';
import { closeLeft, closeRight, openLeft, openRight, setScale } from './changes';
import { askOverwrite, forgetAfterSave, isOpenedBy, runAction, runAfterSave } from './commands';
import { openItemMenu } from './itemMenu';

const SCALE_USUAL = 0.75;
const ITEMS_PACE = 30;

const LEFT_IDS: LeftId[] = ['scene', 'object', 'vehicle', 'ped', 'marks', 'removed', 'maps'];
const RIGHT_IDS: RightId[] = ['item', 'arrange', 'repeat', 'world', 'review'];

const setActions = (list: EnterPayload['actions']) => {
  const actions: Action[] = asArray(list).map((action) => ({ ...action, keys: asArray(action.keys) }));
  patchEditor({
    actions,
    actionById: Object.fromEntries(actions.map((action) => [action.id, action])),
  });
};

const readModels = (lists?: Partial<Preferences['favorites']>) => {
  const read = (list?: LuaList<number>) => asArray(list).filter((id) => typeof id === 'number');
  return { object: read(lists?.object), vehicle: read(lists?.vehicle), ped: read(lists?.ped) };
};

const readPreferences = (saved: Partial<Preferences>) => {
  patchEditor({
    favorites: readModels(saved.favorites),
    recents: readModels(saved.recents),
    keepPlacing: saved.keepPlacing === true,
    left: saved.left ?? 'scene',
    right: saved.right ?? 'item',
    before: { ...getEditor().before, ...saved.before },
  });
  setScale(typeof saved.scale === 'number' ? saved.scale : SCALE_USUAL);
};

/** The panels that were open the last time; an unknown one opens the first. */
const openSavedPanels = ({ left, right }: Partial<Preferences>) => {
  if (left === '') closeLeft();
  else openLeft(LEFT_IDS.find((id) => id === left) ?? 'scene');

  if (right === '') closeRight();
  else openRight(RIGHT_IDS.find((id) => id === right) ?? 'item');
};

const readItem = (item: Item): Item => ({
  ...item,
  attributes: Array.isArray(item.attributes) ? {} : item.attributes ?? {},
  points: item.points && asArray<LuaList<number>>(item.points).map((point) => asArray(point)),
});

/** What the client scripts send to the page. */
export const useMessages = () => {
  const itemsTimer = useRef(0);

  useNuiEvent<EnterPayload>('enter', (data) => {
    const { items, clock } = getEditor();
    const preferences = data.preferences ?? {};
    items.clear();

    setLanguage(data.language);
    setActions(data.actions);
    readPreferences(preferences);
    patchEditor({
      status: 'edit',
      itemsVersion: getEditor().itemsVersion + 1,
      selection: EMPTY_SELECTION,
      chosen: new Set(),
      swapping: false,
      clock: { ...clock, ...data.clock },
      realm: { interior: data.interior, dimension: data.dimension },
    });
    loadCatalogs({ object: data.objects, vehicle: data.vehicles, ped: data.people });
    openSavedPanels(preferences);
    send('attention', { busy: false, typing: false });
  });

  useNuiEvent('leave', () => {
    closeAllLayers();
    patchEditor({ status: 'off', hover: null });
  });

  useNuiEvent<{ on: boolean }>('testing', ({ on }) => {
    leaveField();
    closeAllLayers();
    patchEditor({ status: on ? 'test' : 'edit', hover: null });
    if (!on) send('attention', { busy: false, typing: false });
  });

  useNuiEvent<Partial<MapState>>('state', (data) => {
    const map = { ...getEditor().map, ...data };
    if (Array.isArray(map.counts)) map.counts = {};
    patchEditor({ map });
    if (!map.unsaved) runAfterSave();
  });

  useNuiEvent<Omit<MapList, 'names'> & { names?: LuaList<string> }>('maps', (data) => {
    patchEditor({
      maps: {
        names: asArray(data.names),
        current: data.current,
        autosave: data.autosave,
        recoverable: data.recoverable === true,
      },
    });
  });

  useNuiEvent<{ rows?: LuaList<ItemRow>; gone?: LuaList<number>; reset?: boolean }>('items', (data) => {
    const { items } = getEditor();
    if (data.reset) items.clear();
    asArray(data.gone).forEach((id) => items.delete(id));
    asArray(data.rows).forEach((row) => items.set(row.id, row));

    if (itemsTimer.current) return;
    itemsTimer.current = window.setTimeout(() => {
      itemsTimer.current = 0;
      patchEditor({ itemsVersion: getEditor().itemsVersion + 1 });
    }, ITEMS_PACE);
  });

  useNuiEvent<Selection>('selection', (data) => {
    const { swapping, left } = getEditor();
    const ids = asArray(data.ids);

    patchEditor({
      selection: {
        ...data,
        items: data.items ?? 0,
        ids,
        size: data.size && asArray(data.size),
        item: data.item && readItem(data.item),
      },
      chosen: new Set(ids),
      swapping: swapping && data.item?.type === left,
    });
  });

  useNuiEvent<Partial<Item>>('live', (data) => {
    const { selection } = getEditor();
    if (selection.item) patchEditor({ selection: { ...selection, item: { ...selection.item, ...data } } });
  });

  useNuiEvent<Mode>('mode', (mode) => {
    const { mode: before, status } = getEditor();
    const changed = mode.sight !== before.sight || (status === 'sight') !== mode.sight;
    patchEditor({ mode, status: changed ? (mode.sight ? 'sight' : 'edit') : status });
  });

  useNuiEvent<Hover>('hover', (data) => patchEditor({ hover: data?.name ? data : null }));

  useNuiEvent<{ text: string; kind?: ToastKind }>('toast', ({ text, kind }) => {
    if (kind === 'error') forgetAfterSave();
    showToast(text, kind);
  });

  useNuiEvent<{ x: number; y: number; kind: string }>('menu', ({ x, y, kind }) =>
    openItemMenu({ x: x * window.innerWidth, y: y * window.innerHeight }, kind)
  );

  useNuiEvent<{ id: string }>('action', ({ id }) => runAction(id));

  useNuiEvent<{ id: string }>('hurry', ({ id }) => {
    const again = isOpenedBy(id);
    leaveField();
    closeAllLayers();
    if (!again) window.setTimeout(() => runAction(id), 0);
  });

  useNuiEvent<{ list: EnterPayload['actions'] }>('shortcuts', ({ list }) => setActions(list));

  useNuiEvent<{ total: number; issues?: LuaList<Issue> }>('review', ({ total, issues }) =>
    patchEditor({ review: { total, issues: asArray(issues) } })
  );

  useNuiEvent<{ kind: string; name: string }>('ask', ({ kind, name }) => askOverwrite(kind, name));

  /** Their names come from the client script, so they arrive again in the new language. */
  useNuiEvent<CatalogPayload>('people', (ped) => loadCatalogs({ ped }));

  useNuiEvent('escape', escape);
};
