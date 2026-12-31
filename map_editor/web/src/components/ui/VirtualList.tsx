import React, { forwardRef, useImperativeHandle, useLayoutEffect, useRef, useState } from 'react';

const ROW_REM = 3.15;
const SPARE_ROWS = 4;

export interface ListHandle {
  focus: () => void;
  /** Scrolls the least needed to show the row. */
  reveal: (index: number) => void;
  scrollTo: (top: number) => void;
  scrollTop: () => number;
}

interface Props<T> {
  rows: T[];
  keyOf: (row: T, index: number) => React.Key;
  draw: (row: T, index: number) => React.ReactNode;
  empty: React.ReactNode;
  /** Returns whether the key was used. */
  onKey?: (event: React.KeyboardEvent) => boolean;
}

const rowHeight = () => ROW_REM * parseFloat(getComputedStyle(document.documentElement).fontSize) || 30;

const Inner = <T,>({ rows, keyOf, draw, empty, onKey }: Props<T>, handle: React.Ref<ListHandle>) => {
  const ref = useRef<HTMLDivElement>(null);
  const [view, setView] = useState({ top: 0, size: 0, height: rowHeight() });

  const measure = () => {
    const node = ref.current;
    if (!node) return;

    const next = { top: node.scrollTop, size: node.clientHeight, height: rowHeight() };
    setView((last) => (last.top === next.top && last.size === next.size && last.height === next.height ? last : next));
  };

  useLayoutEffect(() => {
    const node = ref.current;
    if (!node) return;

    const observer = new ResizeObserver(measure);
    observer.observe(node);
    measure();
    return () => observer.disconnect();
  }, []);

  useImperativeHandle(handle, () => ({
    focus: () => ref.current?.focus({ preventScroll: true }),
    scrollTop: () => ref.current?.scrollTop ?? 0,
    scrollTo: (top) => {
      if (ref.current) ref.current.scrollTop = top;
      measure();
    },
    reveal: (index) => {
      const node = ref.current;
      if (!node || index < 0) return;

      const height = rowHeight();
      if (index * height < node.scrollTop) node.scrollTop = index * height;
      else if ((index + 1) * height > node.scrollTop + node.clientHeight) {
        node.scrollTop = (index + 1) * height - node.clientHeight;
      }
      measure();
    },
  }));

  const first = Math.max(0, Math.floor(view.top / view.height) - SPARE_ROWS);
  const last = Math.min(rows.length, Math.ceil((view.top + view.size) / view.height) + SPARE_ROWS);

  return (
    <div
      ref={ref}
      data-list
      tabIndex={-1}
      onScroll={measure}
      onClick={(event) => {
        if (!event.currentTarget.contains(document.activeElement)) event.currentTarget.focus({ preventScroll: true });
      }}
      onKeyDown={(event) => {
        if (event.target === event.currentTarget && onKey?.(event)) event.preventDefault();
      }}
      className="group/list -mx-4 min-h-0 flex-1 overflow-y-auto outline-none"
    >
      <div className="relative" style={{ height: rows.length * view.height || undefined }}>
        {rows.slice(first, last).map((row, index) => (
          <div
            key={keyOf(row, first + index)}
            className="absolute inset-x-0"
            style={{ top: (first + index) * view.height, height: view.height }}
          >
            {draw(row, first + index)}
          </div>
        ))}
        {rows.length === 0 && <p className="px-12 py-10 text-ink-dim">{empty}</p>}
      </div>
    </div>
  );
};

/** Draws only the rows on screen: the lists have thousands. */
export const VirtualList = forwardRef(Inner) as <T>(
  props: Props<T> & { ref?: React.Ref<ListHandle> }
) => React.ReactElement;
