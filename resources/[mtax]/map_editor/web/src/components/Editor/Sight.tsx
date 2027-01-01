import React from 'react';
import { Hints } from './Hints';

const LINE = 'absolute bg-white shadow-[0_0_0_1px_rgb(0_0_0/0.55)]';

/** Without panels: only the crosshair in the middle of the screen. */
export const Sight: React.FC = () => (
  <>
    <div className="absolute left-1/2 top-1/2">
      <i className={`${LINE} bottom-6 -ml-1 h-11 w-2`} />
      <i className={`${LINE} top-6 -ml-1 h-11 w-2`} />
      <i className={`${LINE} right-6 -mt-1 h-2 w-11`} />
      <i className={`${LINE} left-6 -mt-1 h-2 w-11`} />
    </div>

    <Hints
      className="absolute bottom-24 left-1/2 flex -translate-x-1/2 gap-24 whitespace-nowrap rounded-lg bg-glass px-20 py-9 text-sm text-ink-dim"
      keyClassName=""
    />
  </>
);
