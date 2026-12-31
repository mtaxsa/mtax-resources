import React, { useEffect } from 'react';
import { useEditor } from '../hooks/useEditor';
import { usePageGuards } from '../hooks/usePageGuards';
import { t, useLanguage } from '../i18n';
import { isEnvBrowser } from '../utils/misc';
import { Editor } from './Editor/Editor';
import { HoverLabel } from './Editor/HoverLabel';
import { Sight } from './Editor/Sight';
import { useMessages } from './Editor/useMessages';
import { Layers } from './ui/Layers';
import { Toasts } from './ui/Toasts';

const LEFT_WIDTH = '33.5rem';
const RIGHT_WIDTH = '43.5rem';

const App: React.FC = () => {
  const language = useLanguage().meta.code;
  const status = useEditor((editor) => editor.status);
  const hasLeft = useEditor((editor) => editor.left !== '');
  const hasRight = useEditor((editor) => editor.right !== '');

  useMessages();
  usePageGuards();

  useEffect(() => {
    if (!isEnvBrowser()) return;
    document.body.style.background = '#6f8fa8';
    import('../utils/browserMock').then(({ playMock }) => playMock());
  }, []);

  if (status === 'off') return <Toasts />;

  const widths = {
    '--left': hasLeft ? LEFT_WIDTH : '0rem',
    '--right': hasRight ? RIGHT_WIDTH : '0rem',
  } as React.CSSProperties;

  return (
    <div key={language} style={widths}>
      <Editor />
      {status === 'sight' && <Sight />}
      <HoverLabel />

      {status === 'test' && (
        <div className="absolute left-1/2 top-24 flex -translate-x-1/2 gap-12 rounded-lg bg-glass px-18 py-9">
          <strong className="text-brand">{t('bar.testing')}</strong>
          <span>{t('bar.test_back')}</span>
        </div>
      )}

      <Layers />
      <Toasts />
    </div>
  );
};

export default App;
