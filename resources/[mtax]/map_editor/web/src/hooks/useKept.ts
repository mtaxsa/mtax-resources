import { useCallback, useState } from 'react';

const kept = new Map<string, unknown>();

/** The next time the panels open, these start over. */
export const forgetKept = (...names: string[]) => names.forEach((name) => kept.delete(name));

/** A state that survives its panel being closed. */
export const useKept = <T,>(name: string, initial: T) => {
  const [value, setValue] = useState<T>(() => (kept.has(name) ? (kept.get(name) as T) : initial));

  const keep = useCallback(
    (next: T) => {
      kept.set(name, next);
      setValue(next);
    },
    [name]
  );

  return [value, keep] as const;
};
