import React from 'react';
import type { IconName } from '../../data';
import { Icon } from './Icon';

interface Props {
  icon: IconName;
  title: string;
  onClick: (event: React.MouseEvent<HTMLButtonElement>) => void;
  disabled?: boolean;
  className?: string;
  iconClassName?: string;
}

export const IconButton: React.FC<Props> = ({
  icon,
  title,
  onClick,
  disabled,
  className = 'size-36',
  iconClassName,
}) => (
  <button
    title={title}
    disabled={disabled}
    onClick={onClick}
    className={`inline-flex flex-none items-center justify-center rounded-md enabled:hover:bg-raised enabled:hover:text-ink-bright ${className}`}
  >
    <Icon name={icon} className={iconClassName} />
  </button>
);
