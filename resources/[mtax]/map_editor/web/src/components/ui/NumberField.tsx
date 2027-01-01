import React, { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { t } from '../../i18n';
import { held, leaveField, onGiveUp } from '../../utils/focus';
import { readTyped } from '../../utils/formula';
import { clamp } from '../../utils/misc';
import { decimal } from '../../utils/text';
import type { Axis } from '../types';
import { fieldClass } from './field';
import { Icon } from './Icon';

const DRAG_REACH = 3;
const HOLD_WAIT = 380;
const HOLD_PACE = 70;

const AXIS_COLORS: Record<Axis, string> = { x: 'text-axis-x', y: 'text-axis-y', z: 'text-axis-z' };

export interface NumberChange {
  /** Dragged, stepped or typed as `+=1`: `amount` says how much it moved. */
  relative: boolean;
  amount?: number;
  /** False while the change is still going on. */
  done: boolean;
}

export interface NumberOptions {
  decimals?: number;
  /** How much each pixel dragged is worth. */
  speed?: number;
  /** How much each arrow is worth; without it there are no arrows on the field. */
  nudge?: number;
  min?: number;
  max?: number;
  whole?: boolean;
  suffix?: string;
  title?: string;
  axis?: Axis;
  disabled?: boolean;
}

interface Props extends NumberOptions {
  /** `null` when the chosen items differ. */
  value: number | null | undefined;
  /** Where the changes start from when `value` is null. */
  lead?: number;
  onChange: (value: number, change: NumberChange) => void;
  /** Stays blank while disabled. */
  blankOff?: boolean;
  /** `w-...` in the toolbar; otherwise it takes the room there is. */
  width?: string;
  small?: boolean;
}

interface Drag {
  x: number;
  base: number;
  amount: number;
  moved: boolean;
}

interface Step {
  base: number;
  amount: number;
}

type Modifiers = Pick<KeyboardEvent, 'shiftKey' | 'altKey'>;

export const NumberField: React.FC<Props> = ({
  value,
  lead = value ?? 0,
  onChange,
  decimals = 3,
  speed = 0.01,
  nudge,
  min,
  max,
  whole,
  suffix = '',
  title,
  axis,
  disabled,
  blankOff,
  width,
  small,
}) => {
  const [draft, setDraft] = useState<string | null>(null);
  const [active, setActive] = useState(false);

  const inputRef = useRef<HTMLInputElement>(null);
  const dragRef = useRef<Drag | null>(null);
  const stepRef = useRef<Step | null>(null);
  const typedRef = useRef({ text: '', before: 0, edited: false });
  const selectRef = useRef(false);

  // The gestures outlive the render that started them.
  const latest = useRef({ lead, onChange });
  latest.current = { lead, onChange };

  const isFocused = () => document.activeElement === inputRef.current;
  const round = (next: number) => clamp(whole ? Math.round(next) : next, min, max);

  const write = (next: number) => {
    const text = decimal(next, decimals) + (isFocused() ? '' : suffix);
    typedRef.current.text = text;
    setDraft(text);
  };

  useLayoutEffect(() => {
    if (!selectRef.current) return;
    selectRef.current = false;
    inputRef.current?.select();
  });

  useEffect(() => {
    if (!inputRef.current) return;
    onGiveUp(inputRef.current, () => {
      typedRef.current.edited = false;
    });
  }, []);

  const settleTyped = () => {
    const typed = readTyped(typedRef.current.text, typedRef.current.before);
    typedRef.current.edited = false;
    if (!typed) return;

    const next = round(typed.value);
    write(next);
    latest.current.onChange(next, { relative: typed.relative, amount: typed.amount, done: true });
    typedRef.current.before = next;
  };

  const step = (way: number, { shiftKey, altKey }: Modifiers) => {
    if (disabled) return;
    if (typedRef.current.edited) settleTyped();

    const usual = nudge || (whole ? 1 : 0.1);
    const size = usual * (shiftKey ? 10 : altKey ? 0.1 : 1);
    const length = whole ? Math.max(1, Math.round(size)) : size;

    stepRef.current ??= { base: isFocused() ? typedRef.current.before : latest.current.lead, amount: 0 };

    const { base, amount } = stepRef.current;
    const next = round(Number((base + amount + way * length).toFixed(6)));
    stepRef.current.amount = next - base;

    write(next);
    latest.current.onChange(next, { relative: true, amount: next - base, done: false });
  };

  const stopStepping = () => {
    if (!stepRef.current) return;

    const { base, amount } = stepRef.current;
    stepRef.current = null;
    typedRef.current.before = base + amount;

    if (amount !== 0) latest.current.onChange(base + amount, { relative: true, amount, done: true });
    if (!isFocused()) setDraft(null);
  };

  const holdArrow = (event: React.PointerEvent<HTMLElement>, way: number) => {
    event.preventDefault();
    event.stopPropagation();
    if (event.button !== 0) return;

    const target = event.currentTarget;
    const modifiers = { shiftKey: event.shiftKey, altKey: event.altKey };
    target.setPointerCapture(event.pointerId);
    step(way, modifiers);

    let timer = window.setTimeout(function again() {
      step(way, modifiers);
      timer = window.setTimeout(again, HOLD_PACE);
    }, HOLD_WAIT);

    const end = () => {
      window.clearTimeout(timer);
      target.removeEventListener('pointerup', end);
      target.removeEventListener('pointercancel', end);
      stopStepping();
    };

    target.addEventListener('pointerup', end);
    target.addEventListener('pointercancel', end);
  };

  const startDrag = (event: React.PointerEvent<HTMLElement>) => {
    if (event.button !== 0 || isFocused() || disabled) return;

    event.preventDefault();
    leaveField();
    event.currentTarget.setPointerCapture(event.pointerId);
    dragRef.current = { x: event.clientX, base: latest.current.lead, amount: 0, moved: false };
  };

  const moveDrag = (event: React.PointerEvent<HTMLElement>) => {
    const drag = dragRef.current;
    if (!drag) return;

    const moved = event.clientX - drag.x;
    if (!drag.moved && Math.abs(moved) < DRAG_REACH) return;

    drag.moved = true;
    drag.x = event.clientX;
    drag.amount += moved * speed * (held.shift ? 0.1 : held.control ? 10 : 1);
    document.body.classList.add('dragging');

    const next = round(drag.base + drag.amount);
    write(next);
    onChange(next, { relative: true, amount: next - drag.base, done: false });
  };

  const endDrag = () => {
    const drag = dragRef.current;
    if (!drag) return;

    dragRef.current = null;
    document.body.classList.remove('dragging');

    if (!drag.moved) {
      inputRef.current?.focus();
      return;
    }

    const next = round(drag.base + drag.amount);
    onChange(next, { relative: true, amount: next - drag.base, done: true });
    setDraft(null);
  };

  const onFocus = () => {
    const text = value === null || value === undefined ? '' : decimal(value, decimals);
    typedRef.current = { text, before: lead, edited: false };
    selectRef.current = true;
    setDraft(text);
    setActive(true);
  };

  const onBlur = () => {
    stopStepping();
    if (typedRef.current.edited) settleTyped();
    setDraft(null);
    setActive(false);
  };

  const onKeyDown = (event: React.KeyboardEvent<HTMLInputElement>) => {
    if (event.key === 'Enter') {
      event.currentTarget.blur();
      return;
    }

    if (event.key !== 'ArrowUp' && event.key !== 'ArrowDown') return;
    event.preventDefault();
    step(event.key === 'ArrowUp' ? 1 : -1, event);
  };

  const onKeyUp = (event: React.KeyboardEvent<HTMLInputElement>) => {
    if (!stepRef.current || (event.key !== 'ArrowUp' && event.key !== 'ArrowDown')) return;
    stopStepping();
    event.currentTarget.select();
  };

  const isBlank = value === null || value === undefined || (disabled && blankOff);
  const shown = isBlank ? '' : decimal(value, decimals) + suffix;
  const cursor = disabled ? 'cursor-default' : active ? 'cursor-text' : 'cursor-ew-resize';

  return (
    <div
      title={title}
      onPointerDown={startDrag}
      onPointerMove={moveDrag}
      onPointerUp={endDrag}
      onPointerCancel={endDrag}
      className={`group/number relative ${fieldClass({ active, off: disabled, fixed: Boolean(width) })} ${cursor} ${width ?? ''} ${small ? 'text-md' : ''}`}
    >
      {axis && <b className={`pl-7 text-sm ${AXIS_COLORS[axis]}`}>{axis.toUpperCase()}</b>}

      <input
        ref={inputRef}
        type="text"
        spellCheck={false}
        autoComplete="off"
        disabled={disabled}
        placeholder={isBlank && !disabled ? t('ui.various') : ''}
        value={draft ?? shown}
        onChange={(event) => {
          typedRef.current.text = event.target.value;
          typedRef.current.edited = true;
          setDraft(event.target.value);
        }}
        onFocus={onFocus}
        onBlur={onBlur}
        onKeyDown={onKeyDown}
        onKeyUp={onKeyUp}
        className={`size-full flex-1 cursor-[inherit] placeholder:text-ink-dim placeholder:opacity-75 ${
          width ? 'px-4 text-center' : axis ? 'pl-6 pr-3' : 'px-10'
        }`}
      />

      {Boolean(nudge) && !disabled && (
        <span className="absolute inset-y-0 right-0 hidden w-20 cursor-pointer flex-col bg-lifted group-hover/number:flex">
          {([['up', 1], ['down', -1]] as const).map(([name, way]) => (
            <i
              key={name}
              onPointerDown={(event) => holdArrow(event, way)}
              className="grid min-h-0 flex-1 place-items-center text-ink-dim hover:bg-raised hover:text-ink-bright"
            >
              <Icon name={name} className="size-12 stroke-[2.6]" />
            </i>
          ))}
        </span>
      )}
    </div>
  );
};
