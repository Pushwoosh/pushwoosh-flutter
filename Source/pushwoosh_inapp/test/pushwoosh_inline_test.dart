// The inline API crosses the 'pushwoosh_inapp' channels under the method names and keys that
// PushwooshInAppPlugin.m (iOS) and PushwooshInAppPlugin.java (Android) read and write; the
// banner, error and event shapes below are what the two plugins put on the channel.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushwoosh_inapp/pushwoosh_inapp.dart';

const MethodChannel _channel = MethodChannel('pushwoosh_inapp');
const EventChannel _events = EventChannel('pushwoosh_inapp/inline_events');

// PushwooshInAppPlugin.m: NSInteger version, BOOL isTest, expireDate as whole epoch seconds, NSNull for nil.
final Map<String, Object?> _iosBanner = <String, Object?>{
  'slotId': 'home_top',
  'bannerId': 'welcome',
  'version': 3,
  'format': 'native',
  'html': null,
  'payload': <Object?, Object?>{'campaign': 'winter', 'tier': 'gold'},
  'expireDate': 1893456000,
  'isTest': true,
};

// PushwooshInAppPlugin.java: the same keys from PushwooshInlineBanner getters, expireDate a Long of seconds.
final Map<String, Object?> _androidBanner = <String, Object?>{
  'isTest': true,
  'expireDate': 1893456000,
  'payload': <Object?, Object?>{'tier': 'gold', 'campaign': 'winter'},
  'html': null,
  'format': 'native',
  'version': 3,
  'bannerId': 'welcome',
  'slotId': 'home_top',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final List<MethodCall> calls = <MethodCall>[];
  Object? Function(MethodCall call) reply = (_) => null;

  setUp(() {
    calls.clear();
    reply = (_) => null;
    messenger.setMockMethodCallHandler(_channel, (MethodCall call) async {
      calls.add(call);
      return reply(call);
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_channel, null);
  });

  group('data API', () {
    test('requestSlots sends the slot ids', () async {
      await PushwooshInline.requestSlots(<String>['home_top', 'cart_bottom']);

      expect(calls.single.method, 'requestSlots');
      expect(calls.single.arguments, <String, Object?>{
        'slotIds': <String>['home_top', 'cart_bottom'],
      });
    });

    test('trackShown, trackClick and dismiss send the slot, the banner and the element', () async {
      await PushwooshInline.trackShown('home_top', 'welcome');
      await PushwooshInline.trackClick('home_top', 'welcome', 'shop');
      await PushwooshInline.trackClick('home_top', 'welcome');
      await PushwooshInline.dismiss('home_top', 'welcome');

      expect(calls.map((call) => call.method), <String>['trackShown', 'trackClick', 'trackClick', 'dismiss']);
      expect(calls[0].arguments, <String, Object?>{'slotId': 'home_top', 'bannerId': 'welcome'});
      expect(calls[1].arguments, <String, Object?>{'slotId': 'home_top', 'bannerId': 'welcome', 'elementId': 'shop'});
      expect(calls[2].arguments, <String, Object?>{'slotId': 'home_top', 'bannerId': 'welcome', 'elementId': null});
      expect(calls[3].arguments, <String, Object?>{'slotId': 'home_top', 'bannerId': 'welcome'});
    });

    test('banner asks for the slot and reads an empty slot as null', () async {
      final banner = await PushwooshInline.banner('empty_slot');

      expect(calls.single.method, 'banner');
      expect(calls.single.arguments, <String, Object?>{'slotId': 'empty_slot'});
      expect(banner, isNull);
    });
  });

  group('banner model', () {
    void expectWelcome(PushwooshInlineBanner? banner) {
      expect(banner, isNotNull);
      expect(banner!.slotId, 'home_top');
      expect(banner.bannerId, 'welcome');
      expect(banner.version, 3);
      expect(banner.format, 'native');
      expect(banner.html, isNull);
      expect(banner.payload, <String, String>{'campaign': 'winter', 'tier': 'gold'});
      expect(banner.expireDate, DateTime.utc(2030, 1, 1));
      expect(banner.isTest, isTrue);
    }

    test('is built from the iOS answer', () async {
      reply = (_) => _iosBanner;
      expectWelcome(await PushwooshInline.banner('home_top'));
    });

    test('is built from the Android answer', () async {
      reply = (_) => _androidBanner;
      expectWelcome(await PushwooshInline.banner('home_top'));
    });

    test('an html banner without an expire date', () async {
      reply = (_) => <String, Object?>{
            ..._iosBanner,
            'format': 'html',
            'html': '<p>Hi</p>',
            'expireDate': null,
            'isTest': false,
            'payload': <Object?, Object?>{},
          };
      final banner = await PushwooshInline.banner('home_top');

      expect(banner!.format, 'html');
      expect(banner.html, '<p>Hi</p>');
      expect(banner.expireDate, isNull);
      expect(banner.isTest, isFalse);
      expect(banner.payload, isEmpty);
    });
  });

  group('errors', () {
    Future<PushwooshInlineException> failure(PlatformException e) async {
      reply = (_) => throw e;
      try {
        await PushwooshInline.requestSlots(<String>['home_top']);
      } on PushwooshInlineException catch (error) {
        return error;
      }
      fail('requestSlots did not fail');
    }

    test('the limit error has the same code and message on iOS and Android', () async {
      final ios = await failure(PlatformException(code: '3', message: 'Inline slots request limit reached'));
      final android = await failure(PlatformException(code: '3', message: 'Manual requests are rate limited'));

      expect(ios.code, PushwooshInlineException.rateLimited);
      expect(ios.message, 'Inline slots request limit reached');
      expect(android.code, PushwooshInlineException.rateLimited);
    });

    test('a transport error is code 0 on both platforms', () async {
      final ios = await failure(PlatformException(
          code: '0', message: 'NSURLErrorDomain -1009: The Internet connection appears to be offline.'));
      final android = await failure(PlatformException(code: '0', message: 'java.net.UnknownHostException'));

      expect(ios.code, PushwooshInlineException.other);
      expect(ios.message, contains('NSURLErrorDomain -1009'));
      expect(android.code, PushwooshInlineException.other);
    });

    test('a code that is not a number is code 0', () async {
      final error = await failure(PlatformException(code: 'Error', message: 'boom'));

      expect(error.code, PushwooshInlineException.other);
      expect(error.message, 'boom');
    });
  });

  group('color scheme', () {
    List<String> sentSchemes() => calls
        .where((call) => call.method == 'setColorScheme')
        .map((call) => (call.arguments as Map<Object?, Object?>)['colorScheme'] as String)
        .toList();

    testWidgets('app follows the brightness of the Flutter theme around the slot', (tester) async {
      PushwooshInline.colorScheme = PushwooshInlineColorScheme.app;
      calls.clear();

      Widget app(ThemeData theme) =>
          MaterialApp(theme: theme, home: const Scaffold(body: PushwooshInlineSlot(slotId: 'home_top')));

      await tester.pumpWidget(app(ThemeData.dark()));
      await tester.pumpWidget(app(ThemeData.light()));
      await tester.pumpAndSettle();

      expect(sentSchemes(), <String>['dark', 'light']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.fuchsia));

    testWidgets('app follows a dark Theme nested in a light MaterialApp', (tester) async {
      PushwooshInline.colorScheme = PushwooshInlineColorScheme.app;
      Widget app(bool dark) => MaterialApp(
          theme: ThemeData.light(),
          home: Theme(
              data: dark ? ThemeData.dark() : ThemeData.light(),
              child: const Scaffold(body: PushwooshInlineSlot(slotId: 'home_top'))));

      await tester.pumpWidget(app(false));
      calls.clear();
      await tester.pumpWidget(app(true));
      await tester.pumpWidget(app(false));

      expect(sentSchemes(), <String>['dark', 'light']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.fuchsia));

    testWidgets('app follows the brightness of a CupertinoApp', (tester) async {
      PushwooshInline.colorScheme = PushwooshInlineColorScheme.light;
      calls.clear();
      PushwooshInline.colorScheme = PushwooshInlineColorScheme.app;
      await tester.pumpWidget(const CupertinoApp(
          theme: CupertinoThemeData(brightness: Brightness.dark),
          home: PushwooshInlineSlot(slotId: 'home_top')));

      expect(sentSchemes().last, 'dark');
    }, variant: TargetPlatformVariant.only(TargetPlatform.fuchsia));

    testWidgets('system, light and dark go to the native SDK as they are', (tester) async {
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData.dark(), home: const Scaffold(body: PushwooshInlineSlot(slotId: 'home_top'))));
      calls.clear();

      PushwooshInline.colorScheme = PushwooshInlineColorScheme.system;
      PushwooshInline.colorScheme = PushwooshInlineColorScheme.light;
      PushwooshInline.colorScheme = PushwooshInlineColorScheme.dark;
      PushwooshInline.colorScheme = PushwooshInlineColorScheme.app;
      await tester.pump();

      expect(sentSchemes(), <String>['system', 'light', 'dark']);
      expect(PushwooshInline.colorScheme, PushwooshInlineColorScheme.app);
    }, variant: TargetPlatformVariant.only(TargetPlatform.fuchsia));
  });

  group('slot events', () {
    tearDown(() => messenger.setMockStreamHandler(_events, null));

    test('every native event reaches its own stream once', () async {
      messenger.setMockStreamHandler(
          _events,
          MockStreamHandler.inline(onListen: (arguments, sink) {
            sink.success(<String, Object?>{'event': 'updated', 'slotId': 'home_top', 'banner': _iosBanner, 'elementId': null});
            sink.success(<String, Object?>{'event': 'updated', 'slotId': 'cart', 'banner': null, 'elementId': null});
            sink.success(<String, Object?>{'event': 'shown', 'slotId': 'home_top', 'banner': _androidBanner, 'elementId': null});
            sink.success(<String, Object?>{'event': 'clicked', 'slotId': 'home_top', 'banner': _iosBanner, 'elementId': 'shop'});
            sink.success(<String, Object?>{'event': 'dismissed', 'slotId': 'home_top', 'banner': _androidBanner, 'elementId': null});
          }));

      final updated = <PushwooshInlineEvent>[];
      final shown = <PushwooshInlineEvent>[];
      final clicked = <PushwooshInlineEvent>[];
      final dismissed = <PushwooshInlineEvent>[];
      final subscriptions = [
        PushwooshInline.onSlotUpdated.listen(updated.add),
        PushwooshInline.onSlotShown.listen(shown.add),
        PushwooshInline.onSlotClicked.listen(clicked.add),
        PushwooshInline.onSlotDismissed.listen(dismissed.add),
      ];
      await pumpEventQueue();
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }

      expect(updated.map((e) => '${e.slotId}:${e.banner?.bannerId}'), <String>['home_top:welcome', 'cart:null']);
      expect(shown.single.banner!.bannerId, 'welcome');
      expect(clicked.single.elementId, 'shop');
      expect(clicked.single.banner!.version, 3);
      expect(dismissed.single.slotId, 'home_top');
    });
  });

  group('slot widget', () {
    testWidgets('takes the height the native view reports and collapses to no visible height', (tester) async {
      final created = <Map<Object?, Object?>>[];
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async {
        if (call.method == 'create') {
          created.add(call.arguments as Map<Object?, Object?>);
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform_views, null));

      await tester.pumpWidget(const MaterialApp(
          home: Scaffold(body: Column(children: <Widget>[PushwooshInlineSlot(slotId: 'home_top')]))));
      await tester.pump();
      final id = created.single['id'] as int;
      expect(created.single['viewType'], 'pushwoosh_inapp/inline_slot');
      expect(tester.getSize(find.byType(PushwooshInlineSlot)).height, 0.01);

      Future<void> nativeHeight(double height) => messenger.handlePlatformMessage(
          'pushwoosh_inapp/inline_slot/$id',
          const StandardMethodCodec().encodeMethodCall(MethodCall('heightChanged', height)),
          (_) {});

      await nativeHeight(120);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final growing = tester.getSize(find.byType(PushwooshInlineSlot)).height;
      await tester.pumpAndSettle();

      expect(growing, inExclusiveRange(0.01, 120));
      expect(tester.getSize(find.byType(PushwooshInlineSlot)).height, 120);

      await nativeHeight(0);
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(PushwooshInlineSlot)).height, 0.01);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    // Flutter composes a platform view only when its widget is painted, and the native view needs to be on
    // screen to request its slot and measure the banner.
    Future<bool> composed(WidgetTester tester, Widget list) async {
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform_views, null));
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: list)));
      await tester.pumpAndSettle();
      return tester.layers.whereType<PlatformViewLayer>().isNotEmpty;
    }

    testWidgets('an empty slot first in a list is composed', (tester) async {
      expect(
          await composed(
              tester,
              ListView(children: const <Widget>[
                PushwooshInlineSlot(slotId: 'home_top'),
                SizedBox(height: 600),
              ])),
          isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('an empty slot in a sliver box adapter is composed', (tester) async {
      expect(
          await composed(
              tester,
              const CustomScrollView(slivers: <Widget>[
                SliverToBoxAdapter(child: SizedBox(height: 100)),
                SliverToBoxAdapter(child: PushwooshInlineSlot(slotId: 'home_top')),
                SliverToBoxAdapter(child: SizedBox(height: 600)),
              ])),
          isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('an empty slot after an item in a list is composed', (tester) async {
      expect(
          await composed(
              tester,
              ListView(children: const <Widget>[
                SizedBox(height: 1),
                PushwooshInlineSlot(slotId: 'home_top'),
                SizedBox(height: 600),
              ])),
          isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('visible area', () {
    final List<MethodCall> viewCalls = <MethodCall>[];

    setUp(() {
      viewCalls.clear();
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => null);
      for (var id = 0; id < 200; id++) {
        messenger.setMockMethodCallHandler(MethodChannel('pushwoosh_inapp/inline_slot/$id'), (call) async {
          viewCalls.add(call);
          return null;
        });
      }
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
      for (var id = 0; id < 200; id++) {
        messenger.setMockMethodCallHandler(MethodChannel('pushwoosh_inapp/inline_slot/$id'), null);
      }
    });

    Map<Object?, Object?>? lastArea() {
      final areas = viewCalls.where((call) => call.method == 'setVisibleArea');
      return areas.isEmpty ? null : areas.last.arguments as Map<Object?, Object?>;
    }

    // A 300 px high list 100 px below the top of the 800x600 test screen, the slot 250 px down the list.
    Widget listScreen({bool clipItem = false}) => Column(children: <Widget>[
          const SizedBox(height: 100),
          SizedBox(
            height: 300,
            child: ListView(children: <Widget>[
              const SizedBox(height: 250),
              clipItem
                  ? const ClipRect(child: PushwooshInlineSlot(slotId: 'home_top'))
                  : const PushwooshInlineSlot(slotId: 'home_top'),
              const SizedBox(height: 600),
            ]),
          ),
        ]);

    testWidgets('clips the slot to its scroll view, in screen coordinates', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: listScreen())));
      await tester.pumpAndSettle();

      expect(lastArea(), <String, Object?>{
        'clip': <double>[0, 100, 800, 400],
        'hidden': false,
      });
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a clip that holds the whole slot inside the list item is not sent', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: listScreen(clipItem: true))));
      await tester.pumpAndSettle();

      expect((lastArea()!['clip'] as List<Object?>), <double>[0, 100, 800, 400]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a clip that moves is left off until it stops', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Builder(
          builder: (context) => Scaffold(
                body: Center(
                    child: TextButton(
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => Scaffold(body: listScreen()))),
                        child: const Text('open'))),
              ))));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      final whileSliding = viewCalls.where((call) => call.method == 'setVisibleArea').toList();
      await tester.pumpAndSettle();

      expect(whileSliding.every((call) => (call.arguments as Map<Object?, Object?>)['clip'] == null), isTrue);
      expect((lastArea()!['clip'] as List<Object?>), <double>[0, 100, 800, 400]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('hidden while a dialog is open over the route, shown once it closes', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: listScreen())));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(PushwooshInlineSlot));

      showDialog<void>(context: context, builder: (_) => const AlertDialog(content: Text('over')));
      await tester.pump();
      await tester.pump();
      expect(lastArea()!['hidden'], isTrue);

      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      expect(lastArea()!['hidden'], isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a page is not hiding the slot while it slides in, only once it covers it', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: listScreen())));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(PushwooshInlineSlot));

      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('page'))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(lastArea()!['hidden'], isFalse);

      await tester.pumpAndSettle();
      expect(lastArea()!['hidden'], isTrue);

      Navigator.of(context).pop();
      await tester.pump();
      await tester.pump();
      expect(lastArea()!['hidden'], isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
