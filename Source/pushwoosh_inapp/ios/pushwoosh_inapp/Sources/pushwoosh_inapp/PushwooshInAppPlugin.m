#import "PushwooshInAppPlugin.h"

// No channel: the package only links the PushwooshInApp module, the native SDK picks it up by itself.
@implementation PushwooshInAppPlugin
+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar>*)registrar {
}

@end
