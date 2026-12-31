import React, { useMemo, useRef } from 'react';
import { useEditor } from '../../hooks/useEditor';
import { useKept } from '../../hooks/useKept';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { isDouble } from '../../utils/misc';
import { countOf, plain, wordsOf } from '../../utils/text';
import { removeKeys } from '../Editor/actions';
import { openItemMenu } from '../Editor/itemMenu';
import type { ItemRow } from '../types';
import { Button } from '../ui/Button';
import { Check } from '../ui/Check';
import { askDialog } from '../ui/Dialog';
import { Icon } from '../ui/Icon';
import { Columns, Label, Line, Note } from '../ui/layout';
import { ListRow, RowLabel, RowMark } from '../ui/ListRow';
import { NumberField } from '../ui/NumberField';
import { VirtualList, type ListHandle } from '../ui/VirtualList';
import { PanelBody, PanelFoot } from './panel';
import { SearchField } from './SearchField';
import { useWalk } from './useWalk';

const AREA = { radius: 20, same: false };

export const RemovedPanel: React.FC = () => {
  const items = useEditor((editor) => editor.items);
  const version = useEditor((editor) => editor.itemsVersion);
  const chosen = useEditor((editor) => editor.chosen);
  const selection = useEditor((editor) => editor.selection);
  useEditor((editor) => editor.actions);

  const [query, setQuery] = useKept('removed.query', '');
  const [area, setArea] = useKept('removed.area', AREA);
  const listRef = useRef<ListHandle>(null);

  const removals = useMemo(
    () => [...items.values()].filter((item) => item.type === 'removal'),
    [items, version]
  );

  const rows = useMemo(() => {
    const words = wordsOf(query);
    return removals
      .filter((item) => words.every((word) => plain(`${item.label} ${item.model}`).includes(word)))
      .sort((a, b) => b.id - a.id);
  }, [removals, query]);

  const walk = useWalk({
    rows,
    list: listRef,
    keyOf: (row) => row.id,
    idsOf: (row) => [row.id],
    isLead: (row, id) => row.id === id,
  });

  const chosenRemovals = selection.ids.filter((id) => items.get(id)?.type === 'removal');

  const restoreAll = () => {
    const ids = removals.map((item) => item.id);
    askDialog(
      t('removed.back_all'),
      t('removed.back_text', { count: countOf(ids.length, 'removal') }),
      [{ name: t('answer.cancel') }, { name: t('removed.back_all'), primary: true, run: () => send('restore', { ids }) }]
    );
  };

  const draw = (item: ItemRow) => (
    <ListRow
      chosen={chosen.has(item.id)}
      onClick={(event) => {
        if (isDouble(`i${item.id}`)) send('go', { id: item.id });
        else send('choose', { ids: [item.id], mode: event.ctrlKey ? 'toggle' : 'set' });
      }}
      onMenu={(event) => {
        if (!chosen.has(item.id)) send('choose', { ids: [item.id], mode: 'set' });
        openItemMenu({ x: event.clientX, y: event.clientY }, 'removal');
      }}
    >
      <Icon name="wreck" />
      <RowLabel text={item.label} detail={item.model} />
      <RowMark icon="back" title={t('menu.give_back')} on onClick={() => send('restore', { ids: [item.id] })} />
    </ListRow>
  );

  return (
    <PanelBody>
      <SearchField
        placeholder={t('removed.search', { count: countOf(removals.length, 'removal') })}
        value={query}
        onType={setQuery}
      />

      <VirtualList
        ref={listRef}
        rows={rows}
        keyOf={(row) => row.id}
        draw={draw}
        onKey={walk}
        empty={
          query
            ? t('ui.nothing_found')
            : t('removed.empty', { keys: removeKeys() })
        }
      />

      <PanelFoot>
        <Columns count={2}>
          <Button
            label={t('removed.back')}
            disabled={chosenRemovals.length === 0}
            onClick={() => send('restore', { ids: chosenRemovals })}
          />
          <Button label={t('removed.back_all')} disabled={removals.length === 0} onClick={restoreAll} />
        </Columns>

        <Label className="mt-4">{t('removed.clear_title')}</Label>
        <Note>{t('removed.clear_note')}</Note>
        <Line narrow label={t('field.radius')}>
          <NumberField
            value={area.radius}
            onChange={(radius) => setArea({ ...area, radius })}
            min={0.5}
            max={300}
            speed={0.2}
            decimals={1}
            suffix=" m"
          />
          <Button className="flex-none" label={t('removed.clear')} onClick={() => send('clear', area)} />
        </Line>
        <Check
          label={t('removed.same')}
          value={area.same}
          onChange={(same) => setArea({ ...area, same })}
        />
      </PanelFoot>
    </PanelBody>
  );
};
