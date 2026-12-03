## Installation

Install the library from pub:

```yaml
dependencies:
pushwoosh_inbox: '^2.3.28'
```

Use the same version as `pushwoosh_flutter` and upgrade the two together. On Flutter 3.44+ the iOS part of
both is a Swift package; `pushwoosh_inbox` 2.3.24 or older next to a newer `pushwoosh_flutter` puts the native SDK
into the app twice and the build fails with `Multiple commands produce '.../PushwooshFramework.framework'`.
See iOS Setup in the [pushwoosh_flutter README](https://pub.dev/packages/pushwoosh_flutter).

## Usage

Present the Inbox with the SDK's default appearance:

```dart
import 'package:pushwoosh_inbox/pushwoosh_inbox.dart';
...
PushwooshInbox.presentInboxUI();
```

To customize the appearance, pass a `PWInboxStyle`. Every field is optional —
the ones you leave unset keep their default value. Images are Flutter asset
paths and must be declared in your `pubspec.yaml`:

```dart
PWInboxStyle style = PWInboxStyle();
style.barTitle = "Messages";
style.barBackgroundColor = "#3AD29F";
style.accentColor = "#6750A4";
style.listEmptyMessage = "No messages yet";
style.defaultImage = "assets/images/logo.png";
PushwooshInbox.presentInboxUI(style: style);
```

### The iOS screen

On iOS `presentInboxUI` shows InboxKit, the inbox screen of the native Pushwoosh SDK: message cards (the card
kind comes from the message), the tabs configured in the Pushwoosh Control Panel, pull-to-refresh,
swipe-to-delete and the dark theme. The plugin puts it under a navigation bar with the title and a close button.
A message is marked as read once it is on screen and when the inbox closes, as InboxKit does by default.

`PWInboxStyle` on iOS:

- applied: `dateFormat`, `defaultImage` (only the placeholder of the picture in a card with a picture, shown while
  it loads or when it fails or is missing; a text card shows the message image or the app icon instead),
  `listEmptyMessage`, `listErrorMessage`, `barTitle`, `barBackgroundColor`, `barAccentColor`, `barTextColor`,
  `accentColor` (the unread mark and the selected tab), `backgroundColor` (the message card), `titleColor` and
  `descriptionColor` (all messages), `readTitleColor` and `readDescriptionColor` (read messages, over `titleColor`
  and `descriptionColor`), `dateColor`, `defaultTextColor`;
- not supported on iOS: `unreadImage`, `listEmptyImage`, `listErrorImage`, `highlightColor`, `dividerColor`;
- Android only: `imageTypeColor`, `readImageTypeColor`, `readDateColor`.

### InboxKit settings (iOS only)

These `PWInboxStyle` fields configure InboxKit and work only on iOS; Android ignores them. A field left unset
keeps the InboxKit default.

| Field | InboxKit default | What it does |
|---|---|---|
| `swipeToDeleteEnabled` | `true` | Swipe a message to the left to delete it |
| `automaticReadOnDisplay` | `true` | Mark messages as read once they are on screen |
| `automaticReadOnDisappear` | `true` | Mark the messages on screen as read when the inbox closes |
| `enableDarkTheme` | `true`, or `false` when a card color is set | Follow the system dark appearance; `false` keeps the light colors. Left unset while any of `backgroundColor`, `defaultTextColor`, `titleColor`, `readTitleColor`, `descriptionColor`, `readDescriptionColor`, `dateColor` is set, the inbox stays light: those colors are fixed |
| `pinningEnabled` | `true` | Put the messages pinned in the Control Panel on top |
| `pinIndicatorVisible` | `true` | Show the pin mark on pinned messages |
| `pinIndicatorColor`, `pinIndicatorImage` | InboxKit pin symbol | The pin mark: its color, or an image of your own (a Flutter asset path) |
| `inlineButtonsEnabled` | `true` | Show the buttons a message carries |
| `buttonTextColor`, `buttonBackgroundColor` | system blue | Colors of message buttons |
| `buttonFontSize`, `buttonCornerRadius` | `14`, `10` | Font size and corner radius of message buttons, in points; the InboxKit font stays |
| `handleMessageTap` | `false` | `true` leaves a tapped message and a tapped button inside it to the app: the inbox does not open the message's rich media, URL or deep link and does not perform the button's action (open its URL, remove the message) |

```dart
PWInboxStyle style = PWInboxStyle();
style.swipeToDeleteEnabled = false;
style.enableDarkTheme = false;
style.buttonBackgroundColor = "#6750A4";
style.handleMessageTap = true;
PushwooshInbox.presentInboxUI(style: style);
```

### Message taps (iOS only)

`PushwooshInbox.onMessageTap` reports taps in the inbox screen on a message and on a button inside it.
For a button tap `message.tappedButton` carries the button: its `title`, its `action` (`openURL`, `dismiss`,
`markRead` or `custom`), the `url` of an `openURL` button and the `payload` of a `custom` one; for a tap on the
message itself it is null. Listen before calling `presentInboxUI`. Without `handleMessageTap` the inbox still
performs the message's or the button's action itself, with it the app does:

```dart
PushwooshInbox.onMessageTap.listen((InboxMessage message) {
  final InboxButton? button = message.tappedButton;
  if (button == null) {
    // with style.handleMessageTap = true, open message.actionParams yourself
  } else if (button.action == "openURL") {
    // with style.handleMessageTap = true, open button.url yourself
  }
});
```

With `handleMessageTap` a tap still counts as opening the message, as in the native SDK, but the inbox may record it only after the app gets the tap: `isRead` and `isActionPerformed` of the message in `onMessageTap` can still hold their values from before the tap.

A tap on a carousel slide reaches `onMessageTap` as a tap on the message, without the slide. With `handleMessageTap`
the inbox does not open the slide's own link either, and the app cannot tell which slide was tapped.

A tap on the preview of a video message with no action of its own (URL, deep link, rich media) plays the video by
itself: it does not reach `onMessageTap`, and `handleMessageTap` does not intercept it. On a video message with
its own action, a tap on the preview is a tap on the message.

### Tabs (iOS only)

The inbox screen shows the tabs configured in the Pushwoosh Control Panel by itself. To build your own UI on
them, `getTabs()` returns them in server order, without the "All" tab. The list comes from the last
`loadMessages()` or inbox screen load and is kept between app launches, so it is empty only until the first load on
the device. On Android it is always empty.

`InboxMessage` does not carry the tab of a message yet, so the messages cannot be sorted into these tabs.

```dart
await PushwooshInbox.loadMessages();
List<InboxTab> tabs = await PushwooshInbox.getTabs();
for (var tab in tabs) {
  print("${tab.id}: ${tab.title}");
}
```
