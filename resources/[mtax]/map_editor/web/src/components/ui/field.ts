interface Look {
  active?: boolean;
  off?: boolean;
  fixed?: boolean;
}

/** The box shared by every field. */
export const fieldClass = ({ active, off, fixed }: Look = {}) => {
  const tone = off
    ? 'border-line bg-field opacity-45'
    : active
      ? 'border-white/35 bg-field-active'
      : 'border-line bg-field hover:bg-field-hover';

  return `flex h-38 min-w-0 items-center overflow-hidden rounded-md border ${fixed ? 'flex-none' : 'flex-1'} ${tone}`;
};
