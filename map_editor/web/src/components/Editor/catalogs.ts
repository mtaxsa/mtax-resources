import { patchEditor } from '../../hooks/useEditor';
import { buildCatalog } from '../../utils/catalog';
import type { CatalogPayload, ModelKind } from '../types';

let payloads: Partial<Record<ModelKind, CatalogPayload>> = {};

/** Builds the lists of models again, with what is new; the folders have names in the current language. */
export const loadCatalogs = (fresh: typeof payloads = {}) => {
  payloads = { ...payloads, ...fresh };

  patchEditor({
    catalogs: {
      object: buildCatalog('object', payloads.object),
      vehicle: buildCatalog('vehicle', payloads.vehicle),
      ped: buildCatalog('ped', payloads.ped),
    },
  });
};
