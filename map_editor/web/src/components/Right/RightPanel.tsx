import React from 'react';
import { useEditor } from '../../hooks/useEditor';
import type { RightId } from '../types';
import { ArrangeTab } from './ArrangeTab';
import { ItemTab } from './ItemTab';
import { RepeatTab } from './RepeatTab';
import { ReviewTab } from './ReviewTab';
import { WorldTab } from './WorldTab';

const TABS: Record<RightId, React.ReactNode> = {
  item: <ItemTab />,
  arrange: <ArrangeTab />,
  repeat: <RepeatTab />,
  world: <WorldTab />,
  review: <ReviewTab />,
};

export const RightPanel: React.FC = () => {
  const right = useEditor((editor) => editor.right);
  if (!right) return null;

  return (
    <aside className="min-h-0 min-w-0 overflow-hidden bg-panel [grid-area:right]">{TABS[right]}</aside>
  );
};
