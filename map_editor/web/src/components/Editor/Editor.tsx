import React from 'react';
import { useEditor } from '../../hooks/useEditor';
import { LeftPanel } from '../Left/LeftPanel';
import { RightPanel } from '../Right/RightPanel';
import { MenuBar } from './MenuBar';
import { LeftRail, RightRail } from './Rail';
import { StatusBar } from './StatusBar';
import { Toolbar } from './Toolbar';
import { useLayout, VIEW_ID } from './useLayout';

const GRID: React.CSSProperties = {
  gridTemplateColumns: '9.6rem var(--left) minmax(0, 1fr) var(--right) 9.9rem',
  gridTemplateRows: '6.6rem 5.8rem minmax(0, 1fr) 3.7rem',
  gridTemplateAreas: `
    "bar bar bar bar bar"
    "railL left tools right railR"
    "railL left view right railR"
    "railL status status status railR"
  `,
};

/** The bars and panels around the view of the game. */
export const Editor: React.FC = () => {
  const editing = useEditor((editor) => editor.status === 'edit');
  useLayout();

  return (
    <div className={`absolute inset-0 ${editing ? 'grid' : 'hidden'}`} style={GRID}>
      <MenuBar />
      <LeftRail />
      <LeftPanel />
      <Toolbar />
      <main id={VIEW_ID} className="[grid-area:view]" />
      <RightPanel />
      <RightRail />
      <StatusBar />
    </div>
  );
};
