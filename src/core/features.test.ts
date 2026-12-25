import { DeviceEventEmitter, NativeModules } from 'react-native';
import {
  CLIPBOARD_HISTORY_KEY,
  copySelection,
  cutSelection,
  getClipboardText,
  getSharedItem,
  isKeyboardRuntime,
  onKeyboardStateChange,
  pasteClipboard,
  persistImage,
  playKeySound,
  preloadKeySound,
  prunePersistedImages,
  redo,
  setClipboardHistoryEnabled,
  setKeyboardHeight,
  setSharedItem,
  subscribeSharedItem,
  undo,
  vibrateKey,
} from './index';

const bridge = NativeModules.KeyboardBridge as Record<string, jest.Mock>;
const settings = NativeModules.KeyboardSettings as Record<string, jest.Mock>;

beforeEach(() => jest.clearAllMocks());
afterEach(() => {
  NativeModules.KeyboardBridge = bridge;
  NativeModules.KeyboardSettings = settings;
});

describe('shared storage', () => {
  it('uses the keyboard module in the keyboard and the settings module in the host app', () => {
    setSharedItem('k', 'v');
    expect(bridge.setSharedItem).toHaveBeenCalledWith('k', 'v');
    expect(isKeyboardRuntime()).toBe(true);

    NativeModules.KeyboardBridge = undefined;
    setSharedItem('k', null);
    expect(settings.setSharedItem).toHaveBeenCalledWith('k', null);
    expect(isKeyboardRuntime()).toBe(false);
  });

  it('only delivers changes to the subscribed key, until unsubscribed', () => {
    const listener = jest.fn();
    const unsubscribe = subscribeSharedItem('a', listener);
    expect(bridge.watchSharedItems).toHaveBeenCalled();
    DeviceEventEmitter.emit('onSharedItemChanged', { key: 'b', value: '1' });
    DeviceEventEmitter.emit('onSharedItemChanged', { key: 'a', value: '2' });
    unsubscribe();
    DeviceEventEmitter.emit('onSharedItemChanged', { key: 'a', value: '3' });
    expect(listener.mock.calls).toEqual([['2']]);
  });
});

describe('keyboard state', () => {
  it('observes natively only while someone is subscribed', () => {
    const listener = jest.fn();
    const first = onKeyboardStateChange(listener);
    const second = onKeyboardStateChange(jest.fn());
    expect(settings.startKeyboardStateUpdates).toHaveBeenCalledTimes(1);
    DeviceEventEmitter.emit('onKeyboardStateChanged', { isEnabled: true, isSelected: false });
    expect(listener).toHaveBeenCalledWith({ isEnabled: true, isSelected: false });
    first();
    first(); // a repeated unsubscribe must not count twice
    expect(settings.stopKeyboardStateUpdates).not.toHaveBeenCalled();
    second();
    expect(settings.stopKeyboardStateUpdates).toHaveBeenCalledTimes(1);
  });
});

describe('defaults and forwarding', () => {
  it('feedback', () => {
    playKeySound('soft');
    expect(bridge.playKeySound).toHaveBeenCalledWith('soft', 1, 1, true);
    preloadKeySound('mech');
    expect(bridge.preloadKeySound).toHaveBeenCalledWith('mech');
    vibrateKey(12.4, { amplitude: 99.6, respectSilent: false });
    expect(bridge.vibrateKey).toHaveBeenCalledWith(12, 100, false);
  });

  it('clipboard', () => {
    copySelection();
    cutSelection();
    pasteClipboard();
    undo();
    redo();
    for (const name of ['copySelection', 'cutSelection', 'pasteClipboard', 'undo', 'redo']) {
      expect(bridge[name]).toHaveBeenCalledTimes(1);
    }
    setClipboardHistoryEnabled(true);
    expect(bridge.setClipboardHistoryEnabled).toHaveBeenCalledWith(true, CLIPBOARD_HISTORY_KEY, 20);
  });

  it('window height defaults to the visible height', () => {
    setKeyboardHeight({ visible: 300 });
    setKeyboardHeight({ visible: 300, window: 500 });
    expect(bridge.setKeyboardHeights.mock.calls).toEqual([[300, 300], [500, 300]]);
  });

  it('images', async () => {
    settings.persistImage.mockResolvedValue('file:///copy');
    await expect(persistImage('content://x')).resolves.toBe('file:///copy');
    prunePersistedImages(['file:///copy']);
    expect(settings.prunePersistedImages).toHaveBeenCalledWith(['file:///copy']);
  });
});

it('is safe when the platform implements none of it (iOS)', async () => {
  NativeModules.KeyboardBridge = {};
  setSharedItem('k', 'v');
  playKeySound('classic');
  vibrateKey(10);
  copySelection();
  undo();
  setKeyboardHeight({ visible: 1 });
  subscribeSharedItem('k', () => {})();
  await expect(getSharedItem('k')).resolves.toBeNull();
  await expect(getClipboardText()).resolves.toBeNull();
});
