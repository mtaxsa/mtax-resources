import React from 'react';
import type { IconName } from '../../data';
import { useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import type { Mode } from '../types';
import { Icon } from '../ui/Icon';
import { NumberField } from '../ui/NumberField';
import { withKeys } from './actions';
import { setTool } from './changes';
import { runAction } from './commands';
import { openSnapping } from './SnappingPopup';

interface ToolProps {
  icon: IconName;
  title: string;
  name?: string;
  look?: string;
  onClick: (event: React.MouseEvent<HTMLButtonElement>) => void;
}

const ToolButton: React.FC<ToolProps> = ({ icon, title, name, look, onClick }) => (
  <button
    title={title}
    onClick={onClick}
    className={`flex h-44 flex-none items-center rounded-md font-bold ${
      name ? 'gap-9 px-12' : 'w-42 justify-center'
    } ${look ?? 'hover:bg-raised hover:text-ink-bright'}`}
  >
    <Icon name={icon} />
    {name && <span className="narrow:hidden">{name}</span>}
  </button>
);

const Divider: React.FC = () => <hr className="mx-4 h-26 w-px flex-none border-0 bg-line" />;

export const Toolbar: React.FC = () => {
  const mode = useEditor((editor) => editor.mode);
  useEditor((editor) => editor.actions);

  const tool = (id: string, name: string, icon: IconName) => (
    <ToolButton
      icon={icon}
      name={name}
      title={withKeys(name, id)}
      look={mode.tool === id ? 'bg-chosen text-dark' : undefined}
      onClick={() => runAction(id)}
    />
  );

  const toggle = (id: string, key: keyof Mode, icon: IconName, title: string) => (
    <ToolButton
      icon={icon}
      title={withKeys(title, id)}
      look={mode[key] === true ? 'bg-lifted text-brand' : undefined}
      onClick={() => runAction(id)}
    />
  );

  return (
    <div className="flex min-w-0 items-center gap-4 overflow-hidden bg-tools px-7 [grid-area:tools]">
      {tool('move', t('tool.move'), 'move')}
      {tool('turn', t('tool.turn'), 'turn')}
      {tool('size', t('field.size'), 'size')}
      <Divider />

      {toggle('axes', 'own', 'axes', t('tool.axes'))}
      {toggle('snap', 'snap', 'magnet', t('tool.snap'))}
      <NumberField
        width="w-86"
        title={t('tool.step_hint')}
        value={mode.step}
        onChange={(value) => setTool('step', value)}
        min={0.001}
        max={100}
        decimals={2}
        speed={0.005}
        suffix=" m"
      />
      <NumberField
        width="w-66"
        title={t('snap.turn_step')}
        value={mode.turnStep}
        onChange={(value) => setTool('turnStep', value)}
        min={0.1}
        max={180}
        decimals={0}
        speed={0.1}
        suffix="°"
      />
      <ToolButton
        icon="gear"
        title={t('tool.snapping')}
        onClick={(event) => openSnapping(event.currentTarget)}
      />
      {toggle('measure', 'measuring', 'ruler', t('tool.measure'))}
      <Divider />

      {toggle('sight', 'sight', 'target', t('tool.sight'))}
      {toggle('boxes', 'boxes', 'mesh', t('tool.boxes'))}
      {toggle('grid', 'grid', 'uv', t('tool.grid'))}
      {toggle('passThrough', 'passThrough', 'shield', t('tool.pass_through'))}
      {toggle('onlyMap', 'onlyMap', 'layers', t('tool.only_map'))}
    </div>
  );
};
