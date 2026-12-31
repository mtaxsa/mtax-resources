import React from 'react';
import { useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import type { Hover } from '../types';

const TONES = { world: 'text-warning', item: 'text-good', foreign: 'text-ink-dim' };

const ownerOf = ({ kind, owner }: Hover) => {
  if (kind === 'world') return t('hover.world');
  if (kind === 'item') return t('hover.item');
  return owner ? t('hover.resource', { owner }) : t('hover.foreign');
};

/** What the mouse, or the crosshair, is pointing at. */
export const HoverLabel: React.FC = () => {
  const hover = useEditor((editor) => editor.hover);
  const status = useEditor((editor) => editor.status);
  if (!hover || (status !== 'edit' && status !== 'sight')) return null;

  const details = [
    hover.label !== hover.name && hover.label,
    hover.model > 0 && String(hover.model),
    ownerOf(hover),
    `${hover.distance} m`,
  ];

  const place =
    status === 'edit'
      ? 'bottom-53 left-[calc(var(--left)+9.6rem)] right-[calc(var(--right)+9.9rem)]'
      : 'inset-x-0 top-[calc(50%+4.6rem)]';

  return (
    <div
      className={`pointer-events-none absolute mx-auto flex w-max max-w-900 flex-col items-center rounded-lg bg-glass px-18 py-8 ${place}`}
    >
      <strong className={`text-lg ${TONES[hover.kind]}`}>{hover.name}</strong>
      <span className="text-sm text-ink-dim">{details.filter(Boolean).join('  ·  ')}</span>
    </div>
  );
};
