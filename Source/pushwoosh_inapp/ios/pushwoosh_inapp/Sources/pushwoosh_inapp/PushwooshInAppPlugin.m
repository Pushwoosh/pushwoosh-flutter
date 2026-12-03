#import "PushwooshInAppPlugin.h"
#import <PushwooshFramework/PushwooshFramework.h>
#import <PushwooshBridge/PushwooshBridge-Swift.h>
#import <PushwooshInApp/PushwooshInApp-Swift.h>

static NSString *const kInlineSlotViewType = @"pushwoosh_inapp/inline_slot";
static NSString *const kInlineErrorDomain = @"com.pushwoosh.inline";

static id PWInlineBannerValue(PushwooshInlineBanner *banner) {
    if (!banner) {
        return [NSNull null];
    }
    return @{
        @"slotId": banner.slotId,
        @"bannerId": banner.bannerId,
        @"version": @(banner.version),
        @"format": banner.format,
        @"html": banner.html ?: [NSNull null],
        @"payload": banner.payload,
        @"expireDate": banner.expireDate ? @((long long)banner.expireDate.timeIntervalSince1970) : [NSNull null],
        @"isTest": @(banner.isTest),
    };
}

// The codes match Android's PushwooshInlineException: inline errors keep 1-5, a transport error of any other domain is 0.
static FlutterError *PWInlineFlutterError(NSError *error) {
    if ([error.domain isEqualToString:kInlineErrorDomain] && error.code >= 1 && error.code <= 5) {
        return [FlutterError errorWithCode:[@(error.code) stringValue] message:error.localizedDescription details:nil];
    }
    NSString *message = [NSString stringWithFormat:@"%@ %ld: %@", error.domain, (long)error.code, error.localizedDescription];
    return [FlutterError errorWithCode:@"0" message:message details:nil];
}

static id PWInlineArgument(FlutterMethodCall *call, NSString *key) {
    id value = [call.arguments isKindOfClass:[NSDictionary class]] ? call.arguments[key] : nil;
    return value == [NSNull null] ? nil : value;
}

// Holds the slot view and clips it to the part of the screen Flutter draws the slot in, hidden while a route
// is open over the slot: the native SDK counts a banner as shown by its own view geometry, and Flutter clips
// platform views and covers them with its routes only when it draws them.
@interface PWInlineSlotContainer : UIView
@property (nonatomic, readonly) PushwooshInlineView *slotView;
@property (nonatomic) CGFloat bannerHeight;
- (instancetype)initWithSlotId:(NSString *)slotId;
- (void)setFlutterClip:(NSArray *)clip hidden:(BOOL)hidden;
@end

@implementation PWInlineSlotContainer {
    UIView *_clipView;
    BOOL _hasFlutterClip;
    CGRect _flutterClip;
    CFRunLoopObserverRef _observer;
}

- (instancetype)initWithSlotId:(NSString *)slotId {
    if (self = [super initWithFrame:CGRectZero]) {
        _clipView = [[UIView alloc] initWithFrame:CGRectZero];
        _clipView.clipsToBounds = YES;
        [self addSubview:_clipView];
        _slotView = [[PushwooshInlineView alloc] initWithSlotId:slotId];
        [_clipView addSubview:_slotView];
    }
    return self;
}

- (void)dealloc {
    [self stopFollowingFrames];
}

- (void)setFlutterClip:(NSArray *)clip hidden:(BOOL)hidden {
    _hasFlutterClip = clip.count == 4;
    if (_hasFlutterClip) {
        CGFloat left = [clip[0] doubleValue], top = [clip[1] doubleValue];
        _flutterClip = CGRectMake(left, top, [clip[2] doubleValue] - left, [clip[3] doubleValue] - top);
    }
    self.hidden = hidden;
    [self applyClip];
}

- (void)setBannerHeight:(CGFloat)bannerHeight {
    _bannerHeight = bannerHeight;
    [self applyClip];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self applyClip];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (self.window) {
        [self followFrames];
    } else {
        [self stopFollowingFrames];
    }
}

// Flutter moves platform views while it composes a frame: the clip catches up right before Core Animation commits it.
- (void)followFrames {
    if (_observer) {
        return;
    }
    __weak PWInlineSlotContainer *weakSelf = self;
    _observer = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1999999,
                                                   ^(CFRunLoopObserverRef observer, CFRunLoopActivity activity) {
        [weakSelf applyClip];
    });
    CFRunLoopAddObserver(CFRunLoopGetMain(), _observer, kCFRunLoopCommonModes);
}

