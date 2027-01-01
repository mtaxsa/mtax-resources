import { useEffect } from 'react';
import { runAction } from '../components/Editor/commands';
import { send } from '../utils/fetchNui';
import { isField, watchFocus } from '../utils/focus';
import { useEditor } from './useEditor';

const TEXT_KEYS = ['a', 'c', 'v', 'x', 'z', 'y', 'arrowleft', 'arrowright', 'backspace', 'delete', 'home', 'end'];

const chordOf = (event: KeyboardEvent) =>
  (event.ctrlKey ? 'ctrl+' : '') +
  (event.shiftKey ? 'shift+' : '') +
  (event.altKey ? 'alt+' : '') +
  event.key.toLowerCase();

/** Takes the browser's own habits out of the way: shortcuts, zoom, context menu and dragging. */
export const usePageGuards = () => {
  const status = useEditor((editor) => editor.status);

  useEffect(watchFocus, []);

  useEffect(() => {
    const pressed = new Set<string>();

    const functionKey = (event: KeyboardEvent) => {
      event.preventDefault();
      if (event.repeat || pressed.has(event.key)) return;

      pressed.add(event.key);
      if (status === 'edit' || status === 'sight') send('functionKey', { chord: chordOf(event) });
    };

    const fieldKey = (event: KeyboardEvent, field: HTMLInputElement) => {
      if (!event.ctrlKey || event.altKey) return;

      const key = event.key.toLowerCase();
      if (key === 's') {
        event.preventDefault();
        field.blur();
        window.setTimeout(() => runAction(event.shiftKey ? 'saveAs' : 'save'), 0);
        return;
      }

      if (!TEXT_KEYS.includes(key)) event.preventDefault();
    };

    const onKeyDown = (event: KeyboardEvent) => {
      if (/^F\d+$/.test(event.key)) return functionKey(event);

      const target = event.target instanceof Element ? event.target : null;
      if (isField(target)) return fieldKey(event, target);

      event.preventDefault();
    };

    const onKeyUp = (event: KeyboardEvent) => pressed.delete(event.key);
    const onBlur = () => pressed.clear();

    window.addEventListener('keydown', onKeyDown, true);
    window.addEventListener('keyup', onKeyUp, true);
    window.addEventListener('blur', onBlur);
    return () => {
      window.removeEventListener('keydown', onKeyDown, true);
      window.removeEventListener('keyup', onKeyUp, true);
      window.removeEventListener('blur', onBlur);
    };
  }, [status]);

  useEffect(() => {
    const prevent = (event: Event) => event.preventDefault();
    const preventZoom = (event: WheelEvent) => {
      if (event.ctrlKey) event.preventDefault();
    };

    window.addEventListener('wheel', preventZoom, { passive: false });
    window.addEventListener('contextmenu', prevent);
    window.addEventListener('dragstart', prevent);
    return () => {
      window.removeEventListener('wheel', preventZoom);
      window.removeEventListener('contextmenu', prevent);
      window.removeEventListener('dragstart', prevent);
    };
  }, []);
};
