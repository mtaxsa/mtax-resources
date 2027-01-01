import React from 'react';
import type { IconName } from '../../data';
import { useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import type { LeftId, RightId } from '../types';
import { Icon } from '../ui/Icon';
import { withKeys } from './actions';
import { closeLeft, closeRight } from './changes';
import { runAction } from './commands';

interface Tab<T> {
  id: T;
  name: string;
  icon: IconName;
  action: string;
}

const leftTabs = (): Tab<LeftId>[] => [
  { id: 'scene', name: t('rail.scene'), icon: 'layers', action: 'modeScene' },
  { id: 'object', name: t('rail.objects'), icon: 'cube', action: 'modeObjects' },
  { id: 'vehicle', name: t('rail.vehicles'), icon: 'car', action: 'modeVehicles' },
  { id: 'ped', name: t('rail.people'), icon: 'person', action: 'modePeople' },
  { id: 'marks', name: t('rail.marks'), icon: 'marker', action: 'modeMarks' },
  { id: 'removed', name: t('rail.removed'), icon: 'wreck', action: 'modeRemoved' },
  { id: 'maps', name: t('rail.maps'), icon: 'folder', action: 'modeMaps' },
];

const rightTabs = (): Tab<RightId>[] => [
  { id: 'item', name: t('rail.item'), icon: 'cube', action: 'tabItem' },
  { id: 'arrange', name: t('rail.arrange'), icon: 'flat', action: 'tabArrange' },
  { id: 'repeat', name: t('rail.repeat'), icon: 'copy', action: 'tabRepeat' },
  { id: 'world', name: t('rail.world'), icon: 'sun', action: 'tabWorld' },
  { id: 'review', name: t('rail.review'), icon: 'check', action: 'tabReview' },
];

interface Props {
  tabs: Tab<string>[];
  opened: string;
  onClose: () => void;
  className: string;
}

const Rail: React.FC<Props> = ({ tabs, opened, onClose, className }) => {
  useEditor((editor) => editor.actions);

  return (
    <nav className={`flex flex-col bg-rail ${className}`}>
      {tabs.map((tab) => {
        const on = tab.id === opened;

        return (
          <button
            key={tab.id}
            title={t('rail.hint', { name: withKeys(tab.name, tab.action) })}
            onClick={() => (on ? onClose() : runAction(tab.action))}
            className={`flex h-70.5 flex-col items-center justify-center gap-7 text-sm leading-none hover:text-ink-bright ${
              on ? 'bg-panel text-ink-bright' : 'text-ink-dim'
            }`}
          >
            <Icon name={tab.icon} className={`size-25 stroke-[1.7] ${on ? 'text-brand' : ''}`} />
            <span>{tab.name}</span>
          </button>
        );
      })}
    </nav>
  );
};

export const LeftRail: React.FC = () => {
  const left = useEditor((editor) => editor.left);
  return <Rail tabs={leftTabs()} opened={left} onClose={closeLeft} className="[grid-area:railL]" />;
};

export const RightRail: React.FC = () => {
  const right = useEditor((editor) => editor.right);
  return <Rail tabs={rightTabs()} opened={right} onClose={closeRight} className="[grid-area:railR]" />;
};
