import React from 'react';
import { useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import type { Mode } from '../types';
import { keysOf, removeKeys } from './actions';

type Hint = [string, string];

const hintsFor = (mode: Mode, hasSelection: boolean): Hint[] => {
  if (mode.placing) {
    return [
      [t('key.click'), t('hint.place')],
      [t('key.shift_click'), t('hint.place_more')],
      [t('key.wheel'), t('hint.turn_on', { axis: mode.axis || 'Z' })],
      ['R', t('hint.change_axis')],
      ['G', t('hint.off_ground')],
      ['Esc', t('hint.cancel')],
    ];
  }

  if (mode.fresh) {
    return [
      [t('hint.arrows'), t('hint.adjust')],
      [t('hint.other_model'), t('hint.swaps')],
      [keysOf('grabMove'), t('hint.take')],
      [keysOf('drop'), t('hint.drop')],
      [keysOf('delete'), t('hint.delete')],
    ];
  }

  if (mode.holding) {
    return [
      ['X Y Z', t('hint.lock_axis')],
      [t('key.digits'), t('hint.type')],
      ['Shift', t('hint.slow')],
      ['Ctrl', t('hint.snap')],
      ['Esc', t('hint.cancel')],
    ];
  }

  if (mode.measuring) {
    return [
      [t('key.click'), t('hint.points')],
      ['Esc', t('hint.leave_ruler')],
    ];
  }

  if (mode.sight) {
    return [
      [t('key.click'), t('hint.pick')],
      [removeKeys(), t('hint.remove')],
      [keysOf('duplicate'), t('hint.duplicate')],
      ['W A S D Q E', t('hint.fly')],
      [t('key.wheel'), t('hint.speed')],
      [keysOf('undo'), t('hint.undo')],
      [keysOf('save'), t('hint.save')],
      [keysOf('sight'), t('hint.back')],
    ];
  }

  if (mode.looking) {
    return [
      ['W A S D', t('hint.fly')],
      ['Q E', t('hint.down_up')],
      ['Shift', t('hint.fast')],
      [t('key.wheel'), t('hint.speed_now', { speed: Math.round(mode.speed) })],
    ];
  }

  if (hasSelection) {
    return [
      [keysOf('frame'), t('hint.frame')],
      [keysOf('grabMove'), t('hint.move')],
      [keysOf('duplicate'), t('hint.duplicate')],
      [keysOf('drop'), t('hint.drop')],
      [keysOf('delete'), t('hint.delete')],
    ];
  }

  return [
    [t('key.right_button'), t('hint.look')],
    [keysOf('sight'), t('hint.sight')],
    [keysOf('search'), t('hint.search')],
    [keysOf('help'), t('hint.help')],
  ];
};

interface Props {
  className: string;
  keyClassName: string;
}

export const Hints: React.FC<Props> = ({ className, keyClassName }) => {
  const mode = useEditor((editor) => editor.mode);
  const hasSelection = useEditor((editor) => editor.selection.count > 0);
  useEditor((editor) => editor.actions);

  return (
    <div className={className}>
      {hintsFor(mode, hasSelection)
        .filter(([key]) => key)
        .map(([key, what]) => (
          <span key={what}>
            <b className={`text-ink-bright ${keyClassName}`}>{key}</b>
            {` ${what}`}
          </span>
        ))}
    </div>
  );
};
