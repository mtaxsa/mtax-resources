import React, { useState } from 'react';
import { showToast } from '../../hooks/useToasts';
import { t } from '../../i18n';
import { setAttribute } from '../Editor/changes';
import { Dialog } from '../ui/Dialog';
import { Line } from '../ui/layout';
import { TextField } from '../ui/TextField';

interface Props {
  close: () => void;
}

export const AttributeDialog: React.FC<Props> = ({ close }) => {
  const [name, setName] = useState('');
  const [value, setValue] = useState('');

  const add = () => {
    const key = name.trim().replace(/\s+/g, '_');

    if (!/^[A-Za-z_][\w:.-]*$/.test(key)) {
      showToast(t('item.add_rule'), 'error');
      return false;
    }

    setAttribute(key, value);
  };

  return (
    <Dialog
      title={t('item.add')}
      close={close}
      answers={[{ name: t('answer.cancel') }, { name: t('answer.add'), primary: true, run: add }]}
    >
      <Line label={t('field.name')}>
        <TextField placeholder={t('item.type_example')} value={name} onType={setName} />
      </Line>
      <Line label={t('field.value')}>
        <TextField limit={512} placeholder={t('item.value_example')} value={value} onType={setValue} />
      </Line>
    </Dialog>
  );
};
