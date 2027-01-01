import React, { useEffect, useRef, useState } from 'react';
import { useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { clamp } from '../../utils/misc';
import { keyText, plain, wordsOf } from '../../utils/text';
import type { Action } from '../types';
import { menuRow } from '../ui/Menu';
import { openPopup, Popup, type Point } from '../ui/Popup';
import { TextField } from '../ui/TextField';
import { runAction } from './commands';
import { VIEW_ID } from './useLayout';

interface Props {
  anchor: Point;
  close: () => void;
}

const SearchPopup: React.FC<Props> = ({ anchor, close }) => {
  const actions = useEditor((editor) => editor.actions);
  const [query, setQuery] = useState('');
  const [at, setAt] = useState(0);

  const inputRef = useRef<HTMLInputElement>(null);
  const chosenRef = useRef<HTMLButtonElement>(null);

  const words = wordsOf(query);
  const found = actions.filter(
    (action) => action.id !== 'search' && words.every((word) => plain(`${action.name} ${action.group}`).includes(word))
  );

  useEffect(() => {
    inputRef.current?.focus();
  }, []);

  useEffect(() => {
    chosenRef.current?.scrollIntoView({ block: 'nearest' });
  }, [at, query]);

  const choose = (action: Action) => {
    inputRef.current?.blur();
    close();
    window.setTimeout(() => runAction(action.id), 0);
  };

  const onKey = (event: React.KeyboardEvent) => {
    if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
      setAt(clamp(at + (event.key === 'ArrowDown' ? 1 : -1), 0, Math.max(0, found.length - 1)));
      return true;
    }

    if (event.key !== 'Enter') return false;
    if (found[at]) choose(found[at]);
    return true;
  };

  return (
    <Popup anchor={anchor} centered className="w-560 p-10">
      <TextField
        tall
        keepOnEnter
        icon="search"
        placeholder={t('search.placeholder')}
        inputRef={inputRef}
        value={query}
        onType={(value) => {
          setQuery(value);
          setAt(0);
        }}
        onKey={onKey}
      />

      <div className="mt-8 max-h-460 overflow-y-auto">
        {found.map((action, index) => {
          const chosen = index === at;
          const dim = chosen ? 'text-dark-dim' : 'text-ink-faint group-hover:text-dark-dim';

          return (
            <button
              key={action.id}
              ref={chosen ? chosenRef : undefined}
              onClick={() => choose(action)}
              className={`group ${menuRow} pl-12 hover:bg-chosen hover:text-dark ${chosen ? 'bg-chosen text-dark' : ''}`}
            >
              <span className="flex-1">{action.name}</span>
              <em className={dim}>{action.group}</em>
              <kbd className={`min-w-130 pl-30 text-right text-sm ${dim}`}>{keyText(action.keys[0])}</kbd>
            </button>
          );
        })}
      </div>
    </Popup>
  );
};

export const openSearch = () => {
  const view = document.getElementById(VIEW_ID)?.getBoundingClientRect();
  if (!view) return;

  const anchor = { x: (view.left + view.right) / 2, y: view.top + view.height * 0.14 };
  openPopup(anchor, (close) => <SearchPopup anchor={anchor} close={close} />);
};
