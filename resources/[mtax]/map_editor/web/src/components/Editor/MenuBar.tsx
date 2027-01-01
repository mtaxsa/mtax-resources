import React, { useRef, useState } from 'react';
import { getEditor, useEditor } from '../../hooks/useEditor';
import { nextLanguage, t, useLanguage } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { Icon } from '../ui/Icon';
import { IconButton } from '../ui/IconButton';
import { openMenu, type MenuEntry } from '../ui/Menu';
import { keysOf, nameOfAction, withKeys } from './actions';
import { changeLanguage, setTool } from './changes';
import { leaveEditor, runAction } from './commands';
import { actionEntry as entry } from './itemMenu';
import { waterPoints } from './water';

const DEFAULT_MARKS = {
  marker: { type: 'marker', scale: 1.5, attributes: { type: 'cylinder', color: '#ff74d7b4' } },
  pickup: { type: 'pickup', attributes: { type: 'health', amount: '100', respawn: '10000' } },
  blip: { type: 'blip', attributes: { icon: '0', size: '2', color: '#ff74d7ff' } },
  water: { type: 'water', points: waterPoints(20, 20) },
};

/** Named `menu.<id>`. */
const MENUS: Record<string, () => MenuEntry[]> = {
  file: () => [
    entry('new'),
    entry('open'),
    '-',
    entry('save'),
    entry('saveAs'),
    entry('saveCopy'),
    '-',
    entry('test'),
    { name: t('menu.leave_here'), run: () => leaveEditor(true) },
    entry('leave'),
  ],

  edit: () => {
    const { map, selection } = getEditor();
    const disabled = selection.count === 0;

    return [
      entry('undo', { disabled: !map.canUndo }),
      entry('redo', { disabled: !map.canRedo }),
      '-',
      entry('copy', { disabled }),
      entry('cut', { disabled }),
      entry('paste'),
      entry('pasteThere'),
      entry('duplicate', { disabled }),
      entry('delete', { disabled }),
      '-',
      entry('copyPlace', { disabled }),
      entry('copyBoth', { disabled }),
      entry('copyLine', { disabled }),
      '-',
      entry('rename', { disabled }),
      entry('group', { disabled: selection.items < 2 }),
      entry('ungroup', { disabled }),
      entry('lock', { disabled }),
      entry('hide', { disabled }),
      entry('showAll'),
    ];
  },

  select: () => [
    entry('all'),
    entry('none'),
    entry('invert'),
    entry('sameModel', { disabled: getEditor().selection.count === 0 }),
  ],

  insert: () => [
    entry('modeObjects', { name: t('menu.object'), icon: 'cube' }),
    entry('modeVehicles', { name: t('menu.vehicle'), icon: 'car' }),
    entry('modePeople', { name: t('menu.person'), icon: 'person' }),
    '-',
    { name: t('marks.marker'), icon: 'marker', run: () => send('place', DEFAULT_MARKS.marker) },
    { name: t('marks.pickup'), icon: 'pickup', run: () => send('place', DEFAULT_MARKS.pickup) },
    { name: t('marks.blip'), icon: 'blip', run: () => send('place', DEFAULT_MARKS.blip) },
    { name: t('marks.water'), icon: 'water', run: () => send('place', DEFAULT_MARKS.water) },
    '-',
    entry('modeMarks', { name: t('menu.more_marks') }),
  ],

  view: () => {
    const { map, mode, selection } = getEditor();

    return [
      entry('frame', { disabled: selection.count === 0 }),
      '-',
      entry('front'),
      entry('back'),
      entry('right'),
      entry('left'),
      entry('top'),
      '-',
      entry('sight'),
      entry('measure', { on: mode.measuring }),
      entry('isolate'),
      '-',
      entry('grid', { on: mode.grid }),
      entry('boxes', { on: mode.boxes }),
      entry('passThrough', { on: mode.passThrough }),
      entry('onlyMap', { on: mode.onlyMap }),
      { name: t('menu.ball'), on: mode.ball, run: () => setTool('ball', !mode.ball) },
      '-',
      entry('fog', { on: mode.fog }),
      entry('npcs', { on: map.npcs }),
      '-',
      entry('panels'),
      entry('smaller'),
      entry('bigger'),
    ];
  },

  help: () => [entry('help'), entry('search'), entry('shortcuts')],
};

const Menus: React.FC = () => {
  const [opened, setOpened] = useState('');
  const closeRef = useRef<(() => void) | null>(null);

  const open = (anchor: Element, id: string) => {
    closeRef.current?.();
    closeRef.current = openMenu(anchor, MENUS[id](), {
      onClose: () => {
        closeRef.current = null;
        setOpened('');
      },
    });
    setOpened(id);
  };

  return (
    <nav className="ml-6 flex flex-1 items-center self-stretch">
      {Object.keys(MENUS).map((id) => (
        <button
          key={id}
          onClick={(event) => open(event.currentTarget, id)}
          onPointerEnter={(event) => {
            if (opened && opened !== id) open(event.currentTarget, id);
          }}
          className={`h-40 rounded-md px-10 hover:bg-panel hover:text-ink-bright ${
            opened === id ? 'bg-panel text-ink-bright' : ''
          }`}
        >
          {t(`menu.${id}`)}
        </button>
      ))}
    </nav>
  );
};

const LanguageButton: React.FC = () => {
  const { code, name } = useLanguage().meta;

  return (
    <button
      title={t('language.tooltip', { language: name })}
      onClick={() => changeLanguage(nextLanguage().meta.code)}
      className="h-30 rounded-md bg-panel px-10 text-sm font-bold text-ink-dim hover:bg-raised hover:text-ink-bright"
    >
      {code.split('-')[0].toUpperCase()}
    </button>
  );
};

export const MenuBar: React.FC = () => {
  const map = useEditor((editor) => editor.map);
  useEditor((editor) => editor.actions);

  const testKeys = keysOf('test');
  const quick = (id: 'undo' | 'redo' | 'save', disabled?: boolean) => (
    <IconButton icon={id} title={withKeys(nameOfAction(id), id)} disabled={disabled} onClick={() => runAction(id)} />
  );

  return (
    <header className="flex items-center gap-16 bg-bar pl-17 [grid-area:bar]">
      <img src="./logo.png" alt="MTAX" className="h-40 max-w-none" />
      <strong className="text-xl text-ink-bright">Editor</strong>

      <Menus />

      <div className="flex gap-6">
        {quick('undo', !map.canUndo)}
        {quick('redo', !map.canRedo)}
        {quick('save')}
      </div>

      <span className="max-w-400 overflow-hidden text-ellipsis whitespace-nowrap px-10 text-ink-dim">
        {`${map.name || t('bar.unnamed')}${map.unsaved ? t('bar.unsaved') : ''}`}
      </span>

      <LanguageButton />

      <button
        title={t('bar.test_hint')}
        onClick={() => runAction('test')}
        className="flex items-center gap-11 self-stretch bg-linear-[90deg,rgb(238_130_192),rgb(242_165_111)] px-28 font-bold text-dark hover:brightness-108"
      >
        <Icon name="play" className="size-18 fill-current! stroke-[1.7]" />
        <span>{testKeys ? `${t('bar.test')} (${testKeys})` : t('bar.test')}</span>
      </button>
    </header>
  );
};
