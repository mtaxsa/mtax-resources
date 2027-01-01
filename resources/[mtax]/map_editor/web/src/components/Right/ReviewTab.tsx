import React from 'react';
import { useEditor } from '../../hooks/useEditor';
import { t } from '../../i18n';
import { send } from '../../utils/fetchNui';
import type { Issue } from '../types';
import { Button } from '../ui/Button';
import { Icon } from '../ui/Icon';
import { Note } from '../ui/layout';
import { Tab } from './tab';

/** Time for the deleted items to leave the map. */
const FIX_TIME = 700;

const askReview = () => send('review');

const fixDoubles = () => {
  send('fixDoubles');
  window.setTimeout(askReview, FIX_TIME);
};

const IssueRow: React.FC<{ issue: Issue }> = ({ issue }) => (
  <button
    onClick={() => send('go', { id: issue.id })}
    className="flex w-full items-center gap-11 rounded-md px-10 py-8 text-left hover:bg-raised"
  >
    <Icon name="warn" className="size-20 stroke-[1.7] text-warning" />
    <span className="min-w-0">
      <strong className="block overflow-hidden text-ellipsis whitespace-nowrap">{issue.name}</strong>
      <em className="block overflow-hidden text-ellipsis whitespace-nowrap text-sm text-ink-dim">
        {issue.text}
      </em>
    </span>
  </button>
);

const describe = (total: number) => {
  if (total === 0) return t('review.fine');
  return t(total === 1 ? 'review.one' : 'review.many', { count: total });
};

export const ReviewTab: React.FC = () => {
  const review = useEditor((editor) => editor.review);
  const issues = review?.issues ?? [];

  return (
    <Tab title={t('rail.review')} detail={review ? describe(review.total) : ''}>
      <Button className="w-full flex-none" label={t('review.again')} onClick={askReview} />
      {issues.some((issue) => issue.kind === 'double') && (
        <Button className="w-full flex-none" tone="primary" label={t('review.fix_doubles')} onClick={fixDoubles} />
      )}

      {review && (
        <div className="flex flex-none flex-col gap-4">
          {issues.map((issue, index) => (
            <IssueRow key={index} issue={issue} />
          ))}
          {issues.length === 0 && (
            <Note className="flex gap-8 text-good!">
              <Icon name="check" />
              {t('review.nothing')}
            </Note>
          )}
          {review.total > issues.length && <Note>{t('review.first', { count: issues.length })}</Note>}
        </div>
      )}
    </Tab>
  );
};
