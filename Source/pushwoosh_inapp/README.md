## Installation

Install the library from pub:

```yaml
dependencies:
pushwoosh_inapp: '^2.3.28'
```

Use the same version as `pushwoosh_flutter` and upgrade the two together. Nothing else is needed in the iOS or
Android project: the package brings the native modules it uses on Swift Package Manager, CocoaPods and Gradle.

## What it does

- **Inline banners** on iOS and Android: banners from the Control Panel shown inside the app's own screens, in a
  slot widget drawn by the native SDK, or as data for apps that draw banners themselves.
- **Native in-app messages on iOS**: the package adds the `PushwooshInApp` module of the native iOS SDK, see
  [Native in-app messages on iOS](#native-in-app-messages-on-ios).

## Inline banners

```dart
import 'package:pushwoosh_inapp/pushwoosh_inapp.dart';
```

### Slot widget

Put `PushwooshInlineSlot` with a slot id where the banner goes. The slot id is set in the Control Panel and is the
same for iOS and Android.

```dart
Column(children: [
  const DealsView(),
  const PushwooshInlineSlot(slotId: 'home_top'),
  const RecentlyViewedView(),
])
```

In a list whose children change (items loaded above the slot, a growing feed), give the slot a key
(`PushwooshInlineSlot(key: const ValueKey('home_top'), slotId: 'home_top')`): without it Flutter may build a new native
view for the slot, and the banner appears again with its animation.

The widget takes no visible height while the slot has no banner (0.01 logical pixels, so that Flutter paints it as
the first item of a list or in a `SliverToBoxAdapter`). The native SDK requests the slot when the widget first
appears on screen (and again at a session start and after a confirmed `setUserId`), draws the banner and the widget
grows to the banner's height with an animation; an empty answer or a closed banner collapses it back. A banner counts
as shown once at least half of it stays on screen for 0.3 s; taps and the close button are reported too. Received
banners are kept on the device and shown again after a relaunch.

#### What counts as on screen

The native SDK measures the banner by its own view, and Flutter clips and covers that view only when it draws it. The
widget therefore hands the native view the part of the slot Flutter actually draws:

- **Scroll views.** The banner is clipped to the scroll view it sits in, so a slot at the bottom of a list above a
  `NavigationBar` or `BottomNavigationBar`, or at the top under the `AppBar`, counts only the part visible inside the
  list. A header pinned in the same `CustomScrollView` (`SliverAppBar(pinned: true)`) clips it as well.
- **Routes.** While another route is open over the slot's route - a dialog, a bottom sheet, a menu, a page with
  `opaque: false` - the banner is hidden and not counted; it comes back when the route closes. A page that covers the
  screen hides it as well, since Flutter stops drawing the route below.

Not taken into account, so the banner can count as shown under them:

- widgets painted over the slot in the same route: a `Stack` overlay, a `FloatingActionButton`;
- an app bar or a navigation bar the body is drawn behind (`Scaffold(extendBodyBehindAppBar: true)`,
  `Scaffold(extendBody: true)`), or one pinned over the list outside its scroll view;
- a route pushed to another `Navigator` than the slot's own, for example a dialog on the root navigator while the slot
  is inside a tab's nested navigator.

### Own rendering: banners as data

```dart
try {
  await PushwooshInline.requestSlots(['perk_card']);
} on PushwooshInlineException catch (e) {
  // e.code, e.message
}
final banner = await PushwooshInline.banner('perk_card'); // null = the slot is empty
if (banner != null) {
  // draw banner.payload / banner.html, then:
  PushwooshInline.trackShown(banner.slotId, banner.bannerId);
  // on a tap:     PushwooshInline.trackClick(banner.slotId, banner.bannerId, 'cta');
  // on a close:   PushwooshInline.dismiss(banner.slotId, banner.bannerId);
}
```

`PushwooshInlineBanner` has `slotId`, `bannerId`, `version`, `format` (`native` or `html`), `html`, `payload`
(string values), `expireDate` (`null` = never expires) and `isTest`. Reading a banner does not count as a show: call
`trackShown` once the app put it on screen. A show is counted once per banner version.

`requestSlots` takes up to 10 slots. Manual requests are limited to 5 per session, then one per 3 minutes; slots in a
`PushwooshInlineSlot` are requested without it. A failed request throws `PushwooshInlineException` and the slots keep
their banners. Its `code` is the same on iOS and Android:

| Code | Constant | Meaning |
|---|---|---|
| 0 | `other` | Transport failure (no network, server or HTTP error); on iOS the message starts with the error domain and code |
| 1 | `invalidArgument` | No slot ids left after dropping empty ones and duplicates, or more than 10 slots |
| 2 | `endpointUnavailable` | No inline banners endpoint (a reverse proxy without the device API path) |
| 3 | `rateLimited` | The manual request limit is reached |
| 4 | `invalidResponse` | The server answered without a `slots` object |
| 5 | `ownerChanged` | A user change is not confirmed yet, or the user or the app changed during the request |

The native codes map one to one: iOS errors of the `com.pushwoosh.inline` domain are 1-5 and its transport errors
are 0; Android `PushwooshInlineException` codes are 0-5.

### Events

```dart
PushwooshInline.onSlotUpdated.listen((e) => print('${e.slotId}: ${e.banner?.bannerId ?? 'empty'}'));
PushwooshInline.onSlotShown.listen((e) => print('shown ${e.banner!.bannerId}'));
PushwooshInline.onSlotClicked.listen((e) => print('clicked ${e.elementId ?? 'banner'}'));
PushwooshInline.onSlotDismissed.listen((e) => print('closed ${e.banner!.bannerId}'));
```

`onSlotUpdated` comes only when a slot changes, as in the native SDKs: a new banner arrives, or a slot that had a
banner becomes empty (`banner` is `null`). A slot that was empty and stays empty after the server's answer gets no
event; an empty slot widget takes no visible height from the start.

The events come for slot widgets and for banners the app draws itself. While Dart listens to any of the streams the
plugin is the native SDK's inline delegate (iOS `Pushwoosh.inline.delegate`) and listener (Android
`PushwooshInline.listener`): a delegate or listener the app sets in native code replaces it, and the Dart streams
then get nothing.

