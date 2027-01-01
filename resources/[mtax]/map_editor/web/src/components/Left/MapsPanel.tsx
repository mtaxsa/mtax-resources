import React from 'react';
import { useEditor } from '../../hooks/useEditor';
import { useKept } from '../../hooks/useKept';
import { showToast } from '../../hooks/useToasts';
import { t } from '../../i18n';
import { send, sendFile } from '../../utils/fetchNui';
import { isDouble } from '../../utils/misc';
import { plain } from '../../utils/text';
import { askName, openMap, runAction } from '../Editor/commands';
import { Button } from '../ui/Button';
import { askDialog } from '../ui/Dialog';
import { Icon } from '../ui/Icon';
import { Columns, Note } from '../ui/layout';
import { ListRow, RowLabel, RowMark } from '../ui/ListRow';
import { openMenu } from '../ui/Menu';
import type { Anchor } from '../ui/Popup';
import { VirtualList } from '../ui/VirtualList';
import { Banner, PanelBody, PanelFoot } from './panel';
import { SearchField } from './SearchField';

const copyLine = (name: string) => {
  send('clipboard', { text: `map_files = {\n    "maps/${name}.map",\n}` });
  showToast(t('maps.line_copied', { name }), 'success');
};

const askRemoval = (name: string) =>
  askDialog(
    t('maps.delete', { name }),
    t('maps.delete_text'),
    [
      { name: t('answer.cancel') },
      { name: t('answer.delete'), primary: true, danger: true, run: () => sendFile('remove', name) },
    ]
  );

const openOptions = (name: string, anchor: Anchor) =>
  openMenu(anchor, [
    { name: t('answer.open'), icon: 'folder', run: () => openMap(name) },
    {
      name: t('maps.rename_more'),
      icon: 'text',
      run: () => askName(t('maps.rename'), name, t('maps.rename_answer'), (other) => sendFile('rename', name, other)),
    },
    { name: t('item.duplicate'), icon: 'copy', run: () => sendFile('duplicate', name) },
    { name: t('maps.copy_line'), icon: 'stamp', run: () => copyLine(name) },
    '-',
    { name: t('maps.delete_more'), icon: 'trash', danger: true, run: () => askRemoval(name) },
  ]);

export const MapsPanel: React.FC = () => {
  const map = useEditor((editor) => editor.map);
  const maps = useEditor((editor) => editor.maps);
  const items = useEditor((editor) => editor.items);
  useEditor((editor) => editor.itemsVersion);

  const [query, setQuery] = useKept('maps.query', '');

  const names = maps.names.filter((name) => name !== maps.autosave);
  const rows = names.filter((name) => plain(name).includes(plain(query).trim()));

  const draw = (name: string) => {
    const isOpen = name === map.name;

    return (
      <ListRow
        title={t('maps.hint')}
        onClick={() => isDouble(`m${name}`) && openMap(name)}
        onMenu={(event) => openOptions(name, { x: event.clientX, y: event.clientY })}
      >
        <Icon name="scene" className={`size-20 stroke-[1.7] ${isOpen ? 'text-brand' : ''}`} />
        <RowLabel text={name} detail={isOpen ? (map.unsaved ? t('maps.unsaved') : t('maps.opened')) : undefined} />

        {!isOpen && (
          <button
            onClick={(event) => {
              event.stopPropagation();
              openMap(name);
            }}
            className="hidden h-24 rounded-sm bg-chosen px-10 text-sm font-bold text-dark group-hover:block"
          >
            {t('answer.open')}
          </button>
        )}

        <RowMark
          icon="more"
          title={t('ui.more')}
          on
          iconClassName="stroke-[3.4]"
          onClick={(event) => openOptions(name, event.currentTarget)}
        />
      </ListRow>
    );
  };

  return (
    <PanelBody>
      {maps.recoverable && items.size === 0 && (
        <Banner text={t('maps.autosave')} answer={t('answer.open')} onAnswer={() => openMap(maps.autosave)} />
      )}

      <SearchField
        placeholder={t(names.length === 1 ? 'maps.search_one' : 'maps.search', { count: names.length })}
        value={query}
        onType={setQuery}
      />

      <VirtualList
        rows={rows}
        keyOf={(name) => name}
        draw={draw}
        empty={query ? t('ui.nothing_found') : t('maps.empty')}
      />

      <PanelFoot>
        <Columns count={2}>
          <Button label={t('file.new')} onClick={() => runAction('new')} />
          <Button label={t('file.save_as')} onClick={() => runAction('saveAs')} />
        </Columns>
        <Button className="w-full" label={t('maps.refresh')} onClick={() => sendFile('maps')} />
        <Note>
          {t('maps.note')}
        </Note>
      </PanelFoot>
    </PanelBody>
  );
};
