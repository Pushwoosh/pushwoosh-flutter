## 2.3.28

### New Features
- `pushwoosh_inapp`: inline banners on iOS and Android. `PushwooshInlineSlot` shows a banner set in the Control Panel inside the app's own screen, and `PushwooshInline` gives the banner data to apps that draw it themselves

### Native SDKs
- Android SDK: 6.17.5 (was 6.17.4)
- iOS SDK: 7.3.3 (was 7.3.2)
- https://github.com/Pushwoosh/pushwoosh-android-sdk/releases
- https://github.com/Pushwoosh/pushwoosh-ios-sdk/releases

---

## 2.3.27

### Breaking Changes
- iOS, Swift Package Manager: `pushwoosh_flutter` no longer brings the native In-App module; add the new `pushwoosh_inapp` package to keep native in-app messages and `presentInApp`. CocoaPods apps are not affected
- iOS: `PWInboxStyle` fields `unreadImage`, `listEmptyImage`, `listErrorImage`, `highlightColor` and `dividerColor` have no effect on the new inbox screen

### New Features
- New package `pushwoosh_inapp`: adds the native iOS In-App module to the app, no Dart API
- iOS: `presentInboxUI` now shows InboxKit, the inbox screen of the native SDK, with message cards, Control Panel tabs, pinned messages and message buttons
- iOS: new `PWInboxStyle` settings for InboxKit: swipe to delete, automatic read, dark theme, pinning, message buttons and `handleMessageTap`
- iOS: `PushwooshInbox.onMessageTap` reports taps on a message and on its buttons
- iOS: `PushwooshInbox.getTabs()` returns the inbox tabs configured in the Control Panel

### Bug Fixes
- Live Activities: every method now completes its Future on both platforms; `defaultStart` and `stopLiveActivity` report native errors, and Android no longer throws `MissingPluginException`
- iOS: `InboxMessage.messageType` was always null; it now carries the message type

### Native SDKs
- Android SDK: 6.17.4 (was 6.17.1)
- iOS SDK: 7.3.2 (was 7.3.0)
- https://github.com/Pushwoosh/pushwoosh-android-sdk/releases
- https://github.com/Pushwoosh/pushwoosh-ios-sdk/releases

---

## 2.3.26

### Native SDKs
- Android SDK: 6.17.1 (was 6.15.1)
- iOS SDK: 7.3.0 (was 7.2.8)
- https://github.com/Pushwoosh/pushwoosh-android-sdk/releases
- https://github.com/Pushwoosh/pushwoosh-ios-sdk/releases

---

## 2.3.25

### Breaking Changes
- iOS: the minimum deployment target is now iOS 15.0 for `pushwoosh_flutter`, `pushwoosh_inbox` and `pushwoosh_geozones`

### New Features
- iOS: the three plugins now ship as Swift packages in addition to CocoaPods pods; Flutter 3.44+ uses Swift Package Manager by default, Flutter 3.27 - 3.43 after `flutter config --enable-swift-package-manager`

### Bug Fixes
- Android: `addToApplicationIconBadgeNumber` now adds to the current badge number instead of replacing it
- iOS: Inbox message send dates are formatted the same way regardless of the device locale and calendar

### Native SDKs
- Android SDK: 6.15.1 (was 6.12.0)
- iOS SDK: 7.2.8 (was 7.2.5)
- https://github.com/Pushwoosh/pushwoosh-android-sdk/releases
- https://github.com/Pushwoosh/pushwoosh-ios-sdk/releases

---

## 2.3.24

### Added
- iOS: the push payload now carries the `foreground` and `onStart` keys, as it already did on Android

### Fixed
- iOS: `PushEvent.fromBackground` was always `false`; it now reports whether the app was in the background when the push was received or opened
- iOS: fixed a crash on receiving a push in apps that register the plugin more than once, such as add-to-app hosts with several Flutter engines
- iOS: fixed crashes on push payloads with unexpected value types
- Android: push open and deep link events were lost in apps running several Flutter engines
- Android: fixed a crash on startup in add-to-app hosts whose activity has no intent
- Android: fixed a crash when a Rich Media page called into Dart after the Flutter engine was detached
- Inbox: loading no longer fails when a message carries malformed `actionParams` or `customData`
- `Pushwoosh.initialize()` now throws `ArgumentError` for a non-string `app_id` instead of crashing the app

### Changed
- Hardened the Rich Media JavaScript bridge against malformed calls from the page
- Android: Rich Media JavaScript bridge calls and their arguments are no longer written to the log

