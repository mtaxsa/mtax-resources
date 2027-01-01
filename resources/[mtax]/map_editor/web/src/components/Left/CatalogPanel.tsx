import React, { useEffect, useLayoutEffect, useMemo, useRef } from 'react';
import { patchEditor, useEditor } from '../../hooks/useEditor';
import { useCalm } from '../../hooks/useCalm';
import { useKept } from '../../hooks/useKept';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { searchModels } from '../../utils/catalog';
import { count } from '../../utils/text';
import { rememberModel, setKeepPlacing, toggleFavorite } from '../Editor/changes';
import type { Catalog, Choice, Folder, ModelEntry, ModelKind } from '../types';
import { Check } from '../ui/Check';
import { Icon } from '../ui/Icon';
import { Chip } from '../ui/layout';
import { ListRow, RowDetail, RowLabel, RowMark } from '../ui/ListRow';
import { VirtualList, type ListHandle } from '../ui/VirtualList';
import { Banner, PanelBody } from './panel';
import { SearchField } from './SearchField';
import { REST_TIME, STEP_PACE, stepRows } from './useWalk';

type Tab = 'all' | 'favorites' | 'recents';

interface FolderRow {
  name: string;
  folder: Folder;
  whole?: boolean;
}

type Row = FolderRow | ModelEntry;

/** An open folder and how the list was before it. */
interface Level {
  folder: Folder;
  scroll: number;
  at: number;
  query: string;
}

const tabChoices = (): Choice<Tab>[] => [
  { value: 'all', name: t('catalog.folders') },
  { value: 'favorites', name: t('catalog.favorites') },
  { value: 'recents', name: t('catalog.recents') },
];

const MODEL_MAX = 65535;
const NO_LEVELS: Level[] = [];

const isFolder = (row: Row): row is FolderRow => 'folder' in row;

const unknownModel = (id: number): ModelEntry => {
  const name = t('catalog.model', { id });
  return { id, name, key: name };
};

let resting = 0;

/** While walking through the list, only the model where it stops counts as used. */
const remember = (kind: ModelKind, id: number, passing: boolean) => {
  window.clearTimeout(resting);
  if (passing) resting = window.setTimeout(() => rememberModel(kind, id), REST_TIME);
  else rememberModel(kind, id);
};

const folderRows = (catalog: Catalog, inside?: Folder): FolderRow[] => {
  const name = t('scene.all');
  const whole = { name, list: inside ? inside.list : catalog.list, parts: [] };
  const folders = inside ? inside.parts : catalog.folders;

  return [
    { name: inside ? name : t('catalog.all'), folder: whole, whole: true },
    ...folders.map((folder) => ({ name: folder.name, folder })),
  ];
};

const modelRows = (catalog: Catalog, list: ModelEntry[], query: string, everywhere: boolean) => {
  const rows = searchModels(list, query);
  const typed = query.trim();
  const id = Number(typed);

  if (everywhere && /^\d{1,5}$/.test(typed) && id <= MODEL_MAX && !catalog.byId.has(id)) {
    return [unknownModel(id), ...rows];
  }

  return rows;
};

const emptyText = (tab: Tab, inside: boolean) => {
  if (tab === 'favorites') return t('catalog.no_favorites');
  if (tab === 'recents') return t('catalog.no_recents');
  if (inside) return t('catalog.none_inside');
  return t('catalog.none');
};

const searchText = (kind: ModelKind, catalog: Catalog, names: string[]) => {
  if (names.length === 0) return t(`catalog.search_${kind}`, { count: count(catalog.list.length) });

  const deepest = names.filter((name) => name !== t('scene.all')).pop();
  return deepest ? t('catalog.search_in', { name: deepest }) : t('catalog.search_all');
};

interface Props {
  kind: ModelKind;
  catalog: Catalog;
}

