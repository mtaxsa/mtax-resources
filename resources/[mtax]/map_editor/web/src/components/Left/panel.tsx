import React from 'react';
import { Button } from '../ui/Button';

export const PanelBody: React.FC<{ children: React.ReactNode }> = ({ children }) => (
  <div className="flex h-full flex-col gap-10">{children}</div>
);

export const PanelFoot: React.FC<{ children: React.ReactNode }> = ({ children }) => (
  <div className="flex flex-col gap-8 pt-4">{children}</div>
);

interface BannerProps {
  text: string;
  answer: string;
  onAnswer: () => void;
}

export const Banner: React.FC<BannerProps> = ({ text, answer, onAnswer }) => (
  <div className="flex items-center justify-between gap-10 rounded-md border border-brand/55 bg-raised py-8 pl-12 pr-8 text-ink-bright">
    <span>{text}</span>
    <Button size="small" label={answer} onClick={onAnswer} />
  </div>
);
