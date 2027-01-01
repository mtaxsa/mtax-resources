import { closeLayer, getLayers } from '../hooks/useLayers';
import { send } from './fetchNui';

export const held = { shift: false, control: false };

const giveUps = new WeakMap<Element, () => void>();
const told = { typing: false, busy: false, listing: false };
let closedAnchor: Element | null = null;

export const isField = (node: Element | null): node is HTMLInputElement =>
  Boolean(node && node.matches('input, textarea'));

/** What a field does when Escape leaves it. */
export const onGiveUp = (field: Element, giveUp: () => void) => {
  giveUps.set(field, giveUp);
};

/** Tells the client script who owns the keyboard: the page or the game. */
export const announce = () => {
  const active = document.activeElement;
  const now = {
    typing: isField(active),
    busy: getLayers().length > 0,
    listing: Boolean(active && active.matches('[data-list]')),
  };

  if (now.typing === told.typing && now.busy === told.busy && now.listing === told.listing) return;

  Object.assign(told, now);
  send('attention', now);
};

export const leaveField = () => {
  const active = document.activeElement;
  if (active instanceof HTMLElement && active !== document.body) active.blur();
};

export const giveUpField = () => {
  const active = document.activeElement;
  if (!isField(active)) return;
  giveUps.get(active)?.();
  active.blur();
};

export const escape = () => {
  const active = document.activeElement;
  const top = getLayers()[getLayers().length - 1];

  if (isField(active)) {
    giveUpField();
    if (!top || top.modal) return;
  }

  if (top) closeLayer(top.key);
};

const nodeOf = (key: number) => document.querySelector(`[data-layer="${key}"]`);

const watchHeld = (event: KeyboardEvent) => {
  const released = event.type === 'keyup';
  held.shift = released && event.key === 'Shift' ? false : event.shiftKey;
  held.control = released && event.key === 'Control' ? false : event.ctrlKey;
};

/** Leaves the field and closes the layers that were not clicked. */
const pressOutside = (event: PointerEvent) => {
  const target = event.target as Element;
  const active = document.activeElement;
  const outside = active && active !== document.body && !active.parentElement?.contains(target);
  if (outside) leaveField();

  for (const layer of [...getLayers()].reverse()) {
    if (layer.modal || nodeOf(layer.key)?.contains(target)) return;
    if (layer.anchor?.contains(target)) closedAnchor = layer.anchor;
    closeLayer(layer.key);
  }
};

/** The click on the button of an open menu only closes it. */
const swallowClick = (event: MouseEvent) => {
  const anchor = closedAnchor;
  closedAnchor = null;
  if (anchor?.contains(event.target as Element)) event.stopPropagation();
};

export const watchFocus = () => {
  const later = () => window.setTimeout(announce, 0);

  window.addEventListener('keydown', watchHeld, true);
  window.addEventListener('keyup', watchHeld, true);
  document.addEventListener('focusin', announce);
  document.addEventListener('focusout', later);
  document.addEventListener('pointerdown', pressOutside, true);
  document.addEventListener('click', swallowClick, true);

  return () => {
    window.removeEventListener('keydown', watchHeld, true);
    window.removeEventListener('keyup', watchHeld, true);
    document.removeEventListener('focusin', announce);
    document.removeEventListener('focusout', later);
    document.removeEventListener('pointerdown', pressOutside, true);
    document.removeEventListener('click', swallowClick, true);
  };
};
