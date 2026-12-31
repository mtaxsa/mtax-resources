import React from 'react';
import { weatherChoices } from '../../data';
import { getEditor, patchEditor, useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import { setClock, setTool, setView } from '../Editor/changes';
import type { Realm } from '../types';
import { Button } from '../ui/Button';
import { Check } from '../ui/Check';
import { ChoiceField } from '../ui/ChoiceField';
import { Columns, Line, Note, Section } from '../ui/layout';
import { NumberField } from '../ui/NumberField';
import { Tab } from './tab';

const FAR_MIN = 200;
const FAR_MAX = 6000;
const FAR_USUAL = 3000;
const DAY = 24 * 60;

const moments = (): [string, number][] => [
  [t('world.morning'), 7],
  [t('world.day'), 12],
  [t('world.evening'), 19],
  [t('world.night'), 0],
];

const twoDigits = (value: number) => String(value).padStart(2, '0');

const setNpcs = (npcs: boolean) => {
  patchEditor({ map: { ...getEditor().map, npcs } });
  send('world', { npcs });
};

const setRealm = (fields: Partial<Realm>, done: boolean) => {
  const realm = { ...getEditor().realm, ...fields };
  patchEditor({ realm });
  if (done) send('realm', { ...realm });
};

export const WorldTab: React.FC = () => {
  const clock = useEditor((editor) => editor.clock);
  const mode = useEditor((editor) => editor.mode);
  const realm = useEditor((editor) => editor.realm);
  const npcs = useEditor((editor) => editor.map.npcs === true);

  const setTime = (time: number) => setClock({ hour: Math.floor(time / 60), minute: time % 60 });

  return (
    <Tab title={t('rail.world')} detail={t('world.only_you')}>
      <Section title={t('world.time')} className="mt-7 pb-7">
        <Line label={t('world.hour')}>
          <span>{`${twoDigits(clock.hour)}:${twoDigits(clock.minute)}`}</span>
        </Line>
        <input
          type="range"
          min={0}
          max={DAY - 1}
          step={5}
          value={clock.hour * 60 + clock.minute}
          onChange={(event) => setTime(Number(event.target.value))}
          className="day-slider"
        />
        <Columns count={4}>
          {moments().map(([name, hour]) => (
            <Button key={name} label={name} onClick={() => setTime(hour * 60)} />
          ))}
        </Columns>
        <Check label={t('world.freeze')} value={clock.frozen} onChange={(frozen) => setClock({ frozen })} />
        <Line label={t('world.weather')}>
          <ChoiceField value={clock.weather} choices={weatherChoices()} onChange={(weather) => setClock({ weather })} />
        </Line>
      </Section>

      <Section title={t('world.view')} className="mt-7 pb-7">
        <Line label={t('world.far')}>
          <NumberField
            value={mode.far}
            onChange={(far) => setView({ far })}
            decimals={0}
            whole
            min={FAR_MIN}
            max={FAR_MAX}
            speed={5}
            nudge={100}
            suffix=" m"
          />
          <Button className="flex-none" label={t('world.usual')} onClick={() => setView({ far: FAR_USUAL })} />
        </Line>
        <Check label={t('world.fog')} value={mode.fog === true} onChange={(fog) => setView({ fog })} />
        <Check label={t('world.npcs')} value={npcs} onChange={setNpcs} />
        <Note>
          {t('world.view_note')}
        </Note>
      </Section>

      <Section title={t('world.where')} className="mt-7 pb-7">
        <Line label={t('field.interior')}>
          <NumberField
            value={realm.interior}
            onChange={(interior, { done }) => setRealm({ interior }, done)}
            decimals={0}
            whole
            min={0}
            max={255}
            speed={0.05}
          />
        </Line>
        <Line label={t('field.dimension')}>
          <NumberField
            value={realm.dimension}
            onChange={(dimension, { done }) => setRealm({ dimension }, done)}
            decimals={0}
            whole
            min={0}
            max={65535}
            speed={0.1}
          />
        </Line>
        <Note>{t('world.where_note')}</Note>
      </Section>

      <Section title={t('world.camera')} className="mt-7 pb-7">
        <Line label={t('world.speed')}>
          <NumberField
            value={mode.speed}
            onChange={(speed) => setTool('speed', speed)}
            decimals={1}
            min={1}
            max={400}
            speed={0.2}
            suffix=" m/s"
          />
        </Line>
        <Line label={t('world.mouse')}>
          <NumberField
            value={mode.sensitivity}
            onChange={(sensitivity) => setTool('sensitivity', sensitivity)}
            decimals={2}
            min={0.1}
            max={5}
            speed={0.005}
          />
        </Line>
        <Note>{t('world.camera_note')}</Note>
      </Section>
    </Tab>
  );
};
