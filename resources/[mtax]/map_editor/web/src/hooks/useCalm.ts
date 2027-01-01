import { useEffect, useMemo, useRef } from 'react';
import { calm } from '../utils/misc';

/** A stable, paced function that always calls the latest `run`. */
export const useCalm = <T extends unknown[]>(run: (...given: T) => void, pace: number) => {
  const latest = useRef(run);

  useEffect(() => {
    latest.current = run;
  });

  const paced = useMemo(() => calm((...given: T) => latest.current(...given), pace), [pace]);
  useEffect(() => paced.cancel, [paced]);

  return paced;
};
