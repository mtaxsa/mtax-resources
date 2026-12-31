import React, { useEffect, useRef, useState } from 'react';
import type { IconName } from '../../data';
import { t } from '../../i18n';
import { onGiveUp } from '../../utils/focus';
import { fieldClass } from './field';
import { Icon } from './Icon';

interface Props {
  /** `null` when the chosen items differ. */
  value: string | null | undefined;
  /** Called at every key. Without it the text is only delivered by `onSet`, when leaving. */
  onType?: (value: string) => void;
  onSet?: (value: string) => void;
  /** Returns whether the key was used. */
  onKey?: (event: React.KeyboardEvent<HTMLInputElement>) => boolean;
  icon?: IconName;
  placeholder?: string;
  limit?: number;
  disabled?: boolean;
  fixed?: boolean;
  tall?: boolean;
  /** Escape empties it instead of going back. */
  clears?: boolean;
  keepOnEnter?: boolean;
  inputRef?: React.RefObject<HTMLInputElement>;
}

export const TextField: React.FC<Props> = ({
  value,
  onType,
  onSet,
  onKey,
  icon,
  placeholder = '',
  limit = 64,
  disabled,
  fixed,
  tall,
  clears,
  keepOnEnter,
  inputRef,
}) => {
  const [draft, setDraft] = useState<string | null>(null);
  const [active, setActive] = useState(false);

  const ownRef = useRef<HTMLInputElement>(null);
  const ref = inputRef ?? ownRef;
  const beforeRef = useRef('');
  const draftRef = useRef<string | null>(null);

  const write = (text: string) => {
    draftRef.current = text;
    if (onType) onType(text);
    else setDraft(text);
  };

  useEffect(() => {
    if (ref.current) onGiveUp(ref.current, () => write(clears ? '' : beforeRef.current));
  });

  const onFocus = () => {
    beforeRef.current = value ?? '';
    draftRef.current = beforeRef.current;
    setActive(true);

    if (onType) return;
    setDraft(beforeRef.current);
    ref.current?.select();
  };

  const onBlur = () => {
    const typed = draftRef.current ?? '';
    setActive(false);
    setDraft(null);
    if (onSet && typed !== beforeRef.current) onSet(typed.trim());
  };

  const onKeyDown = (event: React.KeyboardEvent<HTMLInputElement>) => {
    if (onKey?.(event)) {
      event.preventDefault();
      return;
    }

    if (event.key === 'Enter' && !keepOnEnter) event.currentTarget.blur();
  };

  return (
    <div className={`${fieldClass({ active, off: disabled, fixed })} cursor-text ${tall ? 'min-h-44' : ''}`}>
      {icon && <Icon name={icon} className="ml-10 size-20 stroke-[1.7] text-ink-dim" />}
      <input
        ref={ref}
        type="text"
        spellCheck={false}
        autoComplete="off"
        maxLength={limit}
        disabled={disabled}
        placeholder={value === null ? t('ui.various') : placeholder}
        value={draft ?? value ?? ''}
        onChange={(event) => write(event.target.value)}
        onFocus={onFocus}
        onBlur={onBlur}
        onKeyDown={onKeyDown}
        className="size-full flex-1 px-10 placeholder:text-ink-dim placeholder:opacity-75"
      />
    </div>
  );
};
