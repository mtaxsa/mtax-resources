import React from 'react';
import { Icon } from './Icon';

interface Props {
  label: string;
  /** `null` when the chosen items differ. */
  value: boolean | null | undefined;
  onChange: (value: boolean) => void;
}

export const Check: React.FC<Props> = ({ label, value, onChange }) => (
  <button
    onClick={() => onChange(value !== true)}
    className="group flex min-h-34 items-center gap-9 text-left leading-[1.2]"
  >
    <i
      className={`grid size-26 flex-none place-items-center rounded-md border border-line ${
        value ? 'bg-chosen text-dark' : 'bg-field group-hover:bg-field-hover'
      }`}
    >
      {value === null && <span className="h-3 w-12 bg-ink-dim" />}
      {value === true && <Icon name="check" className="size-18 stroke-[2.6]" />}
    </i>
    <span>{label}</span>
  </button>
);
