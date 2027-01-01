import React, { Fragment, useEffect, useState } from 'react';
import { useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { keyText } from '../../utils/text';
import { Dialog } from '../ui/Dialog';
import { Note } from '../ui/layout';

interface Props {
  close: () => void;
}

export const ShortcutsDialog: React.FC<Props> = ({ close }) => {
  const actions = useEditor((editor) => editor.actions);
  const [capturing, setCapturing] = useState('');

  useEffect(() => setCapturing(''), [actions]);

  const capture = (id: string) => {
    send('shortcut', { id });
    setCapturing(id);
  };

  const restore = () => {
    send('shortcut', { usual: true });
    return false;
  };

  return (
    <Dialog
      title={t('shortcuts.title')}
      close={close}
      size="h-[86vh] w-720"
      bodyClassName="flex-1"
      answers={[
        { name: t('shortcuts.usual'), run: restore },
        { name: t('answer.done'), primary: true },
      ]}
    >
      <Note>{t('shortcuts.note')}</Note>

      <div className="min-h-0 flex-1 overflow-y-auto pr-10">
        {actions.map((action, index) => {
          const waiting = capturing === action.id;
          const keys = action.keys.filter(Boolean).map(keyText).join(t('shortcuts.or'));

          return (
            <Fragment key={action.id}>
              {action.group !== actions[index - 1]?.group && (
                <h3 className="pb-6 pt-14 font-bold text-ink-bright">{action.group}</h3>
              )}

              <div className="flex min-h-38 items-center justify-between border-t border-line">
                <span>{action.name}</span>
                <button
                  title={t('shortcuts.hint')}
                  onClick={() => capture(action.id)}
                  className={`h-30 min-w-200 rounded-sm px-12 text-sm ${
                    waiting ? 'bg-brand text-dark' : 'bg-raised text-ink-dim hover:bg-lifted hover:text-ink-bright'
                  }`}
                >
                  {waiting ? t('shortcuts.waiting') : keys || t('shortcuts.none')}
                </button>
              </div>
            </Fragment>
          );
        })}
      </div>
    </Dialog>
  );
};
