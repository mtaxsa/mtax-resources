import React, { useEffect, useMemo, useRef, useState } from 'react';
import { TYPE_ICONS, type IconName } from '../../data';
import { getEditor, patchEditor, useEditor } from '../../hooks/useEditor';
import { useKept } from '../../hooks/useKept';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { isDouble } from '../../utils/misc';
import { count } from '../../utils/text';
import { chooseWithMenu, openItemMenu } from '../Editor/itemMenu';
import { Icon } from '../ui/Icon';
import { Chip } from '../ui/layout';
import { ListRow, RowLabel, RowMark } from '../ui/ListRow';
import { VirtualList, type ListHandle } from '../ui/VirtualList';
import { NameInput } from './NameInput';
import { PanelBody } from './panel';
import { buildSceneRows, groupKey, itemKey, type SceneFilter, type SceneRow } from './sceneRows';
import { SearchField } from './SearchField';
import { useWalk } from './useWalk';

const filterChoices = (): { id: SceneFilter; icon: IconName; name: string }[] => [
  { id: 'all', icon: 'group', name: t('scene.all') },
  { id: 'object', icon: 'cube', name: t('rail.objects') },
  { id: 'vehicle', icon: 'car', name: t('rail.vehicles') },
  { id: 'ped', icon: 'person', name: t('rail.people') },
  { id: 'marks', icon: 'marker', name: t('rail.marks') },
];

const NO_GROUPS = new Set<string>();

const lookOf = (row: SceneRow) => {
  if (row.kind === 'group') return 'gap-4 pl-3 font-bold';
  return row.inside ? 'gap-10 pl-34' : 'gap-10 pl-12';
};

