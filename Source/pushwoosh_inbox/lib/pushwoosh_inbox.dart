import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// This class is designed to customize the Inbox appearance
class PWInboxStyle {

  /// Inbox message date format. For example: "dd.MMMM.yyyy"
  String? dateFormat;

  /// The default icon in the cell next to the message; if not specified, the app icon is used.
  /// On iOS, only the placeholder of the picture in a card with a picture, shown while it loads or
  /// when it fails or is missing; a text card shows the message image or the app icon instead
  String? defaultImage;

  /// The appearance of the unread messages mark. Not supported on iOS, where the mark is a dot
  /// in [accentColor]; Android never used it
  String? unreadImage;

  /// The image which is displayed if an error occurs and the list of inbox messages is empty.
  /// Not supported on iOS
  String? listErrorImage;

  /// The image which is displayed if the list of inbox messages is empty. Not supported on iOS
  String? listEmptyImage;

  /// The error text which is displayed when an error occurs; cannot be localized
  String? listErrorMessage;

  /// The text which is displayed if the list of inbox messages is empty; cannot be localized
  String? listEmptyMessage;

  /// The default bar title text
  String? barTitle;

  /// The accent color. On iOS, the unread mark and the selected tab
  String? accentColor;

  /// The default background color. On iOS, the background of a message card
  String? backgroundColor;

  /// The default selection color. Not supported on iOS
  String? highlightColor;

  /// The default text color (iOS only): titles and descriptions, unless [titleColor]
  /// or [descriptionColor] is set
  String? defaultTextColor;

  /// The color of the unread message action icon (Deep Link, URL, etc.). By default used [accentColor] (Android only)
  String? imageTypeColor;

  /// The color of the read message action icon. By default used [readDateColor] (Android only)
  String? readImageTypeColor;

  /// The color of message titles. On iOS also of read messages, unless [readTitleColor] is set
  String? titleColor;

  /// The color of message titles if message was readed
  String? readTitleColor;

  /// The color of messages descriptions. On iOS also of read messages, unless [readDescriptionColor] is set
  String? descriptionColor;

  /// The color of messages descriptions if message was readed
  String? readDescriptionColor;

  /// The color of message dates
  String? dateColor;

  /// The color of message dates if message was readed (Android only)
  String? readDateColor;

  /// The color of the separator. Not supported on iOS, where messages are separate cards
  String? dividerColor;

  /// The default bar color
  String? barBackgroundColor;

  /// The default back button color
  String? barAccentColor;

  /// The default bar accent color
  String? barTextColor;

  // The settings below are iOS only: they configure InboxKit, the inbox screen of the native iOS SDK.
  // Android ignores them. Left unset, each keeps the InboxKit default.

  /// Swipe a message to the left to delete it (iOS only). InboxKit default: true
  bool? swipeToDeleteEnabled;

  /// Mark messages as read once they are on screen (iOS only). InboxKit default: true
  bool? automaticReadOnDisplay;

  /// Mark the messages on screen as read when the inbox closes (iOS only). InboxKit default: true
  bool? automaticReadOnDisappear;

  /// Follow the system dark appearance; false keeps the light colors in dark mode (iOS only).
  /// InboxKit default: true. Left unset while any of [backgroundColor], [defaultTextColor],
  /// [titleColor], [readTitleColor], [descriptionColor], [readDescriptionColor] or [dateColor] is set,
  /// it is false: those colors are fixed and were chosen for the light inbox
  bool? enableDarkTheme;

  /// Put the messages pinned in the Pushwoosh Control Panel on top (iOS only). InboxKit default: true
  bool? pinningEnabled;

  /// Show the pin mark on pinned messages; false keeps them on top without the mark (iOS only).
  /// InboxKit default: true
  bool? pinIndicatorVisible;

  /// The color of the pin mark (iOS only)
  String? pinIndicatorColor;

  /// The image of the pin mark, a Flutter asset path (iOS only). InboxKit default: a pin symbol
  String? pinIndicatorImage;

  /// Show the buttons a message carries (iOS only). InboxKit default: true
  bool? inlineButtonsEnabled;

  /// The text color of message buttons (iOS only)
  String? buttonTextColor;

  /// The background color of message buttons (iOS only)
  String? buttonBackgroundColor;

  /// The font size of message buttons in points; the InboxKit font stays (iOS only). InboxKit default: 14
  double? buttonFontSize;

  /// The corner radius of message buttons in points (iOS only). InboxKit default: 10
  double? buttonCornerRadius;

