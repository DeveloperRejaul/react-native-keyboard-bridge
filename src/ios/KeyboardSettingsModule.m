#import <React/RCTBridgeModule.h>
#import <React/RCTEventEmitter.h>
#import "SharedServicesMethods.h"

// Bridges the Swift KeyboardSettingsModule (exposed to the ObjC runtime as "KeyboardSettings" via
// @objc(KeyboardSettings)) into React Native — Swift can't use RCT_EXTERN_MODULE itself.
@interface RCT_EXTERN_MODULE(KeyboardSettings, RCTEventEmitter)

SHARED_SERVICES_METHODS

RCT_EXTERN_METHOD(openInputMethodSettings)
RCT_EXTERN_METHOD(isKeyboardEnabled:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(isKeyboardSelected:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(startKeyboardStateUpdates)
RCT_EXTERN_METHOD(stopKeyboardStateUpdates)
RCT_EXTERN_METHOD(persistImage:(NSString *)uri
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(prunePersistedImages:(NSArray<NSString *> *)keepUris)
@end