const CatalogList: React.FC<Props> = ({ kind, catalog }) => {
  const favorites = useEditor((editor) => editor.favorites[kind]);
  const recents = useEditor((editor) => editor.recents[kind]);
  const keepPlacing = useEditor((editor) => editor.keepPlacing);
  const swapping = useEditor((editor) => editor.swapping);
  const request = useEditor((editor) => editor.request);

  const [query, setQuery] = useKept(`${kind}.query`, '');
  const [tab, setTab] = useKept<Tab>(`${kind}.tab`, 'all');
  const [at, setAt] = useKept(`${kind}.at`, -1);
  const [path, setPath] = useKept(`${kind}.path`, NO_LEVELS);

  const listRef = useRef<ListHandle>(null);
  const inputRef = useRef<HTMLInputElement>(null);
  const scrollRef = useRef<number | null>(null);

  const inside = path[path.length - 1]?.folder;
  const names = tab === 'all' ? path.map((level) => level.folder.name) : [];

  const rows = useMemo<Row[]>(() => {
    const listed = (ids: number[]) => ids.map((id) => catalog.byId.get(id) ?? unknownModel(id));

    if (tab === 'favorites') return modelRows(catalog, listed(favorites), query, false);
    if (tab === 'recents') return modelRows(catalog, listed(recents), query, false);
    if (!query.trim() && (!inside || inside.parts.length > 0)) return folderRows(catalog, inside);
    return modelRows(catalog, inside ? inside.list : catalog.list, query, !inside);
  }, [catalog, tab, favorites, recents, query, inside]);

  useLayoutEffect(() => {
    if (scrollRef.current === null) return;
    listRef.current?.scrollTo(scrollRef.current);
    scrollRef.current = null;
  });

  useEffect(() => {
    if (request !== 'focus') return;
    patchEditor({ request: null });
    inputRef.current?.focus();
    inputRef.current?.select();
  }, [request]);

  const use = (entry: ModelEntry, passing = false) => {
    remember(kind, entry.id, passing);
    if (swapping) send('swapModel', { model: entry.id });
    else send('place', { type: kind, model: entry.id, keep: keepPlacing, passing });
  };

  const usePassing = useCalm((entry: ModelEntry) => use(entry, true), STEP_PACE);

  const enter = (folder: Folder, from: number) => {
    setPath([...path, { folder, scroll: listRef.current?.scrollTop() ?? 0, at: from, query }]);
    setQuery('');
    setAt(-1);
    scrollRef.current = 0;
    listRef.current?.focus();
  };

  const goBack = () => {
    const left = path[path.length - 1];
    if (!left) return;

    setPath(path.slice(0, -1));
    setQuery(left.query);
    setAt(left.at);
    scrollRef.current = left.scroll;
    listRef.current?.focus();
  };

  const walk = (event: React.KeyboardEvent) =>
    stepRows(event, rows.length, at, (index) => {
      const row = rows[index];
      setAt(index);
      if (!isFolder(row)) usePassing(row);
      listRef.current?.reveal(index);
    });

  const onListKey = (event: React.KeyboardEvent) => {
    if (walk(event)) return true;
    if (event.ctrlKey || event.altKey || event.shiftKey) return false;

    if (event.key === 'Enter' || event.key === 'ArrowRight') {
      const row = rows[at];
      if (row && isFolder(row)) enter(row.folder, at);
      else if (row && event.key === 'Enter') use(row);
      return true;
    }

    if ((event.key === 'ArrowLeft' || event.key === 'Backspace') && path.length > 0) {
      goBack();
      return true;
    }

    return false;
  };

  const onFieldKey = (event: React.KeyboardEvent) => {
    if (walk(event)) return true;
    if (event.key !== 'Enter') return false;

    const row = rows[Math.max(at, 0)];
    if (row && isFolder(row)) enter(row.folder, at);
    else if (row && at < 0) {
      setAt(0);
      use(row);
    }

    listRef.current?.focus();
    return true;
  };

  const openTab = (next: Tab) => {
    if (next === 'all' && tab === 'all') setPath(NO_LEVELS);
    setTab(next);
    setAt(-1);
    scrollRef.current = 0;
  };

  const drawFolder = (row: FolderRow, index: number) => {
    const chosen = index === at;
    const iconTone = chosen ? '' : 'text-warning';

    return (
      <ListRow
        chosen={chosen}
        onClick={() => {
          setAt(index);
          enter(row.folder, index);
        }}
      >
        <Icon name={row.whole ? 'layers' : 'folder'} className={`size-20 stroke-[1.7] ${iconTone}`} />
        <RowLabel text={row.name} />
        <RowDetail>{count(row.folder.list.length)}</RowDetail>
        <Icon name="right" className="size-16 stroke-[1.7] opacity-60" />
      </ListRow>
    );
  };

  const drawModel = (entry: ModelEntry, index: number) => {
    const chosen = index === at;
    const loved = favorites.includes(entry.id);
    const star = chosen
      ? 'fill-[rgb(170_110_0)]! stroke-[rgb(170_110_0)]!'
      : 'fill-warning! stroke-warning!';

    return (
      <ListRow
        chosen={chosen}
        title={entry.name}
        onClick={() => {
          setAt(index);
          use(entry);
        }}
      >
        <RowLabel text={entry.name} />
        <RowDetail>{entry.id}</RowDetail>
        <RowMark
          icon="star"
          title={loved ? t('catalog.unfavorite') : t('item.favorite')}
          on={loved}
          iconClassName={`stroke-[1.7] ${loved ? star : ''}`}
          onClick={() => toggleFavorite(kind, entry.id)}
        />
      </ListRow>
    );
  };

  return (
    <PanelBody>
      {swapping && (
        <Banner text={t('catalog.choose_new')} answer={t('answer.done')} onAnswer={() => patchEditor({ swapping: false })} />
      )}

      <SearchField
        placeholder={searchText(kind, catalog, names)}
        inputRef={inputRef}
        value={query}
        onType={(value) => {
          setQuery(value);
          setAt(-1);
          scrollRef.current = 0;
        }}
        onKey={onFieldKey}
      />

      <div className="flex gap-4">
        {tabChoices().map(({ value, name }) => (
          <Chip key={value} on={value === tab} onClick={() => openTab(value)} className="flex-auto px-6">
            {name}
          </Chip>
        ))}
      </div>

      {names.length > 0 && (
        <button
          title={t('catalog.back', { name: names.join(' / ') })}
          onClick={goBack}
          className="flex min-h-32 items-center gap-8 rounded-md bg-raised px-8 text-left hover:bg-lifted hover:text-ink-bright"
        >
          <Icon name="right" className="size-16 rotate-180 stroke-[1.7]" />
          <span className="overflow-hidden text-ellipsis whitespace-nowrap">
            {names.slice(0, -1).map((name) => `${name} / `)}
            <strong>{names[names.length - 1]}</strong>
          </span>
        </button>
      )}

      <VirtualList
        ref={listRef}
        rows={rows}
        keyOf={(row) => (isFolder(row) ? `f${row.name}` : row.id)}
        draw={(row, index) => (isFolder(row) ? drawFolder(row, index) : drawModel(row, index))}
        onKey={onListKey}
        empty={emptyText(tab, path.length > 0)}
      />

      <div className="border-t border-line pt-8">
        {!swapping && (
          <Check label={t('catalog.keep_placing')} value={keepPlacing} onChange={setKeepPlacing} />
        )}
      </div>
    </PanelBody>
  );
};

export const CatalogPanel: React.FC<{ kind: ModelKind }> = ({ kind }) => {
  const catalog = useEditor((editor) => editor.catalogs[kind]);
  return catalog ? <CatalogList key={kind} kind={kind} catalog={catalog} /> : null;
};
