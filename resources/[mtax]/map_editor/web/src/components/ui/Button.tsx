import React from 'react';
import type { IconName } from '../../data';
import { Icon } from './Icon';

const TONES = {
  plain: 'bg-raised enabled:hover:bg-lifted enabled:hover:text-ink-bright enabled:active:bg-field-active',
  primary: 'bg-chosen text-dark enabled:hover:bg-white',
  danger: 'bg-bad text-dark enabled:hover:bg-white',
};

const SIZES = {
  small: 'h-30 px-11 text-sm',
  tight: 'h-38 px-6',
  normal: 'h-38 px-11',
  tall: 'h-44 px-11',
};

interface Props {
  label: string;
  onClick: () => void;
  tone?: keyof typeof TONES;
  size?: keyof typeof SIZES;
  icon?: IconName;
  title?: string;
  disabled?: boolean;
  className?: string;
  /** Pressed by Enter in the dialog's field. */
  answer?: boolean;
}

export const Button: React.FC<Props> = ({
  label,
  onClick,
  tone = 'plain',
  size = 'normal',
  icon,
  title,
  disabled,
  className = '',
  answer,
}) => (
  <button
    data-answer={answer || undefined}
    title={title}
    disabled={disabled}
    onClick={onClick}
    className={`inline-flex min-w-0 items-center justify-center gap-9 whitespace-nowrap rounded-md font-bold ${TONES[tone]} ${SIZES[size]} ${className}`}
  >
    {icon && <Icon name={icon} />}
    <span className="overflow-hidden text-ellipsis">{label}</span>
  </button>
);
