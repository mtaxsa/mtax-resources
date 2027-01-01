import React, { useEffect, useRef, useState } from 'react';
import { onGiveUp } from '../../utils/focus';

interface Props {
  name: string;
  onDone: (name: string) => void;
}

/** Renames in the list itself: Enter confirms, Escape gives up. */
export const NameInput: React.FC<Props> = ({ name, onDone }) => {
  const [typed, setTyped] = useState(name);
  const ref = useRef<HTMLInputElement>(null);
  const typedRef = useRef(name);

  const write = (text: string) => {
    typedRef.current = text;
    setTyped(text);
  };

  useEffect(() => {
    const input = ref.current;
    if (!input) return;

    onGiveUp(input, () => write(name));
    const timer = window.setTimeout(() => {
      input.focus();
      input.select();
    }, 0);

    return () => window.clearTimeout(timer);
  }, [name]);

  return (
    <input
      ref={ref}
      type="text"
      maxLength={64}
      spellCheck={false}
      value={typed}
      onChange={(event) => write(event.target.value)}
      onKeyDown={(event) => event.key === 'Enter' && event.currentTarget.blur()}
      onBlur={() => onDone(typedRef.current.trim())}
      className="h-26 flex-1 rounded-sm bg-field-active px-6 text-ink-bright"
    />
  );
};
