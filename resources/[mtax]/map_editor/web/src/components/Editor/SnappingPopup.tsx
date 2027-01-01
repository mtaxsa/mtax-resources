import React from 'react';
import { useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { count } from '../../utils/text';
import type { Choice, Mode } from '../types';
import { Check } from '../ui/Check';
import { Chip, Label, Note } from '../ui/layout';
import { openPopup, Popup } from '../ui/Popup';
import { setTool } from './changes';

type ChoiceKey = 'snapTo' | 'step' | 'turnStep' | 'pivot';

const snapToChoices = (): Choice<string>[] => [
  { value: 'steps', name: t('snap.steps') },
  { value: 'grid', name: t('snap.grid') },
  { value: 'boxes', name: t('snap.boxes') },
];

const stepChoices = (): Choice<number>[] =>
  [0.01, 0.1, 0.25, 0.5, 1, 5].map((value) => ({ value, name: `${count(value)} m` }));

const TURN_STEPS: Choice<number>[] = [1, 5, 15, 45, 90].map((value) => ({ value, name: `${value}°` }));

const pivotChoices = (): Choice<string>[] => [
  { value: 'middle', name: t('snap.pivot_middle') },
  { value: 'each', name: t('snap.pivot_each') },
  { value: 'last', name: t('snap.pivot_last') },
];

interface PickProps<K extends ChoiceKey> {
  label: string;
  name: K;
  choices: Choice<Mode[K]>[];
}

const Pick = <K extends ChoiceKey>({ label, name, choices }: PickProps<K>) => {
  const current = useEditor((editor) => editor.mode[name]);

  return (
    <>
      <Label>{label}</Label>
      <div className="flex flex-wrap gap-5">
        {choices.map((choice) => (
          <Chip key={choice.name} on={choice.value === current} onClick={() => setTool(name, choice.value)}>
            {choice.name}
          </Chip>
        ))}
      </div>
    </>
  );
};

const SnappingPopup: React.FC<{ anchor: Element }> = ({ anchor }) => {
  const mode = useEditor((editor) => editor.mode);

  return (
    <Popup anchor={anchor} className="flex w-440 flex-col gap-8 p-14">
      <Pick label={t('snap.to')} name="snapTo" choices={snapToChoices()} />
      <Pick label={t('snap.step')} name="step" choices={stepChoices()} />
      <Pick label={t('snap.turn_step')} name="turnStep" choices={TURN_STEPS} />
      <Pick label={t('snap.pivot')} name="pivot" choices={pivotChoices()} />
      <Check
        label={t('snap.slide')}
        value={mode.slide}
        onChange={(value) => setTool('slide', value)}
      />
      <Check
        label={t('snap.lean')}
        value={mode.lean}
        onChange={(value) => setTool('lean', value)}
      />
      <Note>{t('snap.note')}</Note>
    </Popup>
  );
};

export const openSnapping = (anchor: Element) => {
  openPopup(anchor, () => <SnappingPopup anchor={anchor} />);
};
