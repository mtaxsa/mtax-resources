import React, { Fragment } from 'react';
import { t } from '../../i18n';
import { Dialog } from '../ui/Dialog';
import { keysOf } from './actions';

type HelpRow = [string, string];

interface Props {
  close: () => void;
}

const keys = (...ids: string[]) => ids.map((id) => keysOf(id) || t('key.none'));

const buildHelp = (): [string, HelpRow[]][] => [
  [
    t('help.screen'),
    [
      [keys('panels')[0], t('help.panels')],
      [keys('smaller', 'bigger').join(t('help.and')), t('help.scale')],
    ],
  ],
  [
    t('help.look'),
    [
      [t('key.right_button'), t('help.look_button')],
      [t('key.wheel'), t('help.wheel')],
      [t('key.middle_button'), t('help.middle')],
      [t('key.alt_left'), t('help.orbit')],
      [keys('frame')[0], t('help.frame')],
    ],
  ],
  [
    t('help.choose'),
    [
      [t('key.click'), t('help.click')],
      [t('key.shift_click'), t('help.shift_click')],
      [
        t('key.drag'),
        t('help.drag'),
      ],
      [keys('onlyMap')[0], t('help.only_map')],
      [t('key.double_click'), t('help.double_click')],
    ],
  ],
  [
    t('help.change'),
    [
      [t('help.handles'), t('help.handles_text')],
      [
        keys('grabMove', 'grabTurn', 'grabSize').join(', '),
        t('help.grab'),
      ],
      [
        t('key.arrows'),
        t('help.arrows'),
      ],
      [
        t('help.fields'),
        t('help.fields_text'),
      ],
      [keys('drop')[0], t('hint.drop')],
      [keys('copyPlace')[0], t('help.copy_place')],
    ],
  ],
  [
    t('help.place'),
    [
      [
        t('help.left_panels'),
        t('help.left_panels_text'),
      ],
      [t('help.list_arrows'), t('help.list_arrows_text')],
      [
        keys('paste', 'duplicate').join(t('help.and')),
        t('help.paste'),
      ],
      [keys('grabMove')[0], t('help.take')],
      [t('help.repeat_tab'), t('help.repeat_text')],
    ],
  ],
  [
    t('menu.remove'),
    [
      [keys('delete')[0], t('help.delete')],
      [t('help.removed_panel'), t('help.removed_text')],
      [keys('sight')[0], t('help.sight')],
    ],
  ],
  [
    t('help.files'),
    [
      ['maps/', t('help.maps')],
      [t('help.auto'), t('help.auto_text')],
      [t('help.resource'), t('help.resource_text')],
    ],
  ],
];

export const HelpDialog: React.FC<Props> = ({ close }) => (
  <Dialog title={t('help.title')} close={close} size="w-1280" answers={[{ name: t('answer.understood'), primary: true }]}>
    <div className="grid grid-cols-2 gap-x-40">
      {buildHelp().map(([title, rows]) => (
        <section key={title} className="flex flex-col gap-8 pb-14 pt-6">
          <h3 className="font-bold text-ink-bright">{title}</h3>
          <dl className="grid grid-cols-[17rem_1fr] gap-x-14 gap-y-7 text-md leading-[1.35]">
            {rows.map(([key, what]) => (
              <Fragment key={what}>
                <dt className="text-rose">{key}</dt>
                <dd>{what}</dd>
              </Fragment>
            ))}
          </dl>
        </section>
      ))}
    </div>
  </Dialog>
);
