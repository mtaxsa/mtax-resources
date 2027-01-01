import type { Kind } from '../components/types';
import { KEY_NAMES } from '../data';
import { getLanguage, t } from '../i18n';

/** Lowercase and without accents, for searching. */
export const plain = (text: string | number) =>
  String(text)
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase();

export const wordsOf = (text: string) => plain(text).split(/\s+/).filter(Boolean);

export const count = (amount: number) => amount.toLocaleString(getLanguage().meta.code);

export const countOf = (amount: number, kind: Kind) =>
  t(`count.${kind}.${amount === 1 ? 'one' : 'many'}`, { count: count(amount) });

export const byName = (a: string, b: string) => a.localeCompare(b, getLanguage().meta.code, { numeric: true });

const keyName = (key: string) => {
  if (key === 'space') return t('key.space');
  return KEY_NAMES[key] ?? (/^num_\d$/.test(key) ? `Num ${key.slice(4)}` : key.toUpperCase());
};

export const keyText = (chord?: string) =>
  (chord ?? '')
    .split('+')
    .filter(Boolean)
    .map(keyName)
    .join('+');

export const decimal = (value: number, decimals: number) => {
  const text = (Math.round(value * 10 ** decimals) / 10 ** decimals).toFixed(decimals);
  return /^-0\.?0*$/.test(text) ? text.slice(1) : text;
};
