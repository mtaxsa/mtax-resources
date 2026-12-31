import React, { useEffect } from 'react';
import { useLayers } from '../../hooks/useLayers';
import { announce } from '../../utils/focus';

/** Where the menus, popups and dialogs are drawn. */
export const Layers: React.FC = () => {
  const layers = useLayers();

  useEffect(announce, [layers]);

  return (
    <div className="pointer-events-none absolute inset-0">
      {layers.map((layer) => (
        <div key={layer.key} data-layer={layer.key} className="contents">
          {layer.node}
        </div>
      ))}
    </div>
  );
};
