import { isEnvBrowser } from './misc';

const ANSWER_TIME = 500;

interface Post {
  name: string;
  data: Record<string, unknown>;
}

const queue: Post[] = [];
let sending = false;

export async function fetchNui<T = any>(eventName: string, data?: any, mockData?: T): Promise<T> {
  if (isEnvBrowser()) return (mockData ?? ({} as T));

  const resourceName = (window as any).GetParentResourceName();

  try {
    const response = await fetch(`nui://${resourceName}/${eventName}`, {
      method: 'post',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(data ?? {}),
    });

    return await response.json();
  } catch {
    return {} as T;
  }
}

const deliver = async () => {
  if (sending) return;
  sending = true;

  while (queue.length > 0) {
    const { name, data } = queue.shift()!;
    await Promise.race([
      fetchNui(name, data),
      new Promise((resolve) => window.setTimeout(resolve, ANSWER_TIME)),
    ]);
  }

  sending = false;
};

/** Whether the post at the end of the queue is worthless once the new one exists. */
const replaces = (last: Post | undefined, name: string, data: Record<string, unknown>) => {
  if (!last || last.name !== name) return false;
  if (name === 'layout' || name === 'attention') return true;
  return name === 'number' && last.data.key === data.key && last.data.done === false;
};

/** Posts in order, one at a time: the client scripts depend on the order. */
export const send = (name: string, data: Record<string, unknown> = {}) => {
  const last = queue[queue.length - 1];

  if (replaces(last, name, data)) last.data = { ...data };
  else queue.push({ name, data: { ...data } });

  deliver();
};

export const sendFile = (what: string, name?: string, other?: string | boolean) =>
  send('file', { what, name, other });
