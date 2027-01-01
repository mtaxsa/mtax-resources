import { useSyncExternalStore, type ReactNode } from 'react';

/** A menu, popup or dialog on top of the editor. */
export interface Layer {
  key: number;
  node: ReactNode;
  modal: boolean;
  anchor: Element | null;
  onClose?: () => void;
}

type LayerOptions = Partial<Pick<Layer, 'modal' | 'anchor' | 'onClose'>>;

let layers: Layer[] = [];
let nextKey = 1;

const listeners = new Set<() => void>();

const subscribe = (listener: () => void) => {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
};

const setLayers = (next: Layer[]) => {
  layers = next;
  listeners.forEach((listener) => listener());
};

export const getLayers = () => layers;

export const isBusy = () => layers.length > 0;

export const useLayers = () => useSyncExternalStore(subscribe, getLayers);

/** Closes the layer and everything opened on top of it. */
export const closeLayer = (key: number) => {
  const index = layers.findIndex((layer) => layer.key === key);
  if (index < 0) return;

  const closed = layers.slice(index);
  setLayers(layers.slice(0, index));
  closed.forEach((layer) => layer.onClose?.());
};

export const closeAllLayers = () => {
  if (layers.length > 0) closeLayer(layers[0].key);
};

export const openLayer = (render: (close: () => void) => ReactNode, options: LayerOptions = {}) => {
  const key = nextKey++;
  const close = () => closeLayer(key);

  setLayers([
    ...layers,
    { key, node: render(close), modal: options.modal === true, anchor: options.anchor ?? null, onClose: options.onClose },
  ]);

  return close;
};
