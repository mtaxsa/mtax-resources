import React from 'react';
import { markerChoices, weaponChoices } from '../../data';
import { getEditor } from '../../hooks/useEditor';
import { useKept } from '../../hooks/useKept';
import { t } from '../../i18n';
import { toHex } from '../../utils/color';
import { send } from '../../utils/fetchNui';
import { waterPoints } from '../Editor/water';
import type { Rgb } from '../types';
import { Button } from '../ui/Button';
import { ChoiceField } from '../ui/ChoiceField';
import { ColorField } from '../ui/ColorField';
import { Icon } from '../ui/Icon';
import { Columns, Line, Section } from '../ui/layout';
import { NumberField, type NumberOptions } from '../ui/NumberField';

const INITIAL = {
  weapon: 31,
  amount: 100,
  model: 1240,
  icon: 0,
  color: [255, 116, 215] as Rgb,
  width: 20,
  depth: 20,
};

const WHOLE: NumberOptions = { decimals: 0, whole: true, min: 1, speed: 1 };
const METRES: NumberOptions = { decimals: 2, min: 1, max: 6000, speed: 0.2, suffix: ' m' };

const place = (data: Record<string, unknown>) => send('place', { keep: getEditor().keepPlacing, ...data });

const placePickup = (type: string, amount: string, respawn: string) =>
  place({ type: 'pickup', attributes: { type, amount, respawn } });

export const MarksPanel: React.FC = () => {
  const [marks, setMarks] = useKept('marks', INITIAL);

  const patch = (fields: Partial<typeof INITIAL>) => setMarks({ ...marks, ...fields });

  const placeModel = () =>
    place({ type: 'pickup', model: marks.model, attributes: { type: 'custom', respawn: '10000' } });

  const placeBlip = () =>
    place({
      type: 'blip',
      attributes: { icon: String(marks.icon), size: '2', color: `${toHex(marks.color)}ff` },
    });

  return (
    <div className="flex h-full flex-col overflow-y-auto">
      <Section title={t('marks.marker')} first>
        <Columns count={3}>
          {markerChoices().map((marker) => (
            <button
              key={marker.value}
              onClick={() =>
                place({
                  type: 'marker',
                  scale: marker.scale,
                  attributes: { type: marker.value, color: marker.color },
                })
              }
              className="flex h-76 flex-col items-center justify-center gap-7 rounded-md bg-raised text-sm hover:bg-lifted hover:text-ink-bright"
            >
              <Icon name={marker.icon} className="size-25 stroke-[1.7] text-lilac" />
              <span>{marker.name}</span>
            </button>
          ))}
        </Columns>
      </Section>

      <Section title={t('marks.pickup')}>
        <Columns count={2}>
          <Button label={t('field.health')} onClick={() => placePickup('health', '100', '10000')} />
          <Button label={t('field.armor')} onClick={() => placePickup('armor', '100', '10000')} />
        </Columns>
        <Line narrow label={t('field.weapon')}>
          <ChoiceField value={marks.weapon} choices={weaponChoices()} onChange={(weapon) => patch({ weapon })} />
        </Line>
        <Line narrow label={t('field.ammo')}>
          <NumberField {...WHOLE} max={9999} value={marks.amount} onChange={(amount) => patch({ amount })} />
          <Button
            className="flex-none"
            label={t('help.place')}
            onClick={() => placePickup(String(marks.weapon), String(marks.amount), '30000')}
          />
        </Line>
        <Line narrow label={t('field.model')}>
          <NumberField {...WHOLE} max={65535} value={marks.model} onChange={(model) => patch({ model })} />
          <Button className="flex-none" label={t('help.place')} onClick={placeModel} />
        </Line>
      </Section>

      <Section title={t('marks.blip')}>
        <Line narrow label={t('field.number')}>
          <NumberField
            {...WHOLE}
            min={0}
            max={63}
            speed={0.1}
            value={marks.icon}
            onChange={(icon) => patch({ icon })}
          />
        </Line>
        <Line narrow label={t('field.color')}>
          <ColorField value={marks.color} onChange={(color) => patch({ color })} />
          <Button className="flex-none" label={t('help.place')} onClick={placeBlip} />
        </Line>
      </Section>

      <Section title={t('marks.water')}>
        <Line narrow label={t('field.width')}>
          <NumberField {...METRES} value={marks.width} onChange={(width) => patch({ width })} />
        </Line>
        <Line narrow label={t('field.depth')}>
          <NumberField {...METRES} value={marks.depth} onChange={(depth) => patch({ depth })} />
          <Button
            className="flex-none"
            label={t('help.place')}
            onClick={() => place({ type: 'water', points: waterPoints(marks.width, marks.depth) })}
          />
        </Line>
      </Section>
    </div>
  );
};
