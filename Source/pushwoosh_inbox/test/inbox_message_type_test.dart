// Parsing of the message type from the message JSON the iOS plugin sends. The key itself is
// pinned on the native side by RunnerTests (PushwooshInboxPluginTests); this test only checks
// that Dart reads `messageType` from such a JSON.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushwoosh_inbox/pushwoosh_inbox.dart';

const MethodChannel _channel = MethodChannel('pushwoosh_inbox');

String iosMessageJson({required int messageType}) {
  return jsonEncode({
    'messageType': messageType,
    'imageUrl': '',
    'code': 'CODE-1',
    'title': 'title',
    'message': 'message',
    'sendDate': '2026-11-23T10:00:00+0000',
    'isRead': false,
    'isActionPerformed': false,
    'actionParams': <String, dynamic>{},
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  void mockNative(List<String> messages) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (MethodCall call) async => messages);
  }

  group('InboxMessage.messageType parsed from the iOS message JSON', () {
    test('loadMessages fills messageType for every native type', () async {
      // PWInboxMessageType: plain 0, rich media 1, URL 2, deep link 3 - the codes Android sends too.
      mockNative([
        for (final type in [0, 1, 2, 3]) iosMessageJson(messageType: type),
      ]);

      final messages = await PushwooshInbox.loadMessages();

      expect(messages.map((m) => m.messageType), [0, 1, 2, 3]);
    });

    test('loadCachedMessages fills messageType', () async {
      mockNative([iosMessageJson(messageType: 2)]);

      final messages = await PushwooshInbox.loadCachedMessages();

      expect(messages.single.messageType, 2);
    });
  });
}
