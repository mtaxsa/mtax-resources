import React from 'react';
import type { IconName } from '../../data';
import { Icon } from './Icon';

interface RowProps {
  chosen?: boolean;
  className?: string;
  title?: string;
  onClick: (event: React.MouseEvent) => void;
  onMenu?: (event: React.MouseEvent) => void;
  children: React.ReactNode;
}

export const ListRow: React.FC<RowProps> = ({
  chosen,
  className = 'gap-10 pl-12',
  title,
  onClick,
  onMenu,
  children,
}) => {
  const tone = chosen
    ? 'bg-chosen text-dark group-focus/list:shadow-[inset_0_0_0_0.2rem_var(--color-brand)]'
    : 'hover:bg-raised';

  return (
    <div
      title={title}
      data-chosen={chosen || undefined}
      onClick={onClick}
      onContextMenu={onMenu}
      className={`group flex h-full items-center whitespace-nowrap rounded-sm pr-5 ${tone} ${className}`}
    >
      {children}
    </div>
  );
};

interface LabelProps {
  text: string;
  detail?: string | number;
  faded?: boolean;
}

export const RowLabel: React.FC<LabelProps> = ({ text, detail, faded }) => (
  <span className={`flex-1 overflow-hidden text-ellipsis ${faded ? 'opacity-45' : ''}`}>
    {text}
    {detail !== undefined && <RowDetail className="ml-9">{detail}</RowDetail>}
  </span>
);

export const RowDetail: React.FC<{ className?: string; children: React.ReactNode }> = ({
  className = '',
  children,
}) => <em className={`font-medium text-ink-faint group-data-chosen:text-dark-dim ${className}`}>{children}</em>;

interface MarkProps {
  icon: IconName;
  title: string;
  /** Stays visible without the mouse on the row. */
  on?: boolean;
  iconClassName?: string;
  onClick: (event: React.MouseEvent<HTMLButtonElement>) => void;
}

export const RowMark: React.FC<MarkProps> = ({
  icon,
  title,
  on,
  iconClassName = 'stroke-[1.7]',
  onClick,
}) => (
  <button
    title={title}
    onClick={(event) => {
      event.stopPropagation();
      onClick(event);
    }}
    className={`grid h-full w-28 flex-none place-items-center ${on ? '' : 'opacity-0 group-hover:opacity-55 hover:opacity-100!'}`}
  >
    <Icon name={icon} className={`size-18 ${iconClassName}`} />
  </button>
);
