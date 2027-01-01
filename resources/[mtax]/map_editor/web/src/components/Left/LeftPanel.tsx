import React from 'react';
import { useEditor } from '../../hooks/useEditor';
import type { LeftId } from '../types';
import { CatalogPanel } from './CatalogPanel';
import { MapsPanel } from './MapsPanel';
import { MarksPanel } from './MarksPanel';
import { RemovedPanel } from './RemovedPanel';
import { ScenePanel } from './ScenePanel';

const PANELS: Record<LeftId, React.ReactNode> = {
  scene: <ScenePanel />,
  object: <CatalogPanel kind="object" />,
  vehicle: <CatalogPanel kind="vehicle" />,
  ped: <CatalogPanel kind="ped" />,
  marks: <MarksPanel />,
  removed: <RemovedPanel />,
  maps: <MapsPanel />,
};

export const LeftPanel: React.FC = () => {
  const left = useEditor((editor) => editor.left);
  if (!left) return null;

  return (
    <aside className="min-h-0 min-w-0 overflow-hidden bg-panel px-10 pb-12 pt-15 [grid-area:left]">
      {PANELS[left] ?? PANELS.scene}
    </aside>
  );
};
