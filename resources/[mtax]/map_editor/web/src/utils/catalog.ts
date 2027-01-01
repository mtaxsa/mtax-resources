import { asArray, type Catalog, type CatalogPayload, type Folder, type ModelEntry, type ModelKind } from '../components/types';
import { CATEGORIES, MODELS, SEARCH_WORDS, type CategoryEntry } from '../data';
import { getLanguage, t } from '../i18n';
import { plain } from './text';

const SMALL_WORDS: Record<string, RegExp> = {
  'en-US': /^(a|an|the|of|with|for|in|and)$/,
  'pt-BR': /^(de|da|do|das|dos|com|para|em)$/,
};
const NOT_FOUND = 9;

const STOCK = Object.entries(MODELS).map(([id, name]) => ({ id: Number(id), name }));

const newFolder = (name: string): Folder => ({ name, list: [], parts: [] });

const startsWithLetter = (entry: ModelEntry) => /^[a-z]/.test(entry.key);

const isOthers = (folder: Folder) => /^(outr|other)/i.test(folder.name);

const compareFolders = (a: Folder, b: Folder) =>
  Number(isOthers(a)) - Number(isOthers(b)) || a.name.localeCompare(b.name, getLanguage().meta.code);

const compareModels = (kind: ModelKind) => (a: ModelEntry, b: ModelEntry) => {
  const registered = Number(b.registered) - Number(a.registered);
  if (registered !== 0) return registered;
  if (kind === 'ped') return a.id - b.id;

  const letters = Number(startsWithLetter(b)) - Number(startsWithLetter(a));
  return letters || (a.key < b.key ? -1 : 1);
};

const putInFolder = (folder: Folder, entry: ModelEntry) => {
  if (folder.list[folder.list.length - 1] !== entry) folder.list.push(entry);
};

const foldersOf = (kind: ModelKind, list: ModelEntry[]): Folder[] => {
  const places = new Map<number, Folder[]>();

  const build = ([id, inside]: CategoryEntry): Folder => {
    const folder = newFolder(t(`category.${id}`));

    if (Array.isArray(inside)) {
      folder.parts = inside.map((entry) => Object.assign(build(entry), { parent: folder })).sort(compareFolders);
      return folder;
    }

    for (const span of inside.split(',')) {
      const [first, last] = span.split('-').map(Number);

      for (let id = first; id <= (last || first); id++) {
        const known = places.get(id);
        if (known) known.push(folder);
        else places.set(id, [folder]);
      }
    }

    return folder;
  };

  const folders = (CATEGORIES[kind] ?? []).map(build).sort(compareFolders);
  const fromServer = newFolder(t('catalog.from_server'));
  const others = newFolder(t('catalog.uncategorized'));
  const far = newFolder(t('catalog.far'));

  for (const entry of list) {
    if (entry.registered) {
      putInFolder(fromServer, entry);
      continue;
    }

    const fallback = kind === 'object' && entry.key.includes('lod') ? far : others;
    for (const folder of places.get(entry.id) ?? [fallback]) {
      putInFolder(folder, entry);
      if (folder.parent) putInFolder(folder.parent, entry);
    }
  }

  return [fromServer, ...folders, others, far].filter((folder) => folder.list.length > 0);
};

export const buildCatalog = (kind: ModelKind, payload: CatalogPayload = {}): Catalog => {
  const byId = new Map<number, ModelEntry>();

  const add = (entry: { id: number; name: string }, registered: boolean) => {
    if (byId.has(entry.id)) return;
    byId.set(entry.id, { id: entry.id, name: entry.name, key: plain(entry.name), registered });
  };

  for (const entry of asArray(payload.registered)) add(entry, true);
  for (const entry of kind === 'object' ? STOCK : asArray(payload.stock)) add(entry, false);

  const list = [...byId.values()].sort(compareModels(kind));
  return { list, byId, folders: foldersOf(kind, list) };
};

const aliasesOf = (word: string, code: string) => {
  const words = SEARCH_WORDS[code];
  return Object.prototype.hasOwnProperty.call(words, word) ? words[word] : '';
};

const singular = (word: string, code: string) => {
  if (aliasesOf(word, code)) return word;
  if (code === 'pt-BR' && word.endsWith('oes')) return `${word.slice(0, -3)}ao`;
  return word.endsWith('s') ? word.slice(0, -1) : word;
};

const rank = (key: string, word: string) => {
  const at = key.indexOf(word);
  if (at < 0) return NOT_FOUND;
  if (at === 0) return 1;
  return /[a-z]/.test(key[at - 1]) ? 3 : 2;
};

const rankId = (id: string, word: string) => {
  if (id === word) return 0;
  return /^\d+$/.test(word) && id.startsWith(word) ? 1 : NOT_FOUND;
};

/** Finds by number, by the name in the game and by the word in the language of the page. */
export const searchModels = (list: ModelEntry[], query: string): ModelEntry[] => {
  const { code } = getLanguage().meta;
  const words = plain(query)
    .split(/\s+/)
    .filter((word) => word && !SMALL_WORDS[code].test(word))
    .map((word) => ({ word, others: aliasesOf(singular(word, code), code).split(' ').filter(Boolean) }));

  if (words.length === 0) return list;

  const found: [number, ModelEntry][] = [];
  for (const entry of list) {
    let score = 0;

    for (const { word, others } of words) {
      const byWord = rankId(String(entry.id), word);
      let best = byWord < NOT_FOUND ? byWord : rank(entry.key, word);

      for (const other of others) best = Math.min(best, rank(entry.key, other) + 0.5);

      if (best >= NOT_FOUND) {
        score = -1;
        break;
      }
      score += best;
    }

    if (score >= 0) found.push([score, entry]);
  }

  return found.sort((a, b) => a[0] - b[0]).map(([, entry]) => entry);
};
