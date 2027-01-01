export const isEnvBrowser = (): boolean => !(window as any).GetParentResourceName

export const noop = () => {}

export const clamp = (value: number, min = -Infinity, max = Infinity) =>
  Math.max(min, Math.min(max, value));

/** Runs at most once per `pace`, and always ends with the latest arguments. */
export function calm<T extends unknown[]>(run: (...given: T) => void, pace: number) {
  let timer = 0;
  let waiting: T | null = null;

  const call = (...given: T) => {
    waiting = given;
    if (timer) return;

    waiting = null;
    run(...given);

    timer = window.setTimeout(() => {
      timer = 0;
      if (waiting) call(...waiting);
    }, pace);
  };

  const cancel = () => {
    window.clearTimeout(timer);
    timer = 0;
    waiting = null;
  };

  return Object.assign(call, { cancel });
}

const DOUBLE_TIME = 350;
const lastClick = { key: '', at: 0 };

export const isDouble = (key: string) => {
  const now = performance.now();
  const double = lastClick.key === key && now - lastClick.at < DOUBLE_TIME;

  lastClick.key = double ? '' : key;
  lastClick.at = now;
  return double;
};