export const ScenePanel: React.FC = () => {
  const items = useEditor((editor) => editor.items);
  const version = useEditor((editor) => editor.itemsVersion);
  const chosen = useEditor((editor) => editor.chosen);
  const lead = useEditor((editor) => (editor.selection.kind === 'item' ? editor.selection.id : 0));
  const request = useEditor((editor) => editor.request);

  const [query, setQuery] = useKept('scene.query', '');
  const [filter, setFilter] = useKept<SceneFilter>('scene.filter', 'all');
  const [closed, setClosed] = useKept('scene.closed', NO_GROUPS);
  const [renaming, setRenaming] = useState('');

  const listRef = useRef<ListHandle>(null);
  const anchorRef = useRef('');

  const rows = useMemo(
    () => buildSceneRows(items.values(), query, filter, closed),
    [items, version, query, filter, closed]
  );

  const total = useMemo(
    () => [...items.values()].filter((item) => item.type !== 'removal').length,
    [items, version]
  );

  const walk = useWalk({
    rows,
    list: listRef,
    keyOf: (row) => row.key,
    idsOf: (row) => row.ids,
    isLead: (row, id) => row.kind === 'item' && row.item.id === id,
  });

  const reveal = (key: string) => listRef.current?.reveal(rows.findIndex((row) => row.key === key));

  useEffect(() => {
    if (lead) reveal(itemKey(lead));
  }, [lead]);

  useEffect(() => {
    if (request !== 'rename') return;
    patchEditor({ request: null });

    const { ids, id } = getEditor().selection;
    const item = items.get(id ?? 0);
    if (!item) return;

    const whole = ids.length > 1 && item.group && ids.every((other) => items.get(other)?.group === item.group);
    const key = whole ? groupKey(item.group) : itemKey(item.id);
    setRenaming(key);
    reveal(key);
  }, [request]);

  const pick = (event: React.MouseEvent, row: SceneRow) => {
    const from = event.shiftKey ? rows.findIndex((other) => other.key === anchorRef.current) : -1;

    if (from >= 0) {
      const to = rows.indexOf(row);
      const between = rows
        .slice(Math.min(from, to), Math.max(from, to) + 1)
        .filter((other) => other.kind === 'item' && other.ids[0] !== row.ids[0])
        .flatMap((other) => other.ids);

      send('choose', { ids: [...between, ...row.ids], mode: 'set' });
      return;
    }

    anchorRef.current = row.key;
    send('choose', { ids: row.ids, mode: event.ctrlKey ? 'toggle' : 'set' });
  };

  const rename = (row: SceneRow, name: string) => {
    setRenaming('');

    if (row.kind === 'item') {
      if (name !== row.item.name) send('rename', { id: row.item.id, name });
      return;
    }

    if (name && name !== row.name) send('regroup', { group: row.name, name });
  };

  const toggleGroup = (name: string) => {
    const next = new Set(closed);
    if (!next.delete(name)) next.add(name);
    setClosed(next);
  };

  const draw = (row: SceneRow) => {
    const isChosen = row.ids.every((id) => chosen.has(id));

    return (
      <ListRow
        chosen={isChosen}
        className={lookOf(row)}
        onClick={(event) => {
          if (isDouble(row.key) && row.kind === 'item') send('go', { id: row.item.id });
          else pick(event, row);
        }}
        onMenu={(event) => {
          const at = { x: event.clientX, y: event.clientY };
          if (isChosen) openItemMenu(at, 'item');
          else chooseWithMenu(at, 'item', row.ids);
        }}
      >
        {row.kind === 'group' ? (
          <button
            title={row.open ? t('answer.close') : t('answer.open')}
            onClick={(event) => {
              event.stopPropagation();
              toggleGroup(row.name);
            }}
            className={`inline-flex size-26 flex-none items-center justify-center rounded-md ${
              isChosen ? 'hover:bg-black/12' : 'hover:bg-raised hover:text-ink-bright'
            }`}
          >
            <Icon name="right" className={`size-16 stroke-[1.7] ${row.open ? 'rotate-90' : ''}`} />
          </button>
        ) : (
          <Icon
            name={TYPE_ICONS[row.item.type]}
            className={`size-20 stroke-[1.7] ${row.hidden ? 'opacity-45' : ''}`}
          />
        )}

        {renaming === row.key ? (
          <NameInput name={row.kind === 'group' ? row.name : row.item.name} onDone={(name) => rename(row, name)} />
        ) : (
          <RowLabel
            faded={row.hidden}
            text={row.kind === 'group' ? row.name : row.item.name || row.item.label}
            detail={row.kind === 'group' ? row.ids.length : undefined}
          />
        )}

        <RowMark
          icon={row.hidden ? 'hide' : 'eye'}
          title={row.hidden ? t('item.show') : t('item.hide')}
          on={row.hidden}
          onClick={() => send('hide', { ids: row.ids, on: !row.hidden })}
        />
        <RowMark
          icon="lock"
          title={row.locked ? t('item.unlock') : t('item.lock')}
          on={row.locked}
          onClick={() => send('lock', { ids: row.ids, on: !row.locked })}
        />
      </ListRow>
    );
  };

  const isUnfiltered = query === '' && filter === 'all';

  return (
    <PanelBody>
      <SearchField
        placeholder={t(total === 1 ? 'scene.search_one' : 'scene.search', { count: count(total) })}
        value={query}
        onType={setQuery}
        onKey={walk}
      />

      <div className="flex flex-wrap gap-5">
        {filterChoices().map(({ id, icon, name }) => (
          <Chip
            key={id}
            title={name}
            on={filter === id}
            onClick={() => setFilter(id)}
            className="grid flex-1 place-items-center px-8.5"
          >
            <Icon name={icon} />
          </Chip>
        ))}
      </div>

      <VirtualList
        ref={listRef}
        rows={rows}
        keyOf={(row) => row.key}
        draw={draw}
        onKey={walk}
        empty={
          items.size === 0 || isUnfiltered
            ? t('scene.empty')
            : t('ui.nothing_found')
        }
      />
    </PanelBody>
  );
};
