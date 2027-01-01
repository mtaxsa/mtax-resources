import { Fragment, createElement, useSyncExternalStore, type ReactNode } from 'react';
import enUS from './locales/en-US.json';
import ptBR from './locales/pt-BR.json';

interface Locale {
  meta: { code: string; name: string };
  strings: Record<string, string>;
}

export type Vars = Record<string, string | number>;

export const LOCALES: Locale[] = [enUS, ptBR];

const FALLBACK: Locale = enUS;

let language: Locale = ptBR;

const listeners = new Set<() => void>();

const subscribe = (listener: () => void) => {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
};

export const getLanguage = () => language;

export const useLanguage = () => useSyncExternalStore(subscribe, getLanguage);

export const setLanguage = (code?: string) => {
  const next = LOCALES.find((locale) => locale.meta.code === code);
  if (!next || next === language) return;

  language = next;
  document.documentElement.lang = next.meta.code;
  listeners.forEach((listener) => listener());
};

export const nextLanguage = () => LOCALES[(LOCALES.indexOf(language) + 1) % LOCALES.length];

const textOf = (key: string) => language.strings[key] ?? FALLBACK.strings[key] ?? key;

/** Menus and dialogs also use it, outside components; `App` draws everything again when the language changes. */
export const t = (key: string, vars?: Vars) =>
  vars
    ? textOf(key).replace(/\{(\w+)\}/g, (match, name) => (vars[name] === undefined ? match : String(vars[name])))
    : textOf(key);

/** The same, with elements in place of the variables. */
export const tNodes = (key: string, vars: Record<string, ReactNode>): ReactNode =>
  textOf(key)
    .split(/\{(\w+)\}/)
    .map((part, index) => createElement(Fragment, { key: index }, index % 2 === 1 ? vars[part] : part));
