import React from 'react';
import { getEditor, patchEditor } from '../../hooks/useEditor';
import { isBusy } from '../../hooks/useLayers';
import { showToast } from '../../hooks/useToasts';
import { t, tNodes } from '../../i18n';
import { send, sendFile } from '../../utils/fetchNui';
import type { LeftId, RightId } from '../types';
import { askDialog, openDialog } from '../ui/Dialog';
import { act } from './actions';
import { closeLeft, closeRight, openLeft, openRight, savePreferences, setScale } from './changes';
import { HelpDialog } from './HelpDialog';
import { NameDialog } from './NameDialog';
import { openSearch } from './SearchPopup';
import { ShortcutsDialog } from './ShortcutsDialog';

const SCALE_STEP = 0.05;

const LEFT_ACTIONS: Record<string, LeftId> = {
  modeScene: 'scene',
  modeObjects: 'object',
  modeVehicles: 'vehicle',
  modePeople: 'ped',
  modeMarks: 'marks',
  modeRemoved: 'removed',
  modeMaps: 'maps',
};

const RIGHT_ACTIONS: Record<string, RightId> = {
  tabItem: 'item',
  tabArrange: 'arrange',
  tabRepeat: 'repeat',
  tabWorld: 'world',
  tabReview: 'review',
};

/** What was waiting for the map to be saved. */
let afterSave: (() => void) | null = null;

/** The page action whose dialog is open. */
let openedBy = '';

export const forgetAfterSave = () => {
  afterSave = null;
};

export const runAfterSave = () => {
  if (!afterSave) return;
  const then = afterSave;
  afterSave = null;
  window.setTimeout(then, 0);
};

/** Files */

export const askName = (title: string, name: string, answer: string, then: (name: string) => void) => {
  let sent = false;

  openDialog(
    (close) => (
      <NameDialog
        title={title}
        name={name}
        answer={answer}
        close={close}
        onName={(clean) => {
          sent = true;
          then(clean);
        }}
      />
    ),
    () => {
      if (!sent) forgetAfterSave();
    }
  );
};

const save = () => {
  const { name } = getEditor().map;
  if (name) sendFile('save', name);
  else askName(t('file.save_title'), '', t('answer.save'), (typed) => sendFile('save', typed));
};

/** Asks about the unsaved changes before `then`. */
export const guarded = (title: string, then: () => void) => {
  const { map } = getEditor();
  if (!map.unsaved) {
    then();
    return;
  }

  askDialog(
    title,
    tNodes('file.changes', { name: <strong>{map.name || t('file.unnamed')}</strong> }),
    [
      { name: t('file.skip'), run: then },
      {
        name: t('file.save_first'),
        primary: true,
        run: () => {
          afterSave = then;
          window.setTimeout(save, 0);
        },
      },
    ]
  );
};

export const openMap = (name: string) => {
  const label = name === getEditor().maps.autosave ? t('file.autosave') : name;
  guarded(t('file.open', { name: label }), () => sendFile('open', name));
};

export const leaveEditor = (here: boolean) => guarded(t('file.leave'), () => send('leave', { here }));

export const askOverwrite = (kind: string, name: string) => {
  const what = kind === 'overwrite' ? 'save' : 'saveCopy';
  let answered = false;

  askDialog(
    t('file.exists'),
    tNodes('file.exists_text', { name: <strong>{name}</strong> }),
    [
      {
        name: t('file.other_name'),
        run: () => {
          answered = true;
          window.setTimeout(() => runAction(what === 'save' ? 'saveAs' : 'saveCopy'), 0);
        },
      },
      {
        name: t('file.replace'),
        primary: true,
        run: () => {
          answered = true;
          sendFile(what, name, true);
        },
      },
    ],
    () => {
      if (!answered) forgetAfterSave();
    }
  );
};

/** Page */

const resize = (amount: number) => {
  setScale(getEditor().scale + amount);
  savePreferences();
};

const rename = () => {
  openLeft('scene');

  const { selection, items } = getEditor();
  if (selection.ids.length === 0) showToast(t('file.choose_item'));
  else if (items.has(selection.id ?? 0)) patchEditor({ request: 'rename' });
};

const togglePanels = () => {
  const { left, right, before } = getEditor();

  if (left || right) {
    if (left) closeLeft();
    if (right) closeRight();
    patchEditor({ before: { left, right } });
    savePreferences();
    return;
  }

  if (before.left || !before.right) openLeft(before.left || 'scene');
  if (before.right || !before.left) openRight(before.right || 'item');
};

const PAGE_ACTIONS: Record<string, () => void> = {
  new: () => guarded(t('file.new'), () => sendFile('new')),
  open: () => openLeft('maps'),
  save,
  saveAs: () => askName(t('file.save_as'), getEditor().map.name, t('answer.save'), (name) => sendFile('save', name)),
  saveCopy: () => {
    const { name } = getEditor().map;
    askName(t('file.save_copy'), name ? t('file.copy_name', { name }) : '', t('file.save_copy_answer'), (typed) => sendFile('saveCopy', typed));
  },
  leave: () => leaveEditor(false),
  rename,
  panels: togglePanels,
  smaller: () => resize(-SCALE_STEP),
  bigger: () => resize(SCALE_STEP),
  search: () => openSearch(),
  shortcuts: () => {
    openDialog((close) => <ShortcutsDialog close={close} />, () => send('shortcut'));
  },
  help: () => {
    openDialog((close) => <HelpDialog close={close} />);
  },
};

/** Runs an action by its id: the page's own ones here, the rest in the client script. */
export const runAction = (id: string) => {
  if (LEFT_ACTIONS[id]) {
    openLeft(LEFT_ACTIONS[id]);
    if (['modeObjects', 'modeVehicles', 'modePeople'].includes(id)) patchEditor({ request: 'focus' });
    return;
  }

  if (RIGHT_ACTIONS[id]) {
    openRight(RIGHT_ACTIONS[id]);
    return;
  }

  if (!PAGE_ACTIONS[id]) {
    act(id);
    return;
  }

  PAGE_ACTIONS[id]();
  openedBy = isBusy() ? id : '';
};

export const isOpenedBy = (id: string) => isBusy() && openedBy === id;
