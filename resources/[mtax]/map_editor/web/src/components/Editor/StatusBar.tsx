import React from 'react';
import { useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { count, countOf } from '../../utils/text';
import type { Kind, MapState } from '../types';
import { Hints } from './Hints';

const ORDER: Kind[] = ['object', 'vehicle', 'ped', 'pickup', 'marker', 'blip', 'water', 'removal'];

const describe = (map: MapState, chosen: number) => {
  const parts = ORDER.filter((kind) => map.counts[kind]).map((kind) => countOf(map.counts[kind]!, kind));
  if (map.others > 0) parts.push(t('status.others', { count: map.others }));

  return [
    parts.join(', ') || t('status.empty'),
    chosen > 1 && t('status.chosen', { count: count(chosen) }),
    map.editors > 1 && t('status.editors', { count: map.editors }),
  ]
    .filter(Boolean)
    .join('  ·  ');
};

export const StatusBar: React.FC = () => {
  const map = useEditor((editor) => editor.map);
  const chosen = useEditor((editor) => editor.selection.count);

  return (
    <footer className="flex items-center justify-between gap-30 overflow-hidden whitespace-nowrap bg-bar px-15 text-sm text-ink-dim [grid-area:status]">
      <span className="overflow-hidden text-ellipsis">{describe(map, chosen)}</span>
      <Hints className="flex flex-none gap-26 narrow:[&>span:nth-child(n+4)]:hidden" keyClassName="font-medium" />
    </footer>
  );
};
