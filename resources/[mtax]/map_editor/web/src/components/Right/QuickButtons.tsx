import React from 'react';
import { act, nameOfAction, withKeys } from '../Editor/actions';
import { Button } from '../ui/Button';
import { Columns } from '../ui/layout';

interface Props {
  /** Label and action of each button. */
  buttons: [string, string][];
  className?: string;
}

export const QuickButtons: React.FC<Props> = ({ buttons, className }) => (
  <Columns count={buttons.length === 2 ? 2 : 3} className={className}>
    {buttons.map(([label, id]) => (
      <Button
        key={id}
        label={label}
        size={buttons.length === 2 ? 'normal' : 'tight'}
        title={withKeys(nameOfAction(id), id)}
        onClick={() => act(id)}
      />
    ))}
  </Columns>
);
