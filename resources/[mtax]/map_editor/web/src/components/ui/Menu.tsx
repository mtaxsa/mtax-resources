import React, { useEffect, useRef } from 'react';
import type { IconName } from '../../data';
import { Icon } from './Icon';
import { openPopup, Popup, type Anchor } from './Popup';

export interface MenuItem {
  name: string;
  run: () => void;
  icon?: IconName;
  keys?: string;
  on?: boolean;
  danger?: boolean;
  disabled?: boolean;
}

export type MenuEntry = MenuItem | '-';

interface Props {
  anchor: Anchor;
  entries: MenuEntry[];
  /** The list of a choice field: as wide as the field and with a scrollbar. */
  choices?: boolean;
  close: () => void;
}

export const menuRow = 'flex min-h-34 w-full items-center gap-8 whitespace-nowrap rounded-sm pr-12 text-left';

const Menu: React.FC<Props> = ({ anchor, entries, choices, close }) => {
  const onRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    onRef.current?.scrollIntoView({ block: 'center' });
  }, []);

  const minWidth = choices && anchor instanceof HTMLElement ? anchor.offsetWidth : undefined;

  return (
    <Popup
      anchor={anchor}
      style={{ minWidth }}
      className={`p-6 ${choices ? 'max-h-440 overflow-y-auto' : 'min-w-300'}`}
    >
      {entries.map((entry, index) => {
        if (entry === '-') return <hr key={index} className="mx-4 my-6 h-px border-0 bg-line" />;

        const tone = entry.danger
          ? 'text-bad enabled:hover:bg-bad enabled:hover:text-dark'
          : 'enabled:hover:bg-chosen enabled:hover:text-dark';

        return (
          <button
            key={index}
            ref={choices && entry.on ? onRef : undefined}
            disabled={entry.disabled}
            onClick={() => {
              close();
              entry.run();
            }}
            className={`group ${menuRow} pl-6 ${tone}`}
          >
            <i className="grid w-24 flex-none place-items-center">
              {(entry.on || entry.icon) && (
                <Icon name={entry.on ? 'check' : entry.icon!} className="size-18 stroke-[1.7]" />
              )}
            </i>
            <span className="flex-1">{entry.name}</span>
            <kbd className="pl-30 text-sm text-ink-faint group-enabled:group-hover:text-dark-dim">{entry.keys}</kbd>
          </button>
        );
      })}
    </Popup>
  );
};

interface MenuOptions {
  choices?: boolean;
  onClose?: () => void;
}

export const openMenu = (anchor: Anchor, entries: MenuEntry[], { choices, onClose }: MenuOptions = {}) =>
  openPopup(anchor, (close) => <Menu anchor={anchor} entries={entries} choices={choices} close={close} />, onClose);
