import React from 'react';
import { getEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { hexByte, toHex } from '../../utils/color';
import { setAttribute } from '../Editor/changes';
import type { Rgb } from '../types';
import { Check } from '../ui/Check';
import { ColorField } from '../ui/ColorField';
import { Line } from '../ui/layout';
import { NumberField, type NumberOptions } from '../ui/NumberField';
import { useSelection } from './useSelection';

const currentAttribute = (key: string) => getEditor().selection.item?.attributes[key];

interface FlagProps {
  label: string;
  name: string;
  /** What the game does without the attribute. */
  usual: boolean;
}

export const FlagField: React.FC<FlagProps> = ({ label, name, usual }) => {
  const value = useSelection().attribute(name);

  return (
    <Check
      label={label}
      value={value === null ? null : value === undefined ? usual : value === 'true'}
      onChange={(next) => setAttribute(name, next === usual ? false : String(next))}
    />
  );
};

interface AttributeNumberProps extends NumberOptions {
  label: string;
  name: string;
  usual: number;
  /** Writes the usual value to the map too, instead of taking the attribute out. */
  always?: boolean;
}

export const AttributeNumber: React.FC<AttributeNumberProps> = ({ label, name, usual, always, ...options }) => {
  const { item, attribute } = useSelection();
  const value = attribute(name);

  return (
    <Line label={label}>
      <NumberField
        decimals={0}
        whole
        {...options}
        value={value === null ? null : value === undefined || value === '' ? usual : Number(value)}
        lead={Number(item.attributes[name] ?? usual)}
        onChange={(next, { done }) => {
          if (done) setAttribute(name, next === usual && !always ? false : String(next));
        }}
      />
    </Line>
  );
};

export const OpacityField: React.FC = () => (
  <AttributeNumber label={t('field.opacity')} name="alpha" usual={255} min={0} max={255} speed={0.5} />
);

const readColor = (value: string | undefined, usual: string) => {
  const found = /^#([0-9a-f]{6})([0-9a-f]{2})?$/i.exec(value ?? '');
  const digits = found ? found[1] + (found[2] ?? 'ff') : usual;
  const [red, green, blue, alpha] = [0, 2, 4, 6].map((at) => parseInt(digits.slice(at, at + 2), 16));
  return { rgb: [red, green, blue] as Rgb, alpha };
};

/** Colour and opacity, kept together as `#rrggbbaa`. */
export const ColorAttribute: React.FC<{ usual: string }> = ({ usual }) => {
  const { rgb, alpha } = readColor(useSelection().item.attributes.color, usual);

  const write = (fields: Partial<ReturnType<typeof readColor>>) => {
    const next = { ...readColor(currentAttribute('color'), usual), ...fields };
    setAttribute('color', toHex(next.rgb) + hexByte(next.alpha));
  };

  return (
    <>
      <Line label={t('field.color')}>
        <ColorField value={rgb} onChange={(next) => write({ rgb: next })} />
      </Line>
      <Line label={t('field.opacity')}>
        <NumberField
          value={alpha}
          onChange={(next, { done }) => done && write({ alpha: next })}
          decimals={0}
          whole
          min={0}
          max={255}
          speed={0.5}
        />
      </Line>
    </>
  );
};

const PAINT: Rgb = [200, 200, 200];

const readPaint = (value: string | undefined) => (value?.match(/\d+/g) ?? []).map(Number);

/** One of the vehicle's colours, kept together as `r,g,b,r,g,b`. */
export const PaintField: React.FC<{ label: string; slot: number }> = ({ label, slot }) => {
  const channels = readPaint(useSelection().item.attributes.color);
  const at = slot * 3;

  const write = (rgb: Rgb) => {
    const all = readPaint(currentAttribute('color'));
    while (all.length < Math.max(6, at + 3)) all.push(PAINT[0]);
    all.splice(at, 3, ...rgb.map(Math.round));
    setAttribute('color', all.join(','));
  };

  return (
    <Line label={label}>
      <ColorField value={channels.length >= at + 3 ? (channels.slice(at, at + 3) as Rgb) : PAINT} onChange={write} />
    </Line>
  );
};
