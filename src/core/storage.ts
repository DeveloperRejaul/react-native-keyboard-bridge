import { listen, sharedNative } from './native';

/**
 * Key/value storage shared by the host app and the keyboard, which have separate JS runtimes.
 * Persisted natively; a write from either side reaches the other live. Not encrypted — don't
 * store secrets.
 *
 * Android + iOS. On iOS the two are separate processes, so set `keyboard.ios.appGroup` in app.json
 * (see docs/api.md); without it each keeps its own copy. The keyboard can only write there once
 * the user grants "Allow Full Access".
 */

/** Stores `value`, or removes the key when `value` is `null`. */
export function setSharedItem(key: string, value: string | null): void {
  sharedNative()?.setSharedItem?.(key, value);
}

/** Resolves the stored value, or `null`. */
export function getSharedItem(key: string): Promise<string | null> {
  return sharedNative()?.getSharedItem?.(key) ?? Promise.resolve(null);
}

/** Fires when `key` changes, from either runtime. Does not deliver the current value — read
 * that with `getSharedItem`. Returns an unsubscribe function. */
export function subscribeSharedItem(
  key: string,
  listener: (value: string | null) => void,
): () => void {
  sharedNative()?.watchSharedItems?.();
  const subscription = listen<{ key: string; value: string | null }>(
    sharedNative(),
    'onSharedItemChanged',
    (event) => {
      if (event.key === key) listener(event.value);
    },
  );
  return () => subscription.remove();
}