  /// When true, a tap on a message or on a button inside it only reaches [PushwooshInbox.onMessageTap]:
  /// the inbox does not open the message's rich media, URL or deep link and does not perform the
  /// button's action (open its URL, remove the message), the app does (iOS only). A carousel slide's
  /// own link stays unopened too. The preview of a video message without an action of its own still
  /// plays the video by itself. A tap still counts as opening the message, as in the native SDK, but the
  /// inbox may record it only after the app gets the tap: `isRead` and `isActionPerformed` of the
  /// message in the event can still hold their values from before the tap. Default: false
  bool? handleMessageTap;

  Map<String, dynamic> _dictionaryRepresentation() {
    final Map<String, dynamic> params = {
      'dateFormat': dateFormat,
      'defaultImage': defaultImage,
      'unreadImage': unreadImage,
      'listErrorImage': listErrorImage,
      'listEmptyImage': listEmptyImage,
      'listErrorMessage': listErrorMessage,
      'listEmptyMessage': listEmptyMessage,
      'barTitle': barTitle,
      'accentColor': accentColor,
      'backgroundColor': backgroundColor,
      'highlightColor': highlightColor,
      'defaultTextColor': defaultTextColor,
      'imageTypeColor': imageTypeColor,
      'readImageTypeColor': readImageTypeColor,
      'titleColor': titleColor,
      'readTitleColor': readTitleColor,
      'descriptionColor': descriptionColor,
      'readDescriptionColor': readDescriptionColor,
      'dateColor': dateColor,
      'readDateColor': readDateColor,
      'dividerColor': dividerColor,
      'barBackgroundColor': barBackgroundColor,
      'barAccentColor': barAccentColor,
      'barTextColor': barTextColor,
      'swipeToDeleteEnabled': swipeToDeleteEnabled,
      'automaticReadOnDisplay': automaticReadOnDisplay,
      'automaticReadOnDisappear': automaticReadOnDisappear,
      'enableDarkTheme': enableDarkTheme,
      'pinningEnabled': pinningEnabled,
      'pinIndicatorVisible': pinIndicatorVisible,
      'pinIndicatorColor': pinIndicatorColor,
      'pinIndicatorImage': pinIndicatorImage,
      'inlineButtonsEnabled': inlineButtonsEnabled,
      'buttonTextColor': buttonTextColor,
      'buttonBackgroundColor': buttonBackgroundColor,
      'buttonFontSize': buttonFontSize,
      'buttonCornerRadius': buttonCornerRadius,
      'handleMessageTap': handleMessageTap,
    };
    params.removeWhere((key, value) => value == null);
    return params;
  }
}

/// Implementation of the Pushwoosh Inbox API for Flutter.
class PushwooshInbox {
  static const MethodChannel _channel = const MethodChannel('pushwoosh_inbox');

  static final StreamController<InboxMessage> _messageTaps = StreamController<InboxMessage>.broadcast();
  static bool _listening = false;

  /// Messages the user taps in the inbox screen, on the message itself or on a button inside it
  /// (iOS only). A button tap fills [InboxMessage.tappedButton]. The inbox still performs the
  /// message's or the button's action unless [PWInboxStyle.handleMessageTap] is true. A tap on a
  /// carousel slide arrives as a tap on the message, without the slide. A tap on the preview of a
  /// video message without an action of its own is not reported. Listen before calling
  /// [presentInboxUI]: a tap with no listener is dropped.
  static Stream<InboxMessage> get onMessageTap {
    if (!_listening) {
      _listening = true;
      _channel.setMethodCallHandler((MethodCall call) async {
        if (call.method == 'onMessageTap') {
          _messageTaps.add(InboxMessage.fromJson(jsonDecode(call.arguments as String)));
        }
      });
    }
    return _messageTaps.stream;
  }

  /// Present Inbox UI
  static void presentInboxUI({PWInboxStyle? style}) {
    if (style != null) {
      _channel.invokeMethod("presentInboxUI", style._dictionaryRepresentation());
    } else {
      _channel.invokeMethod("presentInboxUI");
    }
  }

  static Future<int?> messagesWithNoActionPerformedCount() async {
    return await _channel.invokeMethod("messagesWithNoActionPerformedCount");
  }

  static Future<int?> unreadMessagesCount() async {
    return await _channel.invokeMethod("unreadMessagesCount");
  }

  static Future<int?> messagesCount() async {
    return await _channel.invokeMethod("messagesCount");
  }

  static Future<List<InboxMessage>> loadMessages() async {
    List<Object?> inboxMessages = await _channel.invokeMethod("loadMessages");
    List<InboxMessage> inboxMessageList = [];
    for (final Object? messageJson in inboxMessages) {
      InboxMessage inboxMessage = InboxMessage.fromJson(jsonDecode(messageJson.toString()));
      if (inboxMessage.code != "") {
        inboxMessageList.add(InboxMessage.fromJson(jsonDecode(messageJson.toString())));
      }
    }
    return inboxMessageList;
  }

