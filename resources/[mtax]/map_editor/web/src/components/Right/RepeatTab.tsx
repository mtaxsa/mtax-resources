import React, { useEffect } from 'react';
import { useEditor } from '../../hooks/useEditor';
import { useKept } from '../../hooks/useKept';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import type { Axis, Selection } from '../types';
import { Button } from '../ui/Button';
import { Check } from '../ui/Check';
import { Columns, Label, Line, Section } from '../ui/layout';
import { NumberField, type NumberOptions } from '../ui/NumberField';
import { Tab } from './tab';

const ROW = {
  countX: 5,
  countY: 1,
  countZ: 1,
  stepX: 2,
  stepY: 2,
  stepZ: 2,
  own: true,
  onGround: false,
};

const CIRCLE = { count: 8, radius: 5, sweep: 360, rise: 0, face: true, onGround: false };
const SCATTER = { count: 20, radius: 15, spin: true, scaleMin: 1, scaleMax: 1 };

const COUNT: NumberOptions = { decimals: 0, whole: true, min: 1, max: 1000, speed: 0.05 };
const METRES: NumberOptions = { decimals: 2, speed: 0.02, suffix: ' m' };
const SCALE: NumberOptions = { decimals: 2, min: 0.05, max: 20 };

const GRID: { axis: Axis; count: 'countX' | 'countY' | 'countZ'; step: 'stepX' | 'stepY' | 'stepZ' }[] = [
  { axis: 'x', count: 'countX', step: 'stepX' },
  { axis: 'y', count: 'countY', step: 'stepY' },
  { axis: 'z', count: 'countZ', step: 'stepZ' },
];

type KeysOf<T, V> = { [K in keyof T]: T[K] extends V ? K : never }[keyof T];

/** Fields that write to one of the forms of the tab. */
const bind = <T extends object>(form: T, setForm: (form: T) => void) => ({
  number: (name: KeysOf<T, number>, options: NumberOptions) => (
    <NumberField
      key={String(name)}
      {...options}
      value={form[name] as number}
      onChange={(value) => setForm({ ...form, [name]: value })}
    />
  ),
  check: (name: KeysOf<T, boolean>, label: string) => (
    <Check
      label={label}
      value={form[name] as boolean}
      onChange={(value) => setForm({ ...form, [name]: value })}
    />
  ),
});

const leadOf = ({ count, size, kind, id, item }: Selection) =>
  count > 0 && size ? `${kind}:${id}:${item?.model}` : '';

export const RepeatTab: React.FC = () => {
  const selection = useEditor((editor) => editor.selection);
  const [row, setRow] = useKept('repeat.row', ROW);
  const [circle, setCircle] = useKept('repeat.circle', CIRCLE);
  const [scatter, setScatter] = useKept('repeat.scatter', SCATTER);
  const [measured, setMeasured] = useKept('repeat.measured', '');

  const rowFields = bind(row, setRow);
  const circleFields = bind(circle, setCircle);
  const scatterFields = bind(scatter, setScatter);

  const lead = leadOf(selection);

  /** The distance starts as the size of the item, so that the copies touch each other. */
  const measure = () => {
    if (!lead) return;
    const [stepX, stepY, stepZ] = selection.size!.map((part) => Math.max(0.1, Math.round(part * 100) / 100));
    setMeasured(lead);
    setRow({ ...row, stepX, stepY, stepZ });
  };

  useEffect(() => {
    if (lead !== measured) measure();
  }, [lead]);

  return (
    <Tab title={t('rail.repeat')}>
      <Section title={t('repeat.row')} className="mt-7 pb-7">
        <Label>{t('repeat.count')}</Label>
        <Columns count={3}>{GRID.map(({ axis, count }) => rowFields.number(count, { ...COUNT, axis }))}</Columns>
        <Label>{t('repeat.distance')}</Label>
        <Columns count={3}>
          {GRID.map(({ axis, step }) => rowFields.number(step, { ...METRES, axis, suffix: '' }))}
        </Columns>
        <Button className="w-full" label={t('repeat.measure')} onClick={measure} />
        {rowFields.check('own', t('repeat.own_axes'))}
        {rowFields.check('onGround', t('repeat.on_ground'))}
        <Button
          className="w-full"
          tone="primary"
          label={t('rail.repeat')}
          onClick={() => send('copies', { what: 'row', ...row })}
        />
      </Section>

      <Section title={t('repeat.circle')} className="mt-7 pb-7">
        <Line label={t('repeat.count')}>{circleFields.number('count', { ...COUNT, min: 2 })}</Line>
        <Line label={t('field.radius')}>{circleFields.number('radius', { ...METRES, min: 0.1 })}</Line>
        <Line label={t('repeat.sweep')}>
          {circleFields.number('sweep', { decimals: 0, speed: 1, min: -3600, max: 3600, suffix: '°' })}
        </Line>
        <Line label={t('repeat.rise')}>{circleFields.number('rise', METRES)}</Line>
        {circleFields.check('face', t('repeat.face'))}
        {circleFields.check('onGround', t('repeat.on_ground'))}
        <Button
          className="w-full"
          tone="primary"
          label={t('repeat.make_circle')}
          onClick={() => send('copies', { what: 'circle', ...circle })}
        />
      </Section>

      <Section title={t('repeat.scatter')} className="mt-7 pb-7">
        <Line label={t('repeat.count')}>{scatterFields.number('count', COUNT)}</Line>
        <Line label={t('field.radius')}>{scatterFields.number('radius', { ...METRES, min: 0.5, max: 300 })}</Line>
        <Line label={t('repeat.scale_from')}>{scatterFields.number('scaleMin', SCALE)}</Line>
        <Line label={t('repeat.scale_to')}>{scatterFields.number('scaleMax', SCALE)}</Line>
        {scatterFields.check('spin', t('repeat.spin'))}
        <Button
          className="w-full"
          tone="primary"
          label={t('repeat.do_scatter')}
          onClick={() => send('copies', { what: 'scatter', ...scatter })}
        />
      </Section>
    </Tab>
  );
};
