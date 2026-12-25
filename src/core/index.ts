export type {
  EditorInfoDescriptor,
  ExtractedText,
  SelectionChangeDescriptor,
} from './bridge';

export {
  // Text editing
  commitText,
  deleteSurroundingText,
  setSelection,
  getTextBeforeCursor,
  getTextAfterCursor,
  getSelectedText,
  getExtractedText,
  sendKeyEvent,
  performEditorAction,
  getCursorCapsMode,
  // Composing text
  setComposingText,
  setComposingRegion,
  finishComposingText,
  // Batch edit
  beginBatchEdit,
  endBatchEdit,
  // IME switching / dismissal
  switchToPreviousInputMethod,
  switchToNextInputMethod,
  hideKeyboard,
  // Editor info
  getCurrentEditorInfo,
  onEditorInfoChange,
  onSelectionChange,
  // Feedback
  performHapticFeedback,
  playClickSound,
  // Constants
  KeyEventCodes,
  EditorActions,
  CapsModeRequest,
  SoundEffect,
} from './bridge';

export {
  openInputMethodSettings,
  showInputMethodPicker,
  isKeyboardEnabled,
  isKeyboardSelected,
  onKeyboardStateChange,
  persistImage,
  prunePersistedImages,
} from './settings';
export type { KeyboardState } from './settings';

export { isKeyboardRuntime } from './native';

export { getSharedItem, setSharedItem, subscribeSharedItem } from './storage';

export type { KeySoundId, KeySoundOptions, VibrateOptions } from './feedback';
export { playKeySound, preloadKeySound, vibrateKey } from './feedback';

export type { ClipboardHistoryOptions } from './clipboard';
export {
  CLIPBOARD_HISTORY_KEY,
  copySelection,
  cutSelection,
  pasteClipboard,
  getClipboardText,
  setClipboardHistoryEnabled,
  undo,
  redo,
} from './clipboard';

export type { KeyboardHeight } from './window';
export { setKeyboardHeight } from './window';

// -- Platform-agnostic pieces (no react-native dependency) — gesture/swipe-typing logic and
// word prediction. Kept in this same package (not a separate one a consumer would need to
// install) so `yarn add react-native-keyboard-bridge` is the only install step. --

export type { Key, KeyRow, KeyAction } from './layouts/types';
export type { KeyGeometry } from './layouts/geometry';
export { computeGeometry } from './layouts/geometry';

export type { TouchPoint } from './gestures/swipe';
export { keysAlongPath } from './gestures/swipe';

export type { WordPredictor, SuggestOptions } from './prediction/types';
export { StaticDictionaryPredictor } from './prediction/staticDictionary';
