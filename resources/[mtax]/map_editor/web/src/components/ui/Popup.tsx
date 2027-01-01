import React, { useLayoutEffect, useRef } from 'react';
import { openLayer } from '../../hooks/useLayers';

const MARGIN = 6;
const GAP = 4;

export interface Point {
  x: number;
  y: number;
}

export type Anchor = Element | Point;

interface Props {
  anchor: Anchor;
  /** Around `anchor.x` instead of starting there. */
  centered?: boolean;
  className?: string;
  style?: React.CSSProperties;
  children: React.ReactNode;
}

const boxOf = (anchor: Anchor) => {
  if (anchor instanceof Element) return anchor.getBoundingClientRect();
  return { left: anchor.x, top: anchor.y, bottom: anchor.y };
};

const placeOf = (node: HTMLElement, anchor: Anchor, centered?: boolean): Point => {
  const { offsetWidth: width, offsetHeight: height } = node;
  const box = boxOf(anchor);
  if (centered) return { x: box.left - width / 2, y: box.bottom + GAP };

  return {
    x: box.left + width > window.innerWidth - MARGIN ? Math.max(MARGIN, window.innerWidth - width - MARGIN) : box.left,
    y:
      box.bottom + GAP + height > window.innerHeight - MARGIN
        ? Math.max(MARGIN, box.top - height - GAP)
        : box.bottom + GAP,
  };
};

export const Popup: React.FC<Props> = ({ anchor, centered, className = 'p-6', style, children }) => {
  const ref = useRef<HTMLDivElement>(null);

  useLayoutEffect(() => {
    const node = ref.current;
    if (!node) return;

    const place = placeOf(node, anchor, centered);
    node.style.left = `${place.x}px`;
    node.style.top = `${place.y}px`;
  }, [anchor, centered]);

  return (
    <div
      ref={ref}
      style={style}
      className={`pointer-events-auto absolute z-2 rounded-lg border border-line bg-raised shadow-[0_1rem_3rem_rgb(0_0_0/0.5)] ${className}`}
    >
      {children}
    </div>
  );
};

export const openPopup = (
  anchor: Anchor,
  render: (close: () => void) => React.ReactNode,
  onClose?: () => void
) => openLayer(render, { anchor: anchor instanceof Element ? anchor : null, onClose });
