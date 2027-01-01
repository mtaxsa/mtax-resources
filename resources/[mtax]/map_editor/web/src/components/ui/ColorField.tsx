import React, { useState } from 'react';
import { clamp } from '../../utils/misc';
import { fromHex, toHex, toHsv, toRgb, type Hsv } from '../../utils/color';
import type { Rgb } from '../types';
import { fieldClass } from './field';
import { openPopup, Popup, type Anchor } from './Popup';
import { TextField } from './TextField';

const SWATCHES = [
  '#ffffff', '#b4b4b8', '#5a5a60', '#17171d', '#ff3b30', '#ff8a3d', '#ffd479', '#8fd99a',
  '#2fb457', '#2ec4c6', '#5096ff', '#2b49d8', '#7560cc', '#d0a0f2', '#ff74d7', '#8a5a3c',
];

const RAINBOW = 'linear-gradient(90deg, red, yellow, lime, cyan, blue, magenta, red)';

interface AreaProps {
  className: string;
  background: string;
  onMove: (x: number, y: number, done: boolean) => void;
  children: React.ReactNode;
}

/** Reports where the pointer is, from 0 to 1, while it is pressed. */
const PickArea: React.FC<AreaProps> = ({ className, background, onMove, children }) => {
  const [pressed, setPressed] = useState(false);

  const move = (event: React.PointerEvent<HTMLDivElement>, done: boolean) => {
    const box = event.currentTarget.getBoundingClientRect();
    onMove(clamp((event.clientX - box.left) / box.width, 0, 1), clamp((event.clientY - box.top) / box.height, 0, 1), done);
  };

  return (
    <div
      className={`relative rounded-sm ${className}`}
      style={{ background }}
      onPointerDown={(event) => {
        event.preventDefault();
        event.currentTarget.setPointerCapture(event.pointerId);
        setPressed(true);
        move(event, false);
      }}
      onPointerMove={(event) => pressed && move(event, false)}
      onPointerUp={(event) => {
        setPressed(false);
        if (pressed) move(event, true);
      }}
    >
      {children}
    </div>
  );
};

interface PickerProps {
  anchor: Anchor;
  start: Rgb;
  onPreview: (rgb: Rgb) => void;
  onChange: (rgb: Rgb) => void;
}

const Picker: React.FC<PickerProps> = ({ anchor, start, onPreview, onChange }) => {
  const [hsv, setHsv] = useState<Hsv>(() => toHsv(start));
  const [hue, saturation, value] = hsv;

  const apply = (next: Hsv, done: boolean) => {
    setHsv(next);
    onPreview(toRgb(next));
    if (done) onChange(toRgb(next));
  };

  const applyHex = (typed: string) => {
    const rgb = fromHex(typed);
    if (rgb) apply(toHsv(rgb), true);
  };

  return (
    <Popup anchor={anchor} className="flex w-290 flex-col gap-10 p-12">
      <PickArea
        className="h-180"
        background={`linear-gradient(transparent, black), linear-gradient(90deg, white, ${toHex(toRgb([hue, 1, 1]))})`}
        onMove={(x, y, done) => apply([hue, x, 1 - y], done)}
      >
        <i
          className="absolute -m-8 size-16 rounded-full border-[0.2rem] border-white shadow-[0_0_0_1px_black]"
          style={{ left: `${saturation * 100}%`, top: `${(1 - value) * 100}%` }}
        />
      </PickArea>

      <PickArea
        className="h-18"
        background={RAINBOW}
        onMove={(x, _, done) => apply([Math.min(359.9, x * 360), saturation, value], done)}
      >
        <i
          className="absolute -inset-y-2 -ml-3 w-6 rounded-[0.3rem] bg-white shadow-[0_0_0_1px_black]"
          style={{ left: `${hue / 3.6}%` }}
        />
      </PickArea>

      <div className="grid grid-cols-8 gap-5">
        {SWATCHES.map((swatch) => (
          <button
            key={swatch}
            onClick={() => applyHex(swatch)}
            className="h-26 rounded-sm border border-line"
            style={{ background: swatch }}
          />
        ))}
      </div>

      <TextField fixed value={toHex(toRgb(hsv))} onSet={applyHex} />
    </Popup>
  );
};

interface Props {
  value: Rgb;
  onChange: (rgb: Rgb) => void;
}

export const ColorField: React.FC<Props> = ({ value, onChange }) => {
  const [preview, setPreview] = useState<Rgb | null>(null);

  const open = (event: React.MouseEvent<HTMLButtonElement>) => {
    const anchor = event.currentTarget;
    openPopup(
      anchor,
      () => <Picker anchor={anchor} start={value} onPreview={setPreview} onChange={onChange} />,
      () => setPreview(null)
    );
  };

  return (
    <button onClick={open} className={`${fieldClass()} gap-10 pl-6 pr-10`}>
      <i className="size-26 rounded-sm border border-line" style={{ background: toHex(preview ?? value) }} />
      <span>{toHex(value)}</span>
    </button>
  );
};