### Color scheme

```dart
PushwooshInline.colorScheme = PushwooshInlineColorScheme.dark;
```

- `app` (default): the theme of the Flutter app. The banner is light or dark by the brightness of the theme around
  the `PushwooshInlineSlot` widgets (`Theme` of `MaterialApp`, `CupertinoTheme`) and follows it when the app switches
  its theme, whatever the device setting is.
- `system`: the device appearance setting.
- `light`, `dark`: always light or dark.

The scheme is one for all slots of the app.

## Native in-app messages on iOS

The package adds the `PushwooshInApp` module of the native iOS SDK to the app. The module shows native in-app
messages: the ones the Pushwoosh server sends and the ones shown with `Pushwoosh.getInstance.presentInApp(config)`.
For them adding the package to `pubspec.yaml` is the whole integration.

- **Swift Package Manager** (Flutter 3.44+, or 3.27 - 3.43 with Swift Package Manager on): `pushwoosh_flutter`
  does not bring the module. Without `pushwoosh_inapp` the app shows no native in-app messages and `presentInApp`
  does nothing; the log shows the warning `native in-app detected but PushwooshInApp module is not linked, skipping`
  for an in-app from the server and `presentInApp skipped: the native In-App module is not linked` for a
  `presentInApp` call. HTML in-app messages (Rich Media) do not need the module.
- **CocoaPods**: `pushwoosh_flutter` still brings the module, so for native in-app messages the package adds
  nothing there. Keeping it in `pubspec.yaml` is safe and keeps native in-app messages when the project moves to
  Swift Package Manager.

On Android `pushwoosh_flutter` shows native in-app messages by itself; there the package adds inline banners only.
