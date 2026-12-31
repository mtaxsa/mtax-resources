import React from 'react';
import { useToasts, type ToastKind } from '../../hooks/useToasts';
import { Icon } from './Icon';

const MARKS: Partial<Record<ToastKind, React.ReactNode>> = {
  error: <Icon name="warn" className="size-20 stroke-[1.7] text-[rgb(196_46_32)]" />,
  success: <Icon name="check" className="size-20 stroke-[1.7] text-[rgb(28_128_60)]" />,
};

export const Toasts: React.FC = () => {
  const toasts = useToasts();

  return (
    <div className="pointer-events-none absolute left-1/2 top-136 z-5 flex -translate-x-1/2 flex-col items-center gap-8">
      {toasts.map((toast) => (
        <div
          key={toast.key}
          className="flex max-w-900 items-center gap-10 rounded-lg bg-chosen px-18 py-11 font-bold text-dark shadow-[0_0.8rem_2.4rem_rgb(0_0_0/0.45)]"
        >
          {MARKS[toast.kind]}
          <span>{toast.text}</span>
        </div>
      ))}
    </div>
  );
};
