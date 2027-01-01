import React, { useEffect, useRef } from 'react';
import { openLayer } from '../../hooks/useLayers';
import { t } from '../../i18n';
import { Button } from './Button';
import { IconButton } from './IconButton';

export interface Answer {
  name: string;
  /** Returning false keeps the dialog open. */
  run?: () => boolean | void;
  primary?: boolean;
  danger?: boolean;
}

interface Props {
  title: string;
  answers: Answer[];
  close: () => void;
  size?: string;
  bodyClassName?: string;
  children: React.ReactNode;
}

export const Dialog: React.FC<Props> = ({
  title,
  answers,
  close,
  size = 'w-580',
  bodyClassName = '',
  children,
}) => {
  const ref = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const field = ref.current?.querySelector('input');
    field?.focus();
    field?.select();
  }, []);

  const onKeyDown = (event: React.KeyboardEvent<HTMLDivElement>) => {
    const first = ref.current?.querySelector('input');
    if (event.key !== 'Enter' || event.target !== first) return;
    ref.current?.querySelector<HTMLButtonElement>('[data-answer]')?.click();
  };

  return (
    <div className="pointer-events-auto absolute inset-0 z-1 grid place-items-center bg-[rgb(8_8_12/0.55)]">
      <div
        ref={ref}
        onKeyDown={onKeyDown}
        className={`flex max-h-[86vh] flex-col rounded-xl border border-line bg-panel shadow-[0_2rem_6rem_rgb(0_0_0/0.55)] ${size}`}
      >
        <header className="flex items-center justify-between pb-4 pl-20 pr-12 pt-14">
          <strong className="text-xl text-ink-bright">{title}</strong>
          <IconButton icon="close" title={t('answer.close')} onClick={close} />
        </header>

        <div className={`flex min-h-0 flex-col gap-10 overflow-y-auto px-20 pb-18 pt-10 ${bodyClassName}`}>
          {children}
        </div>

        <footer className="grid auto-cols-fr grid-flow-col gap-8 px-20 pb-20">
          {answers.map((answer) => (
            <Button
              key={answer.name}
              label={answer.name}
              answer={answer.primary}
              size="tall"
              tone={answer.danger ? 'danger' : answer.primary ? 'primary' : 'plain'}
              onClick={() => {
                if (answer.run?.() !== false) close();
              }}
            />
          ))}
        </footer>
      </div>
    </div>
  );
};

export const openDialog = (render: (close: () => void) => React.ReactNode, onClose?: () => void) =>
  openLayer(render, { modal: true, onClose });

/** A question with a text and its answers. */
export const askDialog = (title: string, text: React.ReactNode, answers: Answer[], onClose?: () => void) =>
  openDialog(
    (close) => (
      <Dialog title={title} answers={answers} close={close}>
        <p>{text}</p>
      </Dialog>
    ),
    onClose
  );
