export interface Typed {
  value: number;
  relative: boolean;
  amount?: number;
}

/** Solves `2+0,5`, `(3-1)*2`... and returns null when it is not a sum. */
export const calculate = (text: string): number | null => {
  const source = text.replace(/,/g, '.').replace(/\s+/g, '').replace(/°|m$/g, '');
  let at = 0;

  const factor = (): number => {
    if (source[at] === '-') {
      at += 1;
      return -factor();
    }

    if (source[at] === '+') {
      at += 1;
      return factor();
    }

    if (source[at] === '(') {
      at += 1;
      const value = sum();
      return source[at++] === ')' ? value : NaN;
    }

    const found = /^(?:\d+\.?\d*|\.\d+)/.exec(source.slice(at));
    if (!found) return NaN;

    at += found[0].length;
    return Number(found[0]);
  };

  const term = (): number => {
    let value = factor();

    while (source[at] === '*' || source[at] === '/') {
      const sign = source[at++];
      const other = factor();
      value = sign === '*' ? value * other : value / other;
    }

    return value;
  };

  const sum = (): number => {
    let value = term();

    while (source[at] === '+' || source[at] === '-') {
      const sign = source[at++];
      const other = term();
      value = sign === '+' ? value + other : value - other;
    }

    return value;
  };

  const value = sum();
  return at === source.length && Number.isFinite(value) ? value : null;
};

/** Besides sums, takes changes to the current value: `+=1`, `-=2`, `*2`, `/4`. */
export const readTyped = (text: string, before: number): Typed | null => {
  const typed = text.trim();
  if (typed === '') return null;

  const change = /^(\+=|-=|\*=|\/=|\*|\/)(.+)$/.exec(typed);
  if (!change) {
    const value = calculate(typed);
    return value === null ? null : { value, relative: false };
  }

  const amount = calculate(change[2]);
  if (amount === null) return null;

  if (change[1] === '+=') return { value: before + amount, relative: true, amount };
  if (change[1] === '-=') return { value: before - amount, relative: true, amount: -amount };

  const value = change[1][0] === '*' ? before * amount : before / amount;
  return Number.isFinite(value) ? { value, relative: false } : null;
};
