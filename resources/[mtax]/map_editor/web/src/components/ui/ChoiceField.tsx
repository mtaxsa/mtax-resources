import React, { useState } from 'react';
import { t } from '../../i18n';
import type { Choice } from '../types';
import { fieldClass } from './field';
import { Icon } from './Icon';
import { openMenu } from './Menu';

interface Props<T> {
  /** `null` when the chosen items differ. */
  value: T | null;
  choices: readonly Choice<T>[];
  onChange: (value: T) => void;
}

export const ChoiceField = <T extends string | number>({ value, choices, onChange }: Props<T>) => {
  const [active, setActive] = useState(false);
  const found = choices.find((choice) => choice.value === value);

  const open = (event: React.MouseEvent<HTMLButtonElement>) => {
    setActive(true);
    openMenu(
      event.currentTarget,
      choices.map((choice) => ({
        name: choice.name,
        on: choice.value === value,
        run: () => onChange(choice.value),
      })),
      { choices: true, onClose: () => setActive(false) }
    );
  };

  return (
    <button onClick={open} className={`${fieldClass({ active })} justify-between gap-6 pl-10 pr-9 text-left`}>
      <span className="overflow-hidden text-ellipsis whitespace-nowrap">
        {found?.name ?? (value === null ? t('ui.various') : String(value))}
      </span>
      <Icon name="down" className="size-17 stroke-[1.7] text-ink-dim" />
    </button>
  );
};
