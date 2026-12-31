import type { Rgb } from '../components/types';

export type Hsv = [number, number, number];

export const toRgb = ([hue, saturation, value]: Hsv): Rgb => {
  const part = (shift: number) => {
    const k = (shift + hue / 60) % 6;
    return Math.round(255 * value * (1 - saturation * Math.max(0, Math.min(k, 4 - k, 1))));
  };

  return [part(5), part(3), part(1)];
};

export const toHsv = ([red, green, blue]: Rgb): Hsv => {
  const r = red / 255;
  const g = green / 255;
  const b = blue / 255;
  const most = Math.max(r, g, b);
  const span = most - Math.min(r, g, b);
  let hue = 0;

  if (span > 0) {
    if (most === r) hue = 60 * (((g - b) / span + 6) % 6);
    else if (most === g) hue = 60 * ((b - r) / span + 2);
    else hue = 60 * ((r - g) / span + 4);
  }

  return [hue, most ? span / most : 0, most];
};

export const hexByte = (value: number) => Math.round(value).toString(16).padStart(2, '0');

export const toHex = (rgb: Rgb) => `#${rgb.map(hexByte).join('')}`;

export const fromHex = (value: string): Rgb | null => {
  const digits = /^#?([0-9a-f]{3}|[0-9a-f]{6})$/i.exec(value.trim());
  if (!digits) return null;

  const full = digits[1].length === 3 ? digits[1].replace(/./g, '$&$&') : digits[1];
  return [0, 2, 4].map((at) => parseInt(full.slice(at, at + 2), 16)) as Rgb;
};
