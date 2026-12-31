import { getEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import type { ModelKind } from '../types';
import { openMenu, type MenuEntry, type MenuItem } from '../ui/Menu';
import type { Point } from '../ui/Popup';
import { keysOf, nameOfAction } from './actions';
import { openLeft, startSwapping } from './changes';
import { runAction } from './commands';

export const isModelKind = (kind?: string): kind is ModelKind =>
  kind === 'object' || kind === 'vehicle' || kind === 'ped';

export const actionEntry = (id: string, extra: Partial<MenuItem> = {}): MenuItem => ({
  name: nameOfAction(id),
  keys: keysOf(id),
  run: () => runAction(id),
  ...extra,
});

const entriesFor = (kind: string): MenuEntry[] => {
  const { selection } = getEditor();
  const lead = selection.item;

  if (kind === 'none' && selection.count === 0) {
    return [
      actionEntry('paste'),
      '-',
      actionEntry('modeObjects', { name: t('menu.place_object') }),
      actionEntry('all'),
      actionEntry('showAll'),
      '-',
      actionEntry('sight'),
    ];
  }

  if (kind === 'world') {
    return [
      actionEntry('delete', { name: t('menu.remove') }),
      { name: t('menu.bring'), run: () => send('bring') },
      '-',
      actionEntry('copy'),
      actionEntry('duplicate'),
      actionEntry('frame'),
      '-',
      actionEntry('copyPlace'),
      actionEntry('copyBoth'),
      actionEntry('copyLine'),
      '-',
      { name: t('menu.clear_around'), run: () => openLeft('removed') },
    ];
  }

  if (kind === 'removal' || lead?.type === 'removal') {
    return [
      { name: t('menu.give_back'), run: () => send('restore', { ids: getEditor().selection.ids }) },
      actionEntry('frame'),
      actionEntry('copyPlace'),
    ];
  }

  const type = lead?.type;
  const swap: MenuEntry[] = isModelKind(type) ? [{ name: t('menu.swap'), run: () => startSwapping(type) }] : [];

  return [
    actionEntry('duplicate'),
    actionEntry('copy'),
    actionEntry('cut'),
    actionEntry('paste'),
    '-',
    actionEntry('copyPlace'),
    actionEntry('copyBoth'),
    actionEntry('copyLine'),
    '-',
    actionEntry('frame'),
    actionEntry('drop'),
    actionEntry('level'),
    ...swap,
    actionEntry('sameModel'),
    '-',
    actionEntry('rename'),
    actionEntry('group', { disabled: selection.items < 2 }),
    actionEntry('ungroup', { disabled: !lead?.group }),
    actionEntry('lock', { name: lead?.locked ? t('item.unlock') : t('item.lock') }),
    actionEntry('hide', { name: t('item.hide') }),
    '-',
    actionEntry('delete', { name: t('answer.delete'), danger: true }),
  ];
};

export const openItemMenu = (at: Point, kind: string) => {
  openMenu(at, entriesFor(kind));
};