### Updated
- Pushwoosh Android SDK updated to 6.12.0
- Pushwoosh iOS SDK updated to 7.2.5

## 2.3.23

### Added
- `setAppCode(appCode, baseUrl:)` and `getAppCode` to switch the Pushwoosh application at runtime, optionally together with the API endpoint serving it
- Optional `base_url` parameter in `Pushwoosh.initialize()`
- `presentInApp(config)` to render a native in-app message on device from a config map

### Updated
- Pushwoosh Android SDK updated to 6.10.2
- Pushwoosh iOS SDK updated to 7.2.3

## 2.3.22

### Bug Fixes
- Fixed deep links not being delivered on iOS apps using the UIScene lifecycle

### Updated
- Pushwoosh Android SDK updated to 6.9.1
- Pushwoosh iOS SDK updated to 7.1.2

## 2.3.21

### Updated
- Pushwoosh Android SDK updated to 6.9.0
- Pushwoosh iOS SDK updated to 7.0.45

## 2.3.20

### Breaking Changes
- Minimum iOS deployment target raised to 13.0. Update your Podfile accordingly:
  ```ruby
  platform :ios, '13.0'
  ```

### Updated
- Pushwoosh Android SDK updated to 6.7.64
- Pushwoosh iOS SDK updated to 7.0.38

## 2.3.19

### Bug Fixes
- Fixed silent push notifications not being delivered on Flutter 3.27+

### Updated
- Pushwoosh Android SDK updated to 6.7.63
- Pushwoosh iOS SDK updated to 7.0.34

## 2.3.18

### Breaking Changes
- Removed `sender_id` parameter from `Pushwoosh.initialize()`. The parameter was deprecated and is now fully removed — the Firebase project is determined automatically from `google-services.json`. If your code passes `sender_id` in `initialize()`, simply remove it:
  ```dart
  Pushwoosh.initialize({"app_id": "XXXXX-XXXXX"});
  ```

### Updated
- Pushwoosh Android SDK updated to 6.7.60
- Pushwoosh iOS SDK updated to 7.0.33

## 2.3.17
### Updated
- Pushwoosh Android SDK updated to 6.7.59
- Pushwoosh iOS SDK updated to 7.0.29

## 2.3.16
### Added
- Context7 MCP support for AI-assisted integration with Claude Code, Cursor, and other AI coding assistants

### Changed
- PushwooshLiveActivities is now included by default via CocoaPods subspec

### Updated
- Pushwoosh Android SDK updated to 6.7.54
- Pushwoosh iOS SDK updated to 7.0.22

## 2.3.15
### Added
- `addJavascriptInterface()` method. Use this method to call Dart functions from In-Apps

### Fixed
- Runtime errors when calling Live Activity-related methods on Android devices
- Crash in Inbox UI when opening unread notifications

### Updated
- Pushwoosh Android SDK updated to 6.7.38
- Pushwoosh iOS SDK updated to 6.11.3

## 2.3.14
### Added
- Added ```startServerCommunication```, ```stopServerCommunication``` methods
### Updated
- Pushwoosh Android SDK updated to 6.7.31
- Pushwoosh iOS SDK updated to 6.10.2

## 2.3.13
### Updated
- Pushwoosh Android SDK updated to 6.7.24
- Pushwoosh iOS SDK updated to 6.8.6

## 2.3.12
### Updated
- Pushwoosh Android SDK updated to 6.7.22
- Pushwoosh iOS SDK updated to 6.8.4

## 2.3.11
### Updated
- Pushwoosh Android SDK updated to 6.7.21
- Pushwoosh iOS SDK updated to 6.8.3

## 2.3.8
### Fixed
- Fixed the ```readMessages``` method, which caused a temporary suspension of push notifications.
### Updated
- Pushwoosh Android SDK updated to 6.7.17
- Pushwoosh iOS SDK updated to 6.7.15

## 2.3.7
### Added
- Added safeCompletionHandler to prevent multiple invocations of the completionHandler in ```_replacement_didReceiveRemoteNotification```, ensuring compatibility with other frameworks

## 2.3.6
### Fixed
- Correctly implemented swizzling for ```application:didReceiveRemoteNotification:fetchCompletionHandler:``` method.

## 2.3.5
### Added
- ```setEmail```, ```setEmails```, ```setUserEmails``` methods added

## 2.3.4
### Added
- A new flutter example app

## 2.3.3
### Fixed
- Fixed ```java.lang.IllegalStateException: Reply already submitted issue``` on Android.
- Fixed ```NullPointerException``` occurring during ```onDetachedFromEngine```.
### Updated
- Pushwoosh Android SDK updated to 6.7.16

