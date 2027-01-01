import { useSyncExternalStore } from 'react';

export type ToastKind = 'info' | 'success' | 'error';

interface Toast {
  key: number;
  text: string;
  kind: ToastKind;
}

const LIMIT = 3;
const TIME_MIN = 2600;
const TIME_PER_LETTER = 65;

let toasts: Toast[] = [];
let nextKey = 1;

const listeners = new Set<() => void>();

const setToasts = (next: Toast[]) => {
  toasts = next;
  listeners.forEach((listener) => listener());
};

const subscribe = (listener: () => void) => {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
};

export const showToast = (text: string, kind: ToastKind = 'info') => {
  const key = nextKey++;
  setToasts([...toasts.slice(1 - LIMIT), { key, text, kind }]);

  window.setTimeout(
    () => setToasts(toasts.filter((toast) => toast.key !== key)),
    Math.max(TIME_MIN, text.length * TIME_PER_LETTER)
  );
};

export const useToasts = () => useSyncExternalStore(subscribe, () => toasts);
