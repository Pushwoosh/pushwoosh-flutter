// The iOS InboxKit settings, the message tap and the tabs cross the 'pushwoosh_inbox' channel
// under the keys PushwooshInboxPlugin.swift reads; a renamed or dropped key silently turns a
// setting off on iOS, so the keys are pinned here.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushwoosh_inbox/pushwoosh_inbox.dart';

const MethodChannel _channel = MethodChannel('pushwoosh_inbox');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<MethodCall> calls = [];
  Object? Function(MethodCall call) reply = (_) => null;

  setUp(() {
    calls.clear();
    reply = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (MethodCall call) async {
      calls.add(call);
      return reply(call);
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  group('presentInboxUI InboxKit settings', () {
    test('sends every setting under the key the iOS plugin reads', () async {
      final style = PWInboxStyle()
        ..swipeToDeleteEnabled = false
        ..automaticReadOnDisplay = false
        ..automaticReadOnDisappear = false
        ..enableDarkTheme = false
        ..pinningEnabled = false
        ..pinIndicatorVisible = false
        ..pinIndicatorColor = '#FF9500'
        ..pinIndicatorImage = 'assets/pin.png'
        ..inlineButtonsEnabled = false
        ..buttonTextColor = '#FFFFFF'
        ..buttonBackgroundColor = '#3AD29F'
        ..buttonFontSize = 16
        ..buttonCornerRadius = 4
        ..handleMessageTap = true;

      PushwooshInbox.presentInboxUI(style: style);
      await pumpEventQueue();

      expect(calls.single.method, 'presentInboxUI');
      expect(calls.single.arguments, {
        'swipeToDeleteEnabled': false,
        'automaticReadOnDisplay': false,
        'automaticReadOnDisappear': false,
        'enableDarkTheme': false,
        'pinningEnabled': false,
        'pinIndicatorVisible': false,
        'pinIndicatorColor': '#FF9500',
        'pinIndicatorImage': 'assets/pin.png',
        'inlineButtonsEnabled': false,
        'buttonTextColor': '#FFFFFF',
        'buttonBackgroundColor': '#3AD29F',
        'buttonFontSize': 16.0,
        'buttonCornerRadius': 4.0,
        'handleMessageTap': true,
      });
    });

    test('sends every legacy field under the key it always had', () async {
      final style = PWInboxStyle()
        ..dateFormat = 'd MMM'
        ..defaultImage = 'assets/default.png'
        ..unreadImage = 'assets/unread.png'
        ..listErrorImage = 'assets/error.png'
        ..listEmptyImage = 'assets/empty.png'
        ..listErrorMessage = 'Error'
        ..listEmptyMessage = 'Empty'
        ..barTitle = 'Messages'
        ..accentColor = '#000001'
        ..backgroundColor = '#000002'
        ..highlightColor = '#000003'
        ..defaultTextColor = '#000004'
        ..imageTypeColor = '#000005'
        ..readImageTypeColor = '#000006'
        ..titleColor = '#000007'
        ..readTitleColor = '#000008'
        ..descriptionColor = '#000009'
        ..readDescriptionColor = '#00000A'
        ..dateColor = '#00000B'
        ..readDateColor = '#00000C'
        ..dividerColor = '#00000D'
        ..barBackgroundColor = '#00000E'
        ..barAccentColor = '#00000F'
        ..barTextColor = '#000010';

      PushwooshInbox.presentInboxUI(style: style);
      await pumpEventQueue();

      expect(calls.single.arguments, {
        'dateFormat': 'd MMM',
        'defaultImage': 'assets/default.png',
        'unreadImage': 'assets/unread.png',
        'listErrorImage': 'assets/error.png',
        'listEmptyImage': 'assets/empty.png',
        'listErrorMessage': 'Error',
        'listEmptyMessage': 'Empty',
        'barTitle': 'Messages',
        'accentColor': '#000001',
        'backgroundColor': '#000002',
        'highlightColor': '#000003',
        'defaultTextColor': '#000004',
        'imageTypeColor': '#000005',
        'readImageTypeColor': '#000006',
        'titleColor': '#000007',
        'readTitleColor': '#000008',
        'descriptionColor': '#000009',
        'readDescriptionColor': '#00000A',
        'dateColor': '#00000B',
        'readDateColor': '#00000C',
        'dividerColor': '#00000D',
        'barBackgroundColor': '#00000E',
        'barAccentColor': '#00000F',
        'barTextColor': '#000010',
      });
    });

    test('leaves unset settings out, so InboxKit keeps its defaults', () async {
      PushwooshInbox.presentInboxUI(style: PWInboxStyle()..barTitle = 'Messages');
      await pumpEventQueue();

      expect(calls.single.arguments, {'barTitle': 'Messages'});
    });
  });

  group('onMessageTap', () {
    test('delivers the message the iOS plugin reports', () async {
      final tapped = PushwooshInbox.onMessageTap.first;

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
        'pushwoosh_inbox',
        const StandardMethodCodec().encodeMethodCall(MethodCall(
          'onMessageTap',
          jsonEncode({
            'messageType': 2,
            'code': 'CODE-7',
            'title': 'Sale',
            'message': 'body',
            'isRead': false,
            'isActionPerformed': false,
            'actionParams': {'l': 'https://example.com'},
          }),
        )),
        (_) {},
      );

      final message = await tapped;
      expect(message.code, 'CODE-7');
      expect(message.title, 'Sale');
      expect(message.messageType, 2);
      expect(message.actionParams, {'l': 'https://example.com'});
      expect(message.tappedButton, isNull);
    });

    test('carries the tapped button of each kind the iOS plugin reports', () async {
      final buttons = [
        {'title': 'Open', 'action': 'openURL', 'url': 'https://example.com/sale'},
        {'title': 'Close', 'action': 'dismiss'},
        {'title': 'Read', 'action': 'markRead'},
        {'title': 'Save', 'action': 'custom', 'payload': {'tag': 'save', 'id': 7}},
      ];
      final tapped = PushwooshInbox.onMessageTap.take(buttons.length).toList();

      for (final button in buttons) {
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
          'pushwoosh_inbox',
          const StandardMethodCodec().encodeMethodCall(MethodCall(
            'onMessageTap',
            jsonEncode({'messageType': 0, 'code': 'CODE-8', 'title': 'Sale', 'tappedButton': button}),
          )),
          (_) {},
        );
      }

      final messages = await tapped;
      expect(messages.map((m) => m.code), everyElement('CODE-8'));
      expect(messages.map((m) => [m.tappedButton?.title, m.tappedButton?.action, m.tappedButton?.url]), [
        ['Open', 'openURL', 'https://example.com/sale'],
        ['Close', 'dismiss', null],
        ['Read', 'markRead', null],
        ['Save', 'custom', null],
      ]);
      expect(messages.last.tappedButton?.payload, {'tag': 'save', 'id': 7});
      expect(messages.first.tappedButton?.payload, isNull);
    });
  });

  group('getTabs', () {
    test('returns the tabs the iOS plugin reports, in order', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      reply = (call) => [
            {'id': 'promo', 'title': 'Promo'},
            {'id': 'news', 'title': 'News'},
          ];

      final tabs = await PushwooshInbox.getTabs();

      expect(calls.single.method, 'getTabs');
      expect(tabs.map((t) => [t.id, t.title]), [
        ['promo', 'Promo'],
        ['news', 'News'],
      ]);
    });

    test('is empty on iOS when no tabs are configured', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      reply = (call) => <Object?>[];

      expect(await PushwooshInbox.getTabs(), isEmpty);
    });

    test('is empty on Android without touching the channel', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      expect(await PushwooshInbox.getTabs(), isEmpty);
      expect(calls, isEmpty);
    });
  });
}