## 2.3.2
### Fixed
- No known class method for selector ```defaultSetup```, ```defaultStart:attributes:content:``` issue fixed
### Updated
- Pushwoosh Android SDK updated to 6.7.14
- Pushwoosh iOS SDK updated to 6.7.11

## 2.3.1
### Added
- ```defaultSetup()```, ```defaultStart(String activityId, Map<String, dynamic> attributes, Map<String, dynamic> content)``` methods added

## 2.3.0
### Added
- ```registerSmsNumber```, ```registerWhatsappNumber``` methods added

## 2.2.31
### Updated
- Pushwoosh Android SDK updated to 6.7.14
- Pushwoosh iOS SDK updated to 6.7.9

## 2.2.30
### Added
- Plist Pushwoosh_PLUGIN_NOTIFICATION_HANDLER flag.
### Updated
- Pushwoosh iOS SDK updated to 6.7.8

## 2.2.29
### Improved
- Improved compatibility of the `void setShowForegroundAlert(bool value)` method with other push providers.

## 2.2.28
### Fixed
- Fixed the push notification appearance animation, which was displaying incorrectly due to a bug with duplicate notifications.

## 2.2.27
### Fixed
- Resolved an issue on iOS 18 where push notifications were received twice.

## 2.2.26
### Updated
- Pushwoosh Android SDK updated to 6.7.12

## 2.2.25
### Fixed
- No visible @interface for 'Pushwoosh' declares the selector `startLiveActivityWithToken:completion:`

## 2.2.24
### Updated
- Pushwoosh Android SDK updated to 6.7.10
- Pushwoosh iOS SDK updated to 6.5.13

## 2.2.23
### Updated
- Pushwoosh Android SDK to 6.7.8

## 2.2.22
### Updated
- Pushwoosh Android SDK to 6.7.7
- Pushwoosh iOS SDK to 6.5.11

### Added
- All `Result.success()` calls are now wrapped in try-catch blocks

## 2.2.21
### Updated
- Pushwoosh iOS SDK 6.5.9
- Pushwoosh Android SDK 6.7.5

## 2.2.20
### Added
- `startLiveActivityWithToken`, `stopLiveActivity` methods added

### Fixed
- crash on iOS in setDelegate method

### Updated
- Pushwoosh iOS SDK 6.5.8

## 2.2.19
### Fixed
- resolved the issue related to retrieving silent push notification.

## 2.2.18
### Fixed
- Issue with duplicate notifications on iOS when the app is in the foreground.

## 2.2.17
### Updated
- Pushwoosh Android SDK 6.7.0

## 2.2.16
### Changed
- Pushwoosh plugin's notification center delegate now calls implementations of delegate methods of 3rd-party push services.

## 2.2.15
### Fixed
- PushwooshInbox.loadMessages() not working on Android: Unhandled Exception: type 'String' is not a subtype of type 'Map<String, dynamic>?' #68

### Added
- Android 14 support

### Updated
- Pushwoosh Android SDK 6.6.16
- Pushwoosh iOS SDK updated to 6.5.1

## 2.2.14
### Changed
- the plugin now uses xcframework via Cocoapods instead of embedded static library

### Added
- iOS provisional pushes are supported now. To enable it, call `requestProvisionalAuthOptions()` method before calling `registerForPushNotifications()`.

### Fixed
- `Undefined symbols for architecture arm64: "_OBJC_CLASS_"` crash when `use_frameworks!` is specified in Podfile.

## 2.2.13
### Changed
- Pushwoosh Android SDK version updated to 6.6.10
- Pushwoosh iOS SDK version updated to 6.4.12

## 2.2.12
### Changed
- Pushwoosh Android SDK updated to 6.6.9
- Pushwoosh iOS SDK updated to 6.4.10

## 2.2.11
### Added
- Huawei platform support
- `setLanguage()` method for iOS and Android

### Updated
- Pushwoosh Android SDK to 6.6.5
- Pushwoosh iOS SDK to 6.4.8

## 2.1.13
### Changed
- Pushwoosh Android SDK version updated to 6.6.9
- Pushwoosh iOS SDK version updated to 6.4.10

## 2.1.12
### Changed
- Pushwoosh Android SDK updated to 6.6.7
- Pushwoosh iOS SDK updated to 6.4.8

## 2.2.10
### Changed
- `sendDate` parameter of `InboxMessage` now returns ISO8601-formatted string on both platforms

## 2.2.9
### Fixed
- Android compile issue introduced with the 2.2.8 release

