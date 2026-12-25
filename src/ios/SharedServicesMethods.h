#import <React/RCTBridgeModule.h>

// SharedServicesModule.swift's methods, listed once for both modules that inherit them.
#define SHARED_SERVICES_METHODS                                                                   \
  RCT_EXTERN_METHOD(getSharedItem : (NSString *)key resolver : (RCTPromiseResolveBlock)           \
                        resolve rejecter : (RCTPromiseRejectBlock)reject)                         \
  RCT_EXTERN_METHOD(setSharedItem : (NSString *)key value : (nullable NSString *)value)           \
  RCT_EXTERN_METHOD(watchSharedItems)                                                             \
  RCT_EXTERN_METHOD(preloadKeySound : (NSString *)id)                                             \
  RCT_EXTERN_METHOD(playKeySound : (NSString *)id volume : (nonnull NSNumber *)                   \
                        volume rate : (nonnull NSNumber *)rate respectSilent : (BOOL)respectSilent) \
  RCT_EXTERN_METHOD(vibrateKey : (nonnull NSNumber *)ms amplitude : (nonnull NSNumber *)          \
                        amplitude respectSilent : (BOOL)respectSilent)
