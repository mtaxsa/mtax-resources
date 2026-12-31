import React from 'react';

interface SectionProps {
  title: string;
  /** Without the line on top. */
  first?: boolean;
  className?: string;
  children: React.ReactNode;
}

export const Section: React.FC<SectionProps> = ({ title, first, className = 'pb-15', children }) => (
  <section className={`flex flex-none flex-col gap-8 ${first ? '' : 'border-t border-line pt-15'} ${className}`}>
    <h3 className="font-bold text-ink-bright">{title}</h3>
    {children}
  </section>
);

interface LineProps {
  label: string;
  narrow?: boolean;
  children: React.ReactNode;
}

export const Line: React.FC<LineProps> = ({ label, narrow, children }) => (
  <div className="flex min-h-38 flex-none items-center">
    <label
      className={`flex-none overflow-hidden text-ellipsis pr-10 text-ink-dim ${narrow ? 'w-94' : 'w-124'}`}
    >
      {label}
    </label>
    <div className="flex min-w-0 flex-1 items-center gap-6">{children}</div>
  </div>
);

export const Label: React.FC<{ className?: string; children: React.ReactNode }> = ({ className = '', children }) => (
  <label className={`block text-ink-dim ${className}`}>{children}</label>
);

export const Note: React.FC<{ className?: string; children: React.ReactNode }> = ({ className = '', children }) => (
  <p className={`flex-none text-sm text-ink-dim ${className}`}>{children}</p>
);

const COLUMNS = { 2: 'grid-cols-2', 3: 'grid-cols-3', 4: 'grid-cols-4' };

interface ColumnsProps {
  count: keyof typeof COLUMNS;
  className?: string;
  children: React.ReactNode;
}

export const Columns: React.FC<ColumnsProps> = ({ count, className = 'gap-6', children }) => (
  <div className={`grid flex-none ${COLUMNS[count]} ${className}`}>{children}</div>
);

interface ChipProps {
  on: boolean;
  onClick: () => void;
  title?: string;
  className?: string;
  children: React.ReactNode;
}

export const Chip: React.FC<ChipProps> = ({ on, onClick, title, className = 'px-8.5', children }) => (
  <button
    title={title}
    onClick={onClick}
    className={`h-32 rounded-md text-sm ${on ? 'bg-chosen text-dark' : 'bg-raised hover:bg-lifted hover:text-ink-bright'} ${className}`}
  >
    {children}
  </button>
);
