import { getEditor } from '../../hooks/useEditor';
import { send } from '../../utils/fetchNui';
import { keyText } from '../../utils/text';

export const act = (id: string) => send('action', { id });

export const nameOfAction = (id: string) => getEditor().actionById[id]?.name ?? id;

export const keysOf = (id: string) => keyText(getEditor().actionById[id]?.keys[0]);

export const withKeys = (label: string, id: string) => {
  const keys = keysOf(id);
  return keys ? `${label} (${keys})` : label;
};

/** `delete` has a second key, close to the hand that flies. */
export const removeKeys = () => keyText(getEditor().actionById.delete?.keys[1]) || keysOf('delete');