  static Future<List<InboxMessage>> loadCachedMessages() async {
    List<Object?> inboxMessages = await _channel.invokeMethod("loadCachedMessages");
    List<InboxMessage> inboxMessageList = [];
    for (final Object? messageJson in inboxMessages) {
      inboxMessageList.add(InboxMessage.fromJson(jsonDecode(messageJson.toString())));
    }
    return inboxMessageList;
  }

  static void readMessage(String code) {
    _channel.invokeMethod("readMessage", {"code": code});
  }
  
  static void readMessages(List<String> codes) { 
    _channel.invokeMethod("readMessages", {"codes": codes});  
  }

  static void deleteMessage(String code) {
    _channel.invokeMethod("deleteMessage", {"code": code});
  }

  static void deleteMessages(List<String> codes) {
    _channel.invokeMethod("deleteMessages", {"codes": codes});
  }
  
  static void performAction(String code) {
    _channel.invokeMethod("performAction", {"code": code});
  }

  /// The inbox tabs configured in the Pushwoosh Control Panel, in server order, without the
  /// "All" tab (iOS only). The list comes from the last [loadMessages] or inbox screen load and is
  /// kept between app launches: empty until the first load on the device, when no tabs are
  /// configured, and always on Android. [InboxMessage] does not carry the tab of a message yet, so the
  /// messages cannot be sorted into these tabs.
  static Future<List<InboxTab>> getTabs() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return [];
    }
    final List<Object?>? tabs = await _channel.invokeMethod<List<Object?>>("getTabs");
    return (tabs ?? []).whereType<Map<Object?, Object?>>().map((tab) => InboxTab._fromMap(tab)).toList();
  }
}

/// An inbox tab configured in the Pushwoosh Control Panel (iOS only).
class InboxTab {
  final String id;
  final String title;

  InboxTab(this.id, this.title);

  InboxTab._fromMap(Map<Object?, Object?> map)
      : id = map['id'] as String? ?? '',
        title = map['title'] as String? ?? '';
}

/// A button inside an inbox message that the user tapped (iOS only).
class InboxButton {
  /// The text on the button
  final String title;

  /// What the button does in the inbox: `openURL`, `dismiss` (removes the message), `markRead` or
  /// `custom` (the inbox does nothing, the app handles [payload])
  final String action;

  /// The URL of an `openURL` button
  final String? url;

  /// The fields the server sent for a `custom` button, without `title` and `action`
  final Map<String, dynamic>? payload;

  InboxButton(this.title, this.action, this.url, this.payload);

  InboxButton._fromJson(Map<String, dynamic> json)
      : title = json['title'] as String? ?? '',
        action = json['action'] as String? ?? '',
        url = json['url'] as String?,
        payload = json['payload'] is Map<String, dynamic> ? json['payload'] : null;
}

class InboxMessage {
  final String code;
  final String? title;
  final String? imageUrl;
  final String? message;
  final String? sendDate;
  final int? messageType;
  final String? bannerUrl;
  final Map<String,dynamic>? customData;
  final Map<String,dynamic>? actionParams;

  /// The button the user tapped inside the message, for a [PushwooshInbox.onMessageTap] event
  /// (iOS only); null for a tap on the message itself and for loaded messages
  final InboxButton? tappedButton;

  bool? isRead;
  bool? isActionPerformed;

  InboxMessage(this.code, this.title, this.imageUrl, this.message, this.sendDate, this.messageType, this.bannerUrl, this.isRead, this.actionParams, this.isActionPerformed, this.customData, {this.tappedButton});

  InboxMessage.fromJson(Map<String,dynamic> json)
    : code = json['code'] != null ? json['code'] : "",
      title = json['title'],
      imageUrl = json['imageUrl'],
      message = json['message'],
      sendDate = json['sendDate'],
      messageType = json['messageType'],
      bannerUrl = json['bannerUrl'],
      isRead = json['isRead'],
      actionParams = _jsonObjectOrNull(json['actionParams']),

      isActionPerformed = json['isActionPerformed'],
      customData = _jsonObjectOrNull(json['customData']),
      tappedButton = json['tappedButton'] is Map<String,dynamic> ? InboxButton._fromJson(json['tappedButton']) : null;

  // A malformed slot must degrade, not throw out of the load into the host app.
  static Map<String,dynamic>? _jsonObjectOrNull(Object? value) {
    Object? decoded = value;
    if (value is String) {
      try {
        decoded = jsonDecode(value);
      } on FormatException {
        return null;
      }
    }
    return decoded is Map<String,dynamic> ? decoded : null;
  }
}