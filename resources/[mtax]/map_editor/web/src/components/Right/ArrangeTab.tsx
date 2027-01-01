import React from 'react';
import { useKept } from '../../hooks/useKept';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import type { Axis } from '../types';
import { Button } from '../ui/Button';
import { Check } from '../ui/Check';
import { Columns, Line, Note, Section } from '../ui/layout';
import { NumberField } from '../ui/NumberField';
import { QuickButtons } from './QuickButtons';
import { Tab } from './tab';

type Side = 'low' | 'middle' | 'high';

/** `index` is the axis for the client script. */
const axisRows = (): { axis: Axis; index: number; color: string; names: Record<Side, string> }[] => [
  { axis: 'x', index: 1, color: 'text-axis-x', names: { low: t('side.west'), middle: t('side.middle'), high: t('side.east') } },
  { axis: 'y', index: 2, color: 'text-axis-y', names: { low: t('side.south'), middle: t('side.middle'), high: t('side.north') } },
  { axis: 'z', index: 3, color: 'text-axis-z', names: { low: t('side.down'), middle: t('side.middle'), high: t('side.up') } },
];

const INITIAL: { group: boolean; gap: number | null } = { group: false, gap: null };

const arrange = (what: string, data: Record<string, unknown>) => send('arrange', { what, ...data });

interface SidesProps {
  sides: Side[];
  onPick: (axis: number, side: Side) => void;
}

const SideButtons: React.FC<SidesProps> = ({ sides, onPick }) => (
  <>
    {axisRows().map(({ axis, index, color, names }) => (
      <div key={axis} className="flex items-center gap-6">
        <b className={`w-24 ${color}`}>{axis.toUpperCase()}</b>
        {sides.map((side) => (
          <Button key={side} className="flex-1" label={names[side]} onClick={() => onPick(index, side)} />
        ))}
      </div>
    ))}
  </>
);

export const ArrangeTab: React.FC = () => {
  const [{ group, gap }, setOptions] = useKept('arrange', INITIAL);

  return (
    <Tab title={t('rail.arrange')}>
      <Section title={t('arrange.align')} className="mt-7 pb-7">
        <SideButtons
          sides={['low', 'middle', 'high']}
          onPick={(axis, side) => arrange('align', { axis, side, group })}
        />
        <Check
          label={t('arrange.whole')}
          value={group}
          onChange={(value) => setOptions({ gap, group: value })}
        />
      </Section>

      <Section title={t('arrange.against')} className="mt-7 pb-7">
        <SideButtons sides={['low', 'high']} onPick={(axis, side) => arrange('against', { axis, side })} />
      </Section>

      <Section title={t('arrange.spread')} className="mt-7 pb-7">
        <Columns count={3}>
          {axisRows().map(({ axis, index }) => (
            <Button
              key={axis}
              size="tight"
              label={t('arrange.on_axis', { axis: axis.toUpperCase() })}
              onClick={() => arrange('spread', { axis: index, gap: gap ?? false })}
            />
          ))}
        </Columns>
        <Check
          label={t('arrange.with_gap')}
          value={gap !== null}
          onChange={(value) => setOptions({ group, gap: value ? 0 : null })}
        />
        <Line label={t('arrange.gap')}>
          <NumberField
            value={gap ?? 0}
            onChange={(value) => setOptions({ group, gap: value })}
            disabled={gap === null}
            decimals={2}
            speed={0.01}
            suffix=" m"
          />
        </Line>
      </Section>

      <Section title={t('arrange.match')} className="mt-7 pb-7">
        <Columns count={3}>
          <Button size="tight" label={t('field.position')} onClick={() => arrange('match', { with: 'place' })} />
          <Button size="tight" label={t('field.rotation')} onClick={() => arrange('match', { with: 'turn' })} />
          <Button size="tight" label={t('field.size')} onClick={() => arrange('match', { with: 'size' })} />
        </Columns>
      </Section>

      <Section title={t('arrange.tidy')} className="mt-7 pb-7">
        <QuickButtons
          buttons={[
            [t('kind.on_ground'), 'drop'],
            [t('kind.upright'), 'level'],
          ]}
        />
        <QuickButtons
          buttons={[
            [t('kind.zero_turn'), 'zeroTurn'],
            [t('kind.zero_size'), 'zeroSize'],
          ]}
        />
        <QuickButtons
          buttons={[
            [t('arrange.group'), 'group'],
            [t('arrange.ungroup'), 'ungroup'],
          ]}
        />
      </Section>

      <Note>
        {t('arrange.note')}
      </Note>
    </Tab>
  );
};
