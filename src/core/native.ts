import { type EmitterSubscription, NativeEventEmitter, NativeModules } from 'react-native';

/**
 * Methods registered by *both* native modules: `KeyboardBridge` (keyboard runtime) and
 * `KeyboardSettings` (host app runtime). Optional so a runtime without the library linked is safe.
 */
interface SharedNativeModule {
  addListener?(eventName: string): void;
  removeListeners?(count: number): void;
  getSharedItem?(key: string): Promise<string | null>;
  setSharedItem?(key: string, value: string | null): void;
  watchSharedItems?(): void;
  playKeySound?(id: string, volume: number, rate: number, respectSilent: boolean): void;
  preloadKeySound?(id: string): void;
  vibrateKey?(ms: number, amplitude: number, respectSilent: boolean): void;
}

/** Whichever module this JS runtime has; `undefined` when the library isn't linked. */
export function sharedNative(): SharedNativeModule | undefined {
  return NativeModules.KeyboardBridge ?? NativeModules.KeyboardSettings;
}

/** Subscribes to a native event of `module`; a no-op without a native module to emit it. */
export function listen<T>(
  module: object | undefined,
  eventName: string,
  listener: (event: T) => void,
): Pick<EmitterSubscription, 'remove'> {
  if (!module || !('addListener' in module)) return { remove: () => {} };
  const emitter = new NativeEventEmitter(module as ConstructorParameters<typeof NativeEventEmitter>[0]);
  return emitter.addListener(eventName, listener as (event: unknown) => void);
}

/**
 * Whether this code is running in the keyboard's own JS runtime rather than the host app's.
 * Both usually load the same bundle, so use this to guard module-level side effects that only
 * one of them should run.
 *
 * Android + iOS.
 */
export function isKeyboardRuntime(): boolean {
  return NativeModules.KeyboardBridge != null;
}
