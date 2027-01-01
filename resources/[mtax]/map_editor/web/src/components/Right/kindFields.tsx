import React from 'react';
import { markerChoices, weaponChoices } from '../../data';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { setAttribute, setFields } from '../Editor/changes';
import type { Choice, Kind } from '../types';
import { Button } from '../ui/Button';
import { ChoiceField } from '../ui/ChoiceField';
import { Line, Note, Section } from '../ui/layout';
import { NumberField } from '../ui/NumberField';
import { TextField } from '../ui/TextField';
import { AttributeNumber, ColorAttribute, FlagField, OpacityField, PaintField } from './attributeFields';
import { Measures, ScaleFields, SingleScaleField } from './placeFields';
import { QuickButtons } from './QuickButtons';
import { useSelection } from './useSelection';

/** The attributes that already have a field; the others are listed as "other data". */
export const KNOWN_ATTRIBUTES: Record<Kind, string[]> = {
  object: ['alpha', 'collisions', 'doublesided', 'frozen', 'breakable'],
  vehicle: ['alpha', 'color', 'plate', 'paintjob', 'upgrades'],
  ped: ['alpha', 'collisions'],
  pickup: ['type', 'amount', 'respawn'],
  marker: ['type', 'color'],
  blip: ['icon', 'size', 'color', 'visibleDistance', 'ordering'],
  water: ['shallow'],
  removal: [],
};

const NO_PAINT = 3;

const paintChoices = (): Choice<number>[] => [
  { value: NO_PAINT, name: t('kind.no_paint') },
  { value: 0, name: t('kind.paint_one') },
  { value: 1, name: t('kind.paint_two') },
  { value: 2, name: t('kind.paint_three') },
];

const pickupChoices = (): Choice<string>[] => [
  { value: 'health', name: t('field.health') },
  { value: 'armor', name: t('field.armor') },
  { value: 'weapon', name: t('field.weapon') },
];

const RESPAWN = 10000;

const ObjectFields: React.FC = () => (
  <>
    <ScaleFields />
    <Measures />
    <QuickButtons
      className="gap-8"
      buttons={[
        [t('kind.on_ground'), 'drop'],
        [t('kind.zero_turn'), 'zeroTurn'],
        [t('kind.size_one'), 'zeroSize'],
      ]}
    />
    <Section title={t('kind.behavior')} className="mt-7 pb-7">
      <FlagField label={t('kind.collisions')} name="collisions" usual />
      <FlagField label={t('kind.doublesided')} name="doublesided" usual={false} />
      <FlagField label={t('kind.frozen')} name="frozen" usual={false} />
      <FlagField label={t('kind.breakable')} name="breakable" usual={false} />
      <OpacityField />
    </Section>
  </>
);

const VehicleFields: React.FC = () => {
  const { attribute } = useSelection();
  const paintjob = attribute('paintjob');

  return (
    <>
      <Measures />
      <QuickButtons
        className="gap-8"
        buttons={[
          [t('kind.on_ground'), 'drop'],
          [t('kind.upright'), 'level'],
          [t('kind.zero_turn'), 'zeroTurn'],
        ]}
      />
      <Section title={t('kind.look')} className="mt-7 pb-7">
        <PaintField label={t('kind.color_one')} slot={0} />
        <PaintField label={t('kind.color_two')} slot={1} />
        <Line label={t('kind.plate')}>
          <TextField
            limit={8}
            value={attribute('plate')}
            onSet={(value) => setAttribute('plate', value || false)}
          />
        </Line>
        <Line label={t('kind.paintjob')}>
          <ChoiceField
            value={paintjob === null ? null : Number(paintjob ?? NO_PAINT)}
            choices={paintChoices()}
            onChange={(value) => setAttribute('paintjob', value === NO_PAINT ? false : String(value))}
          />
        </Line>
        <Line label={t('kind.upgrades')}>
          <TextField
            limit={200}
            placeholder="1010, 1079"
            value={attribute('upgrades')}
            onSet={(value) => setAttribute('upgrades', value || false)}
          />
        </Line>
        <OpacityField />
      </Section>
    </>
  );
};

const PedFields: React.FC = () => (
  <>
    <Measures />
    <QuickButtons
      className="gap-8"
      buttons={[
        [t('kind.on_ground'), 'drop'],
        [t('kind.zero_turn'), 'zeroTurn'],
      ]}
    />
    <Section title={t('kind.behavior')} className="mt-7 pb-7">
      <FlagField label={t('kind.collisions')} name="collisions" usual />
      <OpacityField />
    </Section>
  </>
);

