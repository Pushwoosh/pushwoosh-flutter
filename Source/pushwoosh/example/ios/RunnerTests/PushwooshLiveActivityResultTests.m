//
//  PushwooshLiveActivityResultTests.m
//  RunnerTests
//
//  Created by Pushwoosh on 2026
//

#import <XCTest/XCTest.h>

#import <Flutter/Flutter.h>

#import <pushwoosh_flutter/PushwooshPlugin.h>

/**
 * Every Live Activity method call must reach its FlutterResult: Dart awaits the returned future,
 * and a branch that never replies leaves that `await` hanging for the rest of the app session.
 * The value itself is not asserted - on a simulator `defaultStart` may succeed or fail depending
 * on the OS - only that a reply arrives and that the method is handled.
 */
@interface PushwooshLiveActivityResultTests : XCTestCase
@end

@implementation PushwooshLiveActivityResultTests

- (void)assertReplyForMethod:(NSString *)method arguments:(id)arguments {
    XCTestExpectation *replied = [self expectationWithDescription:method];
    FlutterMethodCall *call = [FlutterMethodCall methodCallWithMethodName:method arguments:arguments];

    [[PushwooshPlugin new] handleMethodCall:call result:^(id _Nullable value) {
        XCTAssertNotEqual(value, FlutterMethodNotImplemented, @"%@ is not handled", method);
        [replied fulfill];
    }];

    [self waitForExpectations:@[replied] timeout:5];
}

- (void)testDefaultSetupReplies {
    [self assertReplyForMethod:@"defaultSetup" arguments:nil];
}

- (void)testDefaultStartReplies {
    [self assertReplyForMethod:@"defaultStart"
                     arguments:@{@"activityId": @"sdk-1177-test",
                                 @"attributes": @{@"title": @"test"},
                                 @"content": @{@"status": @"test"}}];
}

@end
