import { sharedNative } from './native';

/** Built-in synthesized key clicks for `playKeySound`. */
export type KeySoundId = 'classic' | 'soft' | 'mech' | 'type' | 'bubble' | 'water';

/** Options for `playKeySound`. */
export interface KeySoundOptions {
  /** 0–1, default 1. */
  volume?: number;
  /** Playback rate 0.5–2 (also shifts pitch), default 1. */
  rate?: number;
  /** Stay quiet when the phone is on silent or vibrate, default `true`. */
  respectSilent?: boolean;
}

/** Options for `vibrateKey`. */
export interface VibrateOptions {
  /** 1–255, default 128. Ignored before Android 8. */
  amplitude?: number;
  /** Stay still when the phone is on silent, default `true`. */
  respectSilent?: boolean;
}

/** Plays a low-latency key click. Unlike `playClickSound`, it has its own volume and pitch and
 * ignores the system key-click setting. Works in the host app too, e.g. for previews. The first
 * play of a sound only loads it — call `preloadKeySound` ahead of time. 
 *
 * Android + iOS — on iOS the keyboard needs "Allow Full Access". */
export function playKeySound(id: KeySoundId, options: KeySoundOptions = {}): void {
  const { volume = 1, rate = 1, respectSilent = true } = options;
  sharedNative()?.playKeySound?.(id, volume, rate, respectSilent);
}

/** Loads a sound so its first `playKeySound` is audible. */
export function preloadKeySound(id: KeySoundId): void {
  sharedNative()?.preloadKeySound?.(id);
}

/** Vibrates for `ms` milliseconds — a tunable alternative to `performHapticFeedback`.
 *
 * Android + iOS (partial) — iOS plays one haptic tap at `amplitude`; `ms` and `respectSilent` have
 * no effect, and the keyboard needs "Allow Full Access". */
export function vibrateKey(ms: number, options: VibrateOptions = {}): void {
  const { amplitude = 128, respectSilent = true } = options;
  sharedNative()?.vibrateKey?.(Math.round(ms), Math.round(amplitude), respectSilent);
}