const GroundButtons: React.FC = () => (
  <QuickButtons
    className="gap-8"
    buttons={[
      [t('kind.on_ground'), 'drop'],
      [t('kind.frame'), 'frame'],
    ]}
  />
);

const MarkerFields: React.FC = () => {
  const type = useSelection().attribute('type');

  return (
    <>
      <Line label={t('field.type')}>
        <ChoiceField<string>
          value={type === undefined ? 'checkpoint' : type}
          choices={markerChoices()}
          onChange={(value) => setAttribute('type', value)}
        />
      </Line>
      <SingleScaleField />
      <ColorAttribute usual="0000ffff" />
      <GroundButtons />
    </>
  );
};

const PickupFields: React.FC = () => {
  const { item, attribute } = useSelection();
  const type = item.attributes.type || 'health';
  const isWeapon = /^\d+$/.test(type);
  const respawn = attribute('respawn');

  return (
    <>
      <Line label={t('field.type')}>
        <ChoiceField
          value={isWeapon ? 'weapon' : type}
          choices={item.model ? [...pickupChoices(), { value: 'custom', name: t('field.model') }] : pickupChoices()}
          onChange={(value) => setAttribute('type', value === 'weapon' ? '31' : value)}
        />
      </Line>

      {isWeapon && (
        <Line label={t('field.weapon')}>
          <ChoiceField
            value={Number(type)}
            choices={weaponChoices()}
            onChange={(value) => setAttribute('type', String(value))}
          />
        </Line>
      )}

      {type !== 'custom' && (
        <AttributeNumber
          always
          label={isWeapon ? t('field.ammo') : t('field.amount')}
          name="amount"
          usual={100}
          min={0}
          max={isWeapon ? 9999 : 100}
          speed={0.5}
        />
      )}

      <Line label={t('field.respawn')}>
        <NumberField
          value={respawn === null ? null : Number(respawn ?? RESPAWN) / 1000}
          lead={Number(item.attributes.respawn ?? RESPAWN) / 1000}
          onChange={(value, { done }) => done && setAttribute('respawn', String(Math.round(value * 1000)))}
          min={3}
          max={86400}
          speed={0.1}
          decimals={0}
          suffix=" s"
        />
      </Line>
      <GroundButtons />
    </>
  );
};

const BlipFields: React.FC = () => (
  <>
    <AttributeNumber always label={t('field.blip')} name="icon" usual={0} min={0} max={63} speed={0.1} />
    <AttributeNumber label={t('field.size')} name="size" usual={2} min={0} max={25} speed={0.05} />
    <ColorAttribute usual="ff0000ff" />
    <AttributeNumber
      label={t('field.visible_until')}
      name="visibleDistance"
      usual={16383}
      min={0}
      max={65535}
      speed={5}
      suffix=" m"
    />
    <AttributeNumber label={t('field.order')} name="ordering" usual={0} min={-32768} max={32767} speed={0.1} />
  </>
);

const WaterFields: React.FC = () => {
  const { item, many } = useSelection();
  const points = item.points ?? [];

  const side = (label: string, axis: number) => {
    const places = points.map((point) => point[axis]);
    const span = places.length > 0 ? Math.max(...places) - Math.min(...places) : 0;

    const stretch = (value: number) => {
      if (!span) return;
      const next = points.map((point) =>
        point.map((part, index) => (index === axis ? (part * value) / span : part))
      );
      setFields({ points: next });
    };

    return (
      <Line label={label}>
        <NumberField
          value={span}
          onChange={(value, { done }) => done && stretch(value)}
          disabled={many}
          min={1}
          max={6000}
          speed={0.2}
          decimals={2}
          suffix=" m"
        />
      </Line>
    );
  };

  return (
    <>
      {side(t('field.width'), 0)}
      {side(t('field.depth'), 1)}
      <FlagField label={t('field.shallow')} name="shallow" usual={false} />
    </>
  );
};

const RemovalFields: React.FC = () => {
  const { selection } = useSelection();

  return (
    <>
      <Note>{t('kind.removed_note')}</Note>
      <Button
        className="w-full flex-none"
        icon="back"
        label={t('menu.give_back')}
        onClick={() => send('restore', { ids: selection.ids })}
      />
    </>
  );
};

export const KIND_FIELDS: Record<Kind, React.FC> = {
  object: ObjectFields,
  vehicle: VehicleFields,
  ped: PedFields,
  pickup: PickupFields,
  marker: MarkerFields,
  blip: BlipFields,
  water: WaterFields,
  removal: RemovalFields,
};
