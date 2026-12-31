import React, { useState } from 'react';
import { t } from '../../i18n';
import { Dialog } from '../ui/Dialog';
import { Label, Note } from '../ui/layout';
import { TextField } from '../ui/TextField';

interface Props {
  title: string;
  name: string;
  answer: string;
  close: () => void;
  onName: (name: string) => void;
}

const cleanName = (name: string) =>
  name
    .trim()
    .replace(/\.map$/, '')
    .replace(/\s+/g, '_')
    .replace(/[^\w-]/g, '');

export const NameDialog: React.FC<Props> = ({ title, name, answer, close, onName }) => {
  const [typed, setTyped] = useState(name);
  const clean = cleanName(typed);

  const confirm = () => {
    if (!clean) return false;
    onName(clean);
  };

  return (
    <Dialog
      title={title}
      close={close}
      answers={[{ name: t('answer.cancel') }, { name: answer, primary: true, run: confirm }]}
    >
      <Label>{t('file.name')}</Label>
      <TextField fixed limit={48} placeholder={t('file.name_example')} value={typed} onType={setTyped} />
      <Note>
        {clean ? t('file.will_be', { name: clean }) : t('file.name_rule')}
      </Note>
    </Dialog>
  );
};
