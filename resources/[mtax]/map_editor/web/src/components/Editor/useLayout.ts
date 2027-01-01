import { useLayoutEffect } from 'react';
import { useEditor } from '../../hooks/useEditor';
import { send } from '../../utils/fetchNui';

export const VIEW_ID = 'view';

const sendLayout = () => {
  const box = document.getElementById(VIEW_ID)?.getBoundingClientRect();
  if (!box) return;

  send('layout', {
    left: box.left / window.innerWidth,
    top: box.top / window.innerHeight,
    right: box.right / window.innerWidth,
    bottom: box.bottom / window.innerHeight,
  });
};

/** Tells the client script which part of the screen the panels leave free. */
export const useLayout = () => {
  const editing = useEditor((editor) => editor.status === 'edit');
  const hasLeft = useEditor((editor) => editor.left !== '');
  const hasRight = useEditor((editor) => editor.right !== '');
  const scale = useEditor((editor) => editor.scale);

  useLayoutEffect(() => {
    if (!editing) return;

    sendLayout();
    window.addEventListener('resize', sendLayout);
    return () => window.removeEventListener('resize', sendLayout);
  }, [editing, hasLeft, hasRight, scale]);
};
