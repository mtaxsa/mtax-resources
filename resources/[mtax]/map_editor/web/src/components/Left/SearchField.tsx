import React from 'react';
import { TextField } from '../ui/TextField';

interface Props {
  placeholder: string;
  value: string;
  onType: (value: string) => void;
  onKey?: (event: React.KeyboardEvent<HTMLInputElement>) => boolean;
  inputRef?: React.RefObject<HTMLInputElement>;
}

export const SearchField: React.FC<Props> = (props) => (
  <TextField icon="search" limit={60} fixed clears keepOnEnter {...props} />
);