## 2.2.8
### Added
- `setApplicationIconBadgeNumber()`, `addToApplicationIconBadgeNumber()`,
`getApplicationIconBadgeNumber()` methods
### Updated
- Pushwoosh iOS SDK to 6.4.5
- Pushwoosh Android SDK to 6.6.1

## 2.2.7
### Updated
- Pushwoosh Android SDK to 6.6.1
- Pushwoosh iOS SDK to 6.4.3

## 2.2.6
### Added
- customData parameter to `InboxMessage` class
### Fixed
- iOS build issue in pushwoosh_inbox module

## 2.2.5
### Added
- API to communicate with Pushwoosh Inbox endpoints directly
### Updated
- Pushwoosh Android SDK to 6.5.2
- Pushwoosh iOS SDK to 6.4.2

## 2.2.4
### Updated
- Pushwoosh Android SDK version to 6.4.4
- Pushwoosh iOS SDK to 6.3.5

## 2.2.3
### Fixed
- java.lang.NullPointerException while executing doInBackground()

### Updated
- Pushwoosh Android SDK to 6.4.1
- Pushwoosh iOS SDK to 6.3.3

## 2.2.2
### Updated
- Version of Pushwoosh iOS SDK to 6.3.2
- Version of Pushwoosh Android SDK to 6.4.0

## 2.2.1
### Fixed
- Null safety migration

## 2.2.0
### Changed
- Migrated Android plugins to the V2 embedding
- Migrated to null safety

### Updated
- iOS SDK updated to 6.3.1
- Android SDK updated to 6.3.5

## 2.1.0
### Updated
- iOS SDK updated to 6.2.5
- Android SDK updated to 6.3.3

## 2.0.3
### Fixed
- Crashes in registration callbacks when using the plugin with 3rd-party push providers

## 2.0.2
### Changes
- Removed the method that collected the list of installed packages to comply with the newest Play Store policy
- Android SDK updated to 6.2.7

## 2.0.1
### Updated
- Android SDK updated to 6.2.4

## 2.0.0
### Updated
- iOS SDK updated to 6.1.1
- Android SDK updated to 6.2.3
### Fixed
- setMultiNotificationMode() crashes on iOS
- message.customData always returning null on Android

## 1.20.1
### Updated
- iOS SDK updated to 5.23.0
- Android SDK updated to 5.22.2

## 1.20.0
### Added
- Deep links support

### Fixed
- Missing setUserId method in Android

### Updated
- Android SDK version updated to 5.22.0
- iOS SDK version updated to 5.22.0

## 1.19.1
### Updated
- Android SDK version updated to 5.21.4
- iOS SDK version updated to 5.21.0

## 1.19.0
### iOS
- Replaced UIWebView with WKWebView in iOS

### Android
- Fixed ANRs caused by push messages being processed in the main thread in Android
- Fixed incorrect inbox URL opening behaviour
- Fixed background processing that caused extra battery consumption

### Updated
- Android SDK version updated to 5.19.5
- iOS SDK version updated to 5.19.3

## 1.18.0
### Added
- setMultiNotificationMode function for android

## 1.17.1
### Fixed
- Flutter Android cannot receive push when app is on foreground

## 1.17.0
### Fixed
- An issue with opPushAccepted and onPushReceived callbacks not working when Flutter apps are opened by tap on a push notification

## 1.14.1
### Fixed
- An issue with Android app crashes on launch

### Updated
- Android SDK version updated to 5.14.4

## 1.14.0
### Fixed
- Zip Path Traversal Vulnerability

### Updated
- Android SDK version updated to 5.14.3
- iOS SDK version updated to 5.13.1

## 1.13.0
### Fixed
- Fixed an issue with Flutter app crashes on push receiving while the app is terminated
- Sample upgraded to Android X, gradle plugin version updated to 3.2.1

## 1.12.1
### Fixed
- Crash on iOS 9

## 1.12.0
### Fixed
- Flutter plugin updated to build with Swift libraries

### Updated
- Android SDK version updated to 5.12.1
- iOS SDK version updated to 5.12.1

## 1.11.0
### Updated
- Android SDK version updated to 5.11.0
- iOS SDK version updated to 5.11.0
- startLocationTracking is async now
- compatibility with flutter v0.10.0+

## 1.9.1
### Added
- pushwoosh_inbox README

### Fixed
- removed duplicates from changelog

## 1.9.0
### Updated
- Android SDK version updated to 5.9.0
- iOS SDK version updated to 5.9.0

### Added
- Message inbox support
