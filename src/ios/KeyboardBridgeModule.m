#import <React/RCTBridgeModule.h>
#import <React/RCTEventEmitter.h>
#import "SharedServicesMethods.h"

// Bridges KeyboardBridgeModule.swift's @objc(KeyboardBridge) methods to JS as
// NativeModules.KeyboardBridge — see that file's own doc comment and docs/adr/ADR-008.
@interface RCT_EXTERN_MODULE(KeyboardBridge, RCTEventEmitter)

SHARED_SERVICES_METHODS

RCT_EXTERN_METHOD(commitText:(NSString *)text)
RCT_EXTERN_METHOD(deleteSurroundingText:(nonnull NSNumber *)before after:(nonnull NSNumber *)after)
RCT_EXTERN_METHOD(getTextBeforeCursor:(nonnull NSNumber *)length
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(getTextAfterCursor:(nonnull NSNumber *)length
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(getSelectedText:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(getCursorCapsMode:(nonnull NSNumber *)reqModes
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(switchToPreviousInputMethod)
RCT_EXTERN_METHOD(switchToNextInputMethod)
RCT_EXTERN_METHOD(performHapticFeedback)
RCT_EXTERN_METHOD(playClickSound:(NSString *)effect)
RCT_EXTERN_METHOD(setKeyboardHeights:(nonnull NSNumber *)window visible:(nonnull NSNumber *)visible)
RCT_EXTERN_METHOD(copySelection)
RCT_EXTERN_METHOD(cutSelection)
RCT_EXTERN_METHOD(pasteClipboard)
RCT_EXTERN_METHOD(getClipboardText:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setClipboardHistoryEnabled:(BOOL)enabled
                  storageKey:(NSString *)storageKey
                  maxItems:(nonnull NSNumber *)maxItems)

// Android-only (see KeyboardBridgeModule.swift's per-method comments) — still bridged, as
// safe no-ops, not omitted.
RCT_EXTERN_METHOD(setSelection:(nonnull NSNumber *)start end:(nonnull NSNumber *)end)
RCT_EXTERN_METHOD(getExtractedText:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(sendKeyEvent:(nonnull NSNumber *)keyCode)
RCT_EXTERN_METHOD(performEditorAction:(nonnull NSNumber *)actionCode)
RCT_EXTERN_METHOD(setComposingText:(NSString *)text newCursorPosition:(nonnull NSNumber *)newCursorPosition)
RCT_EXTERN_METHOD(setComposingRegion:(nonnull NSNumber *)start end:(nonnull NSNumber *)end)
RCT_EXTERN_METHOD(finishComposingText)
RCT_EXTERN_METHOD(beginBatchEdit)
RCT_EXTERN_METHOD(endBatchEdit)
RCT_EXTERN_METHOD(undo)
RCT_EXTERN_METHOD(redo)
RCT_EXTERN_METHOD(hideKeyboard)
RCT_EXTERN_METHOD(getCurrentEditorInfo:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)

@end
