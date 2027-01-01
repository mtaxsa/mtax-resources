/** What the client scripts would send, to see the page in a common browser with `npm start`. */

const ACTIONS: [string, string, string, ...string[]][] = [
  ['save', 'Salvar', 'Arquivo', 'ctrl+s'],
  ['saveAs', 'Salvar como...', 'Arquivo', 'ctrl+shift+s'],
  ['open', 'Abrir...', 'Arquivo', 'ctrl+o'],
  ['test', 'Testar andando', 'Arquivo', 'f5'],
  ['undo', 'Desfazer', 'Editar', 'ctrl+z'],
  ['redo', 'Refazer', 'Editar', 'ctrl+y'],
  ['delete', 'Apagar', 'Editar', 'delete', 'x'],
  ['duplicate', 'Duplicar', 'Editar', 'ctrl+d'],
  ['move', 'Mover', 'Ferramentas', '1'],
  ['turn', 'Girar', 'Ferramentas', '2'],
  ['size', 'Tamanho', 'Ferramentas', '3'],
  ['drop', 'Soltar no chão', 'Ferramentas', 'end'],
  ['frame', 'Enquadrar', 'Ver', 'f'],
  ['sight', 'Modo mira', 'Ver', 'tab'],
  ['search', 'Procurar uma ação', 'Ajuda', 'ctrl+p'],
  ['help', 'Como usar', 'Ajuda', 'f1'],
];

const ITEMS = [
  { id: 1, type: 'object', name: 'Portão da base', label: 'gate_autoL', model: 971, group: 'Entrada' },
  { id: 2, type: 'object', name: '', label: 'lamppost3', model: 1226, group: 'Entrada' },
  { id: 3, type: 'vehicle', name: '', label: 'Infernus', model: 411, group: '' },
  { id: 4, type: 'ped', name: 'Guarda', label: 'modelo 71', model: 71, group: '' },
  { id: 5, type: 'marker', name: '', label: 'Marcador', model: 0, group: '' },
  { id: 6, type: 'removal', name: '', label: 'veg_palm04', model: 622, group: '' },
];

const CHOSEN = {
  ...ITEMS[0],
  typeName: 'Objeto',
  x: 1544.21,
  y: -1675.4,
  z: 13.55,
  rx: 0,
  ry: 0,
  rz: 90,
  sx: 1,
  sy: 1,
  sz: 1,
  interior: 0,
  dimension: 0,
  attributes: { frozen: 'true' },
};

const post = (action: string, data: unknown) => window.postMessage({ action, data }, '*');

export const playMock = () => {
  post('enter', {
    actions: ACTIONS.map(([id, name, group, ...keys]) => ({ id, name, group, keys })),
    vehicles: { stock: [{ id: 411, name: 'Infernus' }, { id: 560, name: 'Sultan' }] },
    people: { stock: [{ id: 0, name: 'CJ' }, { id: 71, name: 'Segurança' }] },
    interior: 0,
    dimension: 0,
  });

  post('mode', {
    tool: 'move',
    step: 0.25,
    turnStep: 15,
    snapTo: 'steps',
    pivot: 'middle',
    speed: 30,
    sensitivity: 1,
    placing: '',
    snap: true,
    sight: false,
    far: 3000,
  });

  post('state', {
    name: 'minha_base',
    unsaved: true,
    canUndo: true,
    editors: 1,
    others: 0,
    counts: { object: 2, vehicle: 1, ped: 1, marker: 1, removal: 1 },
  });

  post('maps', { names: ['minha_base', 'garagem'], current: 'minha_base', autosave: '_autosave' });
  post('items', { rows: ITEMS.map((item) => ({ ...item, hidden: false, locked: false })), reset: true });
  post('selection', { count: 1, items: 1, ids: [1], kind: 'item', id: 1, item: CHOSEN, size: [8.9, 0.4, 7.2] });
};