- (void)stopFollowingFrames {
    if (_observer) {
        CFRunLoopObserverInvalidate(_observer);
        CFRelease(_observer);
        _observer = NULL;
    }
}

- (void)applyClip {
    CGRect visible = self.bounds;
    UIView *host = _hasFlutterClip ? [self flutterView] : nil;
    if (host) {
        visible = CGRectIntersection(visible, [host convertRect:_flutterClip toView:self]);
        if (CGRectIsNull(visible)) {
            visible = CGRectZero;
        }
    }
    if (!CGRectEqualToRect(_clipView.frame, visible)) {
        _clipView.frame = visible;
    }
    // The SDK measures the on-screen share against this view's height, so it keeps the full banner height while the slot grows.
    CGRect slotFrame = CGRectMake(-visible.origin.x, -visible.origin.y, self.bounds.size.width, MAX(self.bounds.size.height, _bannerHeight));
    if (!CGRectEqualToRect(_slotView.frame, slotFrame)) {
        _slotView.frame = slotFrame;
    }
}

- (UIView *)flutterView {
    Class flutterViewClass = NSClassFromString(@"FlutterView");
    for (UIView *view = self.superview; view; view = view.superview) {
        if (flutterViewClass && [view isKindOfClass:flutterViewClass]) {
            return view;
        }
    }
    return self.window;
}

@end

@interface PWInlineSlotPlatformView : NSObject <FlutterPlatformView>
@property (nonatomic) PWInlineSlotContainer *container;
@property (nonatomic) FlutterMethodChannel *channel;
@end

@implementation PWInlineSlotPlatformView

- (instancetype)initWithViewId:(int64_t)viewId slotId:(NSString *)slotId messenger:(NSObject<FlutterBinaryMessenger> *)messenger {
    if (self = [super init]) {
        NSString *name = [NSString stringWithFormat:@"%@/%lld", kInlineSlotViewType, viewId];
        FlutterMethodChannel *channel = [FlutterMethodChannel methodChannelWithName:name binaryMessenger:messenger];
        _channel = channel;
        _container = [[PWInlineSlotContainer alloc] initWithSlotId:slotId];
        __weak PWInlineSlotContainer *weakContainer = _container;
        _container.slotView.onHeightChange = ^(CGFloat height) {
            weakContainer.bannerHeight = height;
            [channel invokeMethod:@"heightChanged" arguments:@(height)];
        };
        [channel setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) {
            if ([@"setVisibleArea" isEqualToString:call.method]) {
                id clip = PWInlineArgument(call, @"clip");
                [weakContainer setFlutterClip:[clip isKindOfClass:[NSArray class]] ? clip : nil
                                       hidden:[PWInlineArgument(call, @"hidden") boolValue]];
                result(nil);
            } else {
                result(FlutterMethodNotImplemented);
            }
        }];
    }
    return self;
}

- (void)dealloc {
    [_channel setMethodCallHandler:nil];
}

- (UIView *)view {
    return _container;
}

@end

@interface PWInlineSlotFactory : NSObject <FlutterPlatformViewFactory>
@property (nonatomic, weak) NSObject<FlutterBinaryMessenger> *messenger;
@end

@implementation PWInlineSlotFactory

- (NSObject<FlutterMessageCodec> *)createArgsCodec {
    return [FlutterStandardMessageCodec sharedInstance];
}

- (NSObject<FlutterPlatformView> *)createWithFrame:(CGRect)frame viewIdentifier:(int64_t)viewId arguments:(id)args {
    NSString *slotId = [args isKindOfClass:[NSDictionary class]] && [args[@"slotId"] isKindOfClass:[NSString class]] ? args[@"slotId"] : @"";
    return [[PWInlineSlotPlatformView alloc] initWithViewId:viewId slotId:slotId messenger:self.messenger];
}

@end

@interface PushwooshInAppPlugin () <FlutterStreamHandler, PWInlineDelegate>
@property (nonatomic) FlutterEventSink eventSink;
@end

@implementation PushwooshInAppPlugin

