import React, { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { getEditor, useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { giveUpField, isField } from '../../utils/focus';
import { byName, count } from '../../utils/text';
import { act, withKeys } from '../Editor/actions';
import { setAttribute, setFields, startSwapping, toggleFavorite } from '../Editor/changes';
import { isModelKind } from '../Editor/itemMenu';
import type { Selection } from '../types';
import { Button } from '../ui/Button';
import { openDialog } from '../ui/Dialog';
import { Icon } from '../ui/Icon';
import { IconButton } from '../ui/IconButton';
import { Columns, Line, Note, Section } from '../ui/layout';
import { openMenu } from '../ui/Menu';
import { NumberField } from '../ui/NumberField';
import { TextField } from '../ui/TextField';
import { AttributeDialog } from './AttributeDialog';
import { KIND_FIELDS, KNOWN_ATTRIBUTES } from './kindFields';
import { Measures, PlaceFields, PlaceText } from './placeFields';
import { TabBody, TabTitle } from './tab';
import { SelectionContext, useSelection } from './useSelection';

const NameField: React.FC = () => {
  const { selection, item } = useSelection();

  return (
    <Line label={t('field.name')}>
      <TextField
        placeholder={item.label}
        value={item.name}
        onSet={(name) => send('rename', { id: selection.id, name })}
      />
    </Line>
  );
};

const GroupField: React.FC = () => {
  const { item, field } = useSelection();

  const openGroups = (anchor: Element) => {
    const groups = new Set([...getEditor().items.values()].map((row) => row.group).filter(Boolean));

    openMenu(anchor, [
      { name: t('ui.none'), on: !item.group, run: () => setFields({ group: '' }) },
      ...[...groups].sort(byName).map((name) => ({
        name,
        on: name === item.group,
        run: () => setFields({ group: name }),
      })),
    ]);
  };

  return (
    <Line label={t('field.group')}>
      <TextField placeholder={t('ui.none')} value={field('group')} onSet={(group) => setFields({ group })} />
      <IconButton icon="down" title={t('field.groups')} onClick={(event) => openGroups(event.currentTarget)} />
    </Line>
  );
};

const ModelText: React.FC<{ name: string; model?: number }> = ({ name, model }) => (
  <span
    title={`${name}${model ?? ''}`}
    className="flex-1 overflow-hidden text-ellipsis whitespace-nowrap"
  >
    {name}
    {model !== undefined && <em className="ml-9 text-ink-faint">{model}</em>}
  </span>
);

const ModelField: React.FC = () => {
  const { item, many, field } = useSelection();
  const catalogs = useEditor((editor) => editor.catalogs);

  const { type } = item;
  const model = field('model');
  const known = model && !many ? catalogs[isModelKind(type) ? type : 'object']?.byId.get(model) : undefined;

  return (
    <Line label={t('field.model')}>
      {model === null || model === undefined ? (
        <ModelText name={t('ui.various')} />
      ) : (
        <ModelText name={known?.name ?? item.label} model={model} />
      )}
      {isModelKind(type) && (
        <Button className="flex-none" label={t('item.swap')} onClick={() => startSwapping(type)} />
      )}
    </Line>
  );
};

const RealmFields: React.FC = () => {
  const { item, field } = useSelection();

  return (
    <Section title={t('item.exists_in')} className="mt-7 pb-7">
      {item.type !== 'water' && (
        <Line label={t('field.interior')}>
          <NumberField
            value={field('interior')}
            lead={item.interior}
            onChange={(interior, { done }) => done && setFields({ interior })}
            decimals={0}
            whole
            min={0}
            max={255}
            speed={0.05}
          />
        </Line>
      )}
      <Line label={t('field.dimension')}>
        <NumberField
          title={t('field.all_dimensions')}
          value={field('dimension')}
          lead={item.dimension}
          onChange={(dimension, { done }) => done && setFields({ dimension })}
          decimals={0}
          whole
          min={-1}
          max={65535}
          speed={0.1}
        />
      </Line>
    </Section>
  );
};

const OtherAttributes: React.FC = () => {
  const { item, attribute } = useSelection();
  const names = Object.keys(item.attributes)
    .filter((name) => !KNOWN_ATTRIBUTES[item.type].includes(name))
    .sort();

  return (
    <Section title={t('item.others')} className="mt-7 pb-7">
      {names.length === 0 && <Note>{t('item.others_note')}</Note>}

      {names.map((name) => (
        <Line key={name} label={name}>
          <TextField limit={512} value={attribute(name)} onSet={(value) => setAttribute(name, value)} />
          <IconButton icon="close" title={t('item.take_out')} onClick={() => setAttribute(name, false)} />
        </Line>
      ))}

      <Button
        className="w-full"
        icon="plus"
        label={t('item.add')}
        onClick={() => openDialog((close) => <AttributeDialog close={close} />)}
      />
    </Section>
  );
};

const RemoveButton: React.FC<{ label: string }> = ({ label }) => (
  <Button
    className="w-full flex-none"
    tone="primary"
    label={label}
    title={withKeys(t('item.remove'), 'delete')}
    onClick={() => act('delete')}
  />
);

const BringButton: React.FC = () => (
  <Button className="w-full flex-none" label={t('menu.bring')} onClick={() => send('bring')} />
);

/** Objects of the game itself, alone or together with items of the map. */
const WorldFields: React.FC = () => {
  const { selection, item, many } = useSelection();

  if (many) {
    const mine = selection.items;
    const whose =
      mine > 0 ? t('item.mixed_note', { count: count(mine) }) : t('item.worlds_note');

    return (
      <>
        <Note>{`${whose} ${t('item.swap_note')}`}</Note>
        <RemoveButton label={mine > 0 ? t('item.delete_all') : t('menu.remove')} />
        <BringButton />
        <Button className="w-full flex-none" label={t('item.duplicate')} onClick={() => act('duplicate')} />
      </>
    );
  }

  return (
    <>
      <Line label={t('field.model')}>
        <ModelText name={item.label} model={item.model} />
      </Line>
      <PlaceText />
      <Section title={t('item.measures')} className="mt-7 pb-7">
        <Measures />
      </Section>
      <Note>{t('item.world_note')}</Note>
      <RemoveButton label={t('menu.remove')} />
      <BringButton />
      <Columns count={2} className="gap-8">
        <Button label={t('item.duplicate')} onClick={() => act('duplicate')} />
        <Button icon="star" label={t('item.favorite')} onClick={() => toggleFavorite('object', item.model ?? 0)} />
      </Columns>
    </>
  );
};

const MapFields: React.FC = () => {
  const { item, many, isMixed } = useSelection();
  const mixed = isMixed('type');
  const KindFields = KIND_FIELDS[item.type];

  if (item.type === 'removal' && !mixed) {
    return (
      <>
        <ModelField />
        {!many && <PlaceText />}
        <KindFields />
      </>
    );
  }

  return (
    <>
      {!many && <NameField />}
      <GroupField />
      {!mixed && isModelKind(item.type) && <ModelField />}
      <PlaceFields />
      {!mixed && <KindFields />}
      <RealmFields />
      {!mixed && <OtherAttributes />}

      <Columns count={3} className="mt-10 gap-8 border-t border-line pt-16">
        <Button
          size="tight"
          label={t('item.duplicate')}
          title={withKeys(t('item.duplicate'), 'duplicate')}
          onClick={() => act('duplicate')}
        />
        <Button size="tight" label={item.locked ? t('item.unlock') : t('item.lock')} onClick={() => act('lock')} />
        <Button size="tight" label={t('answer.delete')} title={withKeys(t('answer.delete'), 'delete')} onClick={() => act('delete')} />
      </Columns>
    </>
  );
};

const Heading: React.FC = () => {
  const { selection, item, many, isMixed } = useSelection();
  const isWorld = selection.kind === 'world';

  if (many) {
    const total = t(selection.items === selection.count ? 'item.total' : 'item.chosen', {
      count: count(selection.count),
    });
    const isOneKind = !isMixed('type') && selection.kind === 'item';
    return <TabTitle title={total} detail={isOneKind ? item.typeName : ''} />;
  }

  return (
    <TabTitle title={isWorld ? t('item.world_object') : item.typeName} detail={item.group ? t('item.in_group', { group: item.group }) : ''} />
  );
};

const NothingChosen: React.FC = () => (
  <div className="flex flex-none flex-col items-center justify-center gap-10 px-30 pt-120 text-center text-ink-dim">
    <Icon name="target" className="size-44 stroke-[1.3] text-ink-faint" />
    <strong className="text-ink-bright">{t('item.nothing')}</strong>
    <p>{t('item.nothing_note')}</p>
  </div>
);

/** Changes when the tab must show other fields, and not just other values. */
const shapeOf = ({ count: total, kind, ids, id, item, mixed }: Selection) => {
  if (!item || total === 0) return 'none';

  const single = kind === 'item' ? String(id) : `${item.model}:${item.x}`;
  const who = total === 1 ? `one:${single}` : `many:${total}:${ids.length}:${ids[0]}:${id}`;
  return [who, kind, total > 1 && mixed?.type ? 'mixed' : item.type].join('|');
};

const useSettled = (selection: Selection, container: React.RefObject<HTMLElement>) => {
  const [, setLeft] = useState(0);
  const settled = useRef(selection);

  const typing = isField(document.activeElement) && container.current?.contains(document.activeElement);
  if (!typing || shapeOf(selection) === shapeOf(settled.current)) settled.current = selection;

  const isHeld = settled.current !== selection;
  useEffect(() => {
    if (isHeld) giveUpField();
  }, [isHeld]);

  const onBlur = () => window.setTimeout(() => setLeft((value) => value + 1), 0);
  return [settled.current, onBlur] as const;
};

export const ItemTab: React.FC = () => {
  const ref = useRef<HTMLDivElement>(null);
  const [selection, onBlur] = useSettled(
    useEditor((editor) => editor.selection),
    ref
  );
  useEditor((editor) => editor.actions);

  const kind = selection.item?.type;
  useLayoutEffect(() => {
    ref.current?.firstElementChild?.scrollTo(0, 0);
  }, [kind]);

  return (
    <div ref={ref} onBlur={onBlur} className="h-full">
      <TabBody>
        {selection.count > 0 && selection.item ? (
          <SelectionContext.Provider key={shapeOf(selection)} value={selection}>
            <Heading />
            {selection.kind === 'world' ? <WorldFields /> : <MapFields />}
          </SelectionContext.Provider>
        ) : (
          <NothingChosen />
        )}
      </TabBody>
    </div>
  );
};
