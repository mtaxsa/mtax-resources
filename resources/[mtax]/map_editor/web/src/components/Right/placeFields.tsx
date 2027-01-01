import React, { useState } from 'react';
import { getEditor, useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { decimal } from '../../utils/text';
import { act, keysOf, nameOfAction, withKeys } from '../Editor/actions';
import { patchItem, setTransform } from '../Editor/changes';
import { isModelKind } from '../Editor/itemMenu';
import type { Axis, TransformKey } from '../types';
import { Check } from '../ui/Check';
import { IconButton } from '../ui/IconButton';
import { Columns, Label, Line } from '../ui/layout';
import { openMenu } from '../ui/Menu';
import { NumberField, type NumberChange, type NumberOptions } from '../ui/NumberField';
import { useSelection } from './useSelection';

const AXES: Axis[] = ['x', 'y', 'z'];
const TURNS = ['rx', 'ry', 'rz'] as const;
const SIZES = ['sx', 'sy', 'sz'] as const;
const COPY_WAYS = ['copyPlace', 'copyBoth', 'copyLine'];
const FINE_STEP = 0.05;

const AXIS_COLORS: Record<Axis, string> = { x: 'text-axis-x', y: 'text-axis-y', z: 'text-axis-z' };

interface HeadProps {
  name: string;
  /** Action of the copy button. */
  copy: string;
  /** Also offers the other ways of copying. */
  more?: boolean;
}

const PlaceHead: React.FC<HeadProps> = ({ name, copy, more }) => {
  const openWays = (anchor: Element) =>
    openMenu(
      anchor,
      COPY_WAYS.map((id) => ({ name: nameOfAction(id), keys: keysOf(id), run: () => act(id) }))
    );

  return (
    <div className="flex min-h-30 items-center">
      <Label className="flex-1">{name}</Label>
      <IconButton
        icon="copy"
        title={withKeys(nameOfAction(copy), copy)}
        onClick={() => act(copy)}
        className="size-30 text-ink-dim"
        iconClassName="size-18 stroke-[1.7]"
      />
      {more && (
        <IconButton
          icon="more"
          title={t('field.copy_ways')}
          onClick={(event) => openWays(event.currentTarget)}
          className="size-30 text-ink-dim"
          iconClassName="size-18 stroke-[3.4]"
        />
      )}
    </div>
  );
};

export const PlaceFields: React.FC = () => {
  const { item } = useSelection();
  const snapStep = useEditor((editor) => (editor.mode.snap ? editor.mode.step : FINE_STEP));

  const field = (name: TransformKey, axis: Axis, options: NumberOptions) => (
    <NumberField
      key={name}
      small
      blankOff
      axis={axis}
      value={item[name]}
      disabled={item.type === 'ped' && (name === 'rx' || name === 'ry')}
      onChange={(value, change) => {
        patchItem({ [name]: value });
        setTransform(name, value, change);
      }}
      {...options}
    />
  );

  return (
    <div className="flex flex-none flex-col gap-8">
      <PlaceHead name={t('field.position')} copy="copyPlace" more />
      <Columns count={3}>
        {AXES.map((axis) =>
          field(axis, axis, {
            decimals: 2,
            speed: 0.02,
            nudge: snapStep,
            title:
              t('field.place_hint'),
          })
        )}
      </Columns>

      {isModelKind(item.type) && (
        <>
          <PlaceHead name={t('field.rotation')} copy="copyTurn" />
          <Columns count={3}>
            {TURNS.map((name, index) =>
              field(name, AXES[index], {
                decimals: 1,
                speed: 0.25,
                nudge: 1,
                suffix: '°',
                title: t('field.turn_hint'),
              })
            )}
          </Columns>
        </>
      )}
    </div>
  );
};

/** The same, only to read: objects of the game do not move without being brought to the map. */
export const PlaceText: React.FC = () => {
  const { item } = useSelection();

  const row = (keys: readonly TransformKey[], decimals: number, suffix: string) => (
    <Columns count={3} className="min-h-26 gap-6">
      {keys.map((name, index) => (
        <span key={name}>
          <b className={`mr-7 text-sm ${AXIS_COLORS[AXES[index]]}`}>{AXES[index].toUpperCase()}</b>
          {decimal(item[name], decimals) + suffix}
        </span>
      ))}
    </Columns>
  );

  return (
    <div className="flex flex-none flex-col gap-8">
      <PlaceHead name={t('field.position')} copy="copyPlace" more />
      {row(AXES, 2, '')}
      <PlaceHead name={t('field.rotation')} copy="copyTurn" />
      {row(TURNS, 1, '°')}
    </div>
  );
};

const SCALE: NumberOptions = { speed: 0.005, min: 0.01, max: 1000, nudge: 0.1 };

export const ScaleFields: React.FC = () => {
  const { item } = useSelection();
  const [even, setEven] = useState(item.sx === item.sy && item.sy === item.sz);

  const change = (name: TransformKey, value: number, state: NumberChange) => {
    const current = getEditor().selection.item;
    const before = current?.[name];

    if (current && even && before) {
      const factor = value / before;
      patchItem({ sx: current.sx * factor, sy: current.sy * factor, sz: current.sz * factor });
    }

    patchItem({ [name]: value });
    setTransform(name, value, state, even);
  };

  return (
    <div className="flex flex-none flex-col gap-8">
      <Label>{t('field.size')}</Label>
      <Columns count={3}>
        {SIZES.map((name, index) => (
          <NumberField
            key={name}
            {...SCALE}
            axis={AXES[index]}
            value={item[name]}
            onChange={(value, state) => change(name, value, state)}
          />
        ))}
      </Columns>
      <Check label={t('field.even')} value={even} onChange={setEven} />
    </div>
  );
};

export const SingleScaleField: React.FC = () => {
  const { item } = useSelection();

  return (
    <Line label={t('field.size')}>
      <NumberField
        {...SCALE}
        value={item.sx}
        onChange={(value, state) => {
          patchItem({ sx: value });
          setTransform('sx', value, state, false);
        }}
      />
    </Line>
  );
};

export const Measures: React.FC = () => {
  const size = useSelection().selection.size ?? [];

  return (
    <div className="flex flex-none flex-col">
      {[t('field.width'), t('field.depth'), t('field.height')].map((name, index) => (
        <div key={name} className="flex min-h-30 items-center">
          <Label className="w-124">{name}</Label>
          <span>{decimal(size[index] ?? 0, 2)} m</span>
        </div>
      ))}
    </div>
  );
};