+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar>*)registrar {
    PushwooshInAppPlugin *instance = [PushwooshInAppPlugin new];
    FlutterMethodChannel *channel = [FlutterMethodChannel methodChannelWithName:@"pushwoosh_inapp" binaryMessenger:[registrar messenger]];
    [registrar addMethodCallDelegate:instance channel:channel];
    FlutterEventChannel *events = [FlutterEventChannel eventChannelWithName:@"pushwoosh_inapp/inline_events" binaryMessenger:[registrar messenger]];
    [events setStreamHandler:instance];
    PWInlineSlotFactory *factory = [PWInlineSlotFactory new];
    factory.messenger = [registrar messenger];
    [registrar registerViewFactory:factory withId:kInlineSlotViewType];
}

- (void)handleMethodCall:(FlutterMethodCall*)call result:(FlutterResult)result {
    Class<PWInline> inlineBanners = [Pushwoosh inline];
    NSString *slotId = PWInlineArgument(call, @"slotId");
    NSString *bannerId = PWInlineArgument(call, @"bannerId");
    if ([@"requestSlots" isEqualToString:call.method]) {
        NSArray<NSString *> *slotIds = PWInlineArgument(call, @"slotIds") ?: @[];
        [inlineBanners requestSlots:slotIds completion:^(NSError *error) {
            result(error ? PWInlineFlutterError(error) : nil);
        }];
    } else if ([@"banner" isEqualToString:call.method]) {
        result(PWInlineBannerValue([inlineBanners bannerForSlot:slotId ?: @""]));
    } else if ([@"trackShown" isEqualToString:call.method]) {
        [inlineBanners trackShownForSlot:slotId ?: @"" bannerId:bannerId ?: @""];
        result(nil);
    } else if ([@"trackClick" isEqualToString:call.method]) {
        [inlineBanners trackClickForSlot:slotId ?: @"" bannerId:bannerId ?: @"" elementId:PWInlineArgument(call, @"elementId")];
        result(nil);
    } else if ([@"dismiss" isEqualToString:call.method]) {
        [inlineBanners dismissSlot:slotId ?: @"" bannerId:bannerId ?: @""];
        result(nil);
    } else if ([@"setColorScheme" isEqualToString:call.method]) {
        NSString *scheme = PWInlineArgument(call, @"colorScheme");
        PWInlineColorScheme value = PWInlineColorSchemeApp;
        if ([@"system" isEqualToString:scheme]) {
            value = PWInlineColorSchemeSystem;
        } else if ([@"light" isEqualToString:scheme]) {
            value = PWInlineColorSchemeLight;
        } else if ([@"dark" isEqualToString:scheme]) {
            value = PWInlineColorSchemeDark;
        }
        [inlineBanners setColorScheme:value];
        result(nil);
    } else {
        result(FlutterMethodNotImplemented);
    }
}

#pragma mark - FlutterStreamHandler

- (FlutterError *)onListenWithArguments:(id)arguments eventSink:(FlutterEventSink)events {
    self.eventSink = events;
    [[Pushwoosh inline] setDelegate:self];
    return nil;
}

- (FlutterError *)onCancelWithArguments:(id)arguments {
    self.eventSink = nil;
    if ([[Pushwoosh inline] delegate] == self) {
        [[Pushwoosh inline] setDelegate:nil];
    }
    return nil;
}

#pragma mark - PWInlineDelegate

- (void)sendEvent:(NSString *)event slotId:(NSString *)slotId banner:(PushwooshInlineBanner *)banner elementId:(NSString *)elementId {
    if (self.eventSink) {
        self.eventSink(@{@"event": event, @"slotId": slotId, @"banner": PWInlineBannerValue(banner), @"elementId": elementId ?: [NSNull null]});
    }
}

- (void)inlineSlot:(NSString *)slotId didUpdate:(PushwooshInlineBanner *)banner {
    [self sendEvent:@"updated" slotId:slotId banner:banner elementId:nil];
}

- (void)inlineSlot:(NSString *)slotId didShow:(PushwooshInlineBanner *)banner {
    [self sendEvent:@"shown" slotId:slotId banner:banner elementId:nil];
}

- (void)inlineSlot:(NSString *)slotId didClick:(PushwooshInlineBanner *)banner elementId:(NSString *)elementId {
    [self sendEvent:@"clicked" slotId:slotId banner:banner elementId:elementId];
}

- (void)inlineSlot:(NSString *)slotId didDismiss:(PushwooshInlineBanner *)banner {
    [self sendEvent:@"dismissed" slotId:slotId banner:banner elementId:nil];
}

@end
