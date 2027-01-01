import React from 'react';

interface Props {
  title: string;
  detail?: string;
  children: React.ReactNode;
}

export const TabTitle: React.FC<Omit<Props, 'children'>> = ({ title, detail }) => (
  <header className="flex flex-none items-baseline justify-between gap-10">
    <strong className="text-ink-bright">{title}</strong>
    <span className="overflow-hidden text-ellipsis whitespace-nowrap text-ink-dim">{detail}</span>
  </header>
);

export const TabBody: React.FC<{ children: React.ReactNode }> = ({ children }) => (
  <div className="flex h-full flex-col gap-8 overflow-y-auto pb-20 pl-17 pr-18 pt-15">{children}</div>
);

export const Tab: React.FC<Props> = ({ title, detail, children }) => (
  <TabBody>
    <TabTitle title={title} detail={detail} />
    {children}
  </TabBody>
);
