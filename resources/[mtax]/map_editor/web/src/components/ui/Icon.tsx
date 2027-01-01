import React from 'react';
import { ICONS, type IconName } from '../../data';

interface Props {
  name: IconName;
  className?: string;
}

export const Icon: React.FC<Props> = ({ name, className = 'size-20 stroke-[1.7]' }) => (
  <svg
    viewBox="0 0 24 24"
    className={`flex-none fill-none stroke-current ${className}`}
    strokeLinecap="round"
    strokeLinejoin="round"
  >
    <path d={ICONS[name]} />
  </svg>
);
