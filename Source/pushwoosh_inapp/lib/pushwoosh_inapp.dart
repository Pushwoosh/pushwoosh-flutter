/// Inline banners of the native Pushwoosh In-App module: slots placed in the app's own screens.
///
/// Put a [PushwooshInlineSlot] with a slot id on screen and the native SDK requests, draws and
/// reports its banner by itself. Apps that draw banners themselves use [PushwooshInline]: request
/// slots, read a banner as data and report its show, clicks and dismissal.
///
/// On iOS the package also links the `PushwooshInApp` module, which shows native in-app messages
/// (`Pushwoosh.getInstance.presentInApp` stays in `pushwoosh_flutter`).
library pushwoosh_inapp;

import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoTheme;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// Theme inline banners are drawn in. One theme for every slot of the app.
enum PushwooshInlineColorScheme {
  /// The theme of the Flutter app: light or dark by the brightness of the theme around the
  /// [PushwooshInlineSlot] widgets (the Material `Theme`, else the `CupertinoTheme`), followed
  /// when the app switches its theme. Default.
  app,

  /// The device appearance setting.
  system,

  /// Always light.
  light,

  /// Always dark.
  dark,
}

/// A banner the server put into an inline slot, as data.
class PushwooshInlineBanner {
  /// The slot the banner belongs to.
  final String slotId;

  /// The banner's identifier.
  final String bannerId;

  /// Grows every time the banner content changes.
  final int version;

  /// `"native"` or `"html"`.
  final String format;

  /// The HTML document of an `"html"` banner, `null` for other formats.
  final String? html;

  /// Campaign data set in the Control Panel; only string values are kept.
  final Map<String, String> payload;

  /// The banner is not shown from this moment on; `null` = never expires.
  final DateTime? expireDate;

  /// A draft sent to a test device; its events are not counted in campaign statistics.
  final bool isTest;

  PushwooshInlineBanner._(this.slotId, this.bannerId, this.version, this.format, this.html,
      this.payload, this.expireDate, this.isTest);

  static PushwooshInlineBanner? _fromMap(Object? value) {
    if (value is! Map) {
      return null;
    }
    final payload = <String, String>{};
    final rawPayload = value['payload'];
    if (rawPayload is Map) {
      rawPayload.forEach((key, item) {
        if (key is String && item is String) {
          payload[key] = item;
        }
      });
    }
    final expireDate = value['expireDate'];
    return PushwooshInlineBanner._(
      value['slotId'] as String,
      value['bannerId'] as String,
      (value['version'] as num).toInt(),
      value['format'] as String? ?? '',
      value['html'] as String?,
      payload,
      expireDate is num
          ? DateTime.fromMillisecondsSinceEpoch((expireDate * 1000).round(), isUtc: true)
          : null,
      value['isTest'] == true,
    );
  }

  @override
  String toString() => 'PushwooshInlineBanner(slotId: $slotId, bannerId: $bannerId, version: $version, '
      'format: $format, payload: $payload, expireDate: $expireDate, isTest: $isTest)';
}

/// What happened to an inline slot, delivered by the streams of [PushwooshInline].
class PushwooshInlineEvent {
  /// The slot the event is about.
  final String slotId;

  /// The slot's banner; `null` only in [PushwooshInline.onSlotUpdated] when the slot became empty.
  final PushwooshInlineBanner? banner;

  /// The tapped element in [PushwooshInline.onSlotClicked]: a native element id or the HTML
  /// element's `data-pw-id`; `null` = the banner itself.
  final String? elementId;

  PushwooshInlineEvent._(this.slotId, this.banner, this.elementId);

  @override
  String toString() => 'PushwooshInlineEvent(slotId: $slotId, banner: $banner, elementId: $elementId)';
}

/// Why an inline request failed. The same codes on iOS and Android:
///
/// * [other] (0): a transport failure (no network, a server or HTTP error); [message] carries
///   the transport error, on iOS with its error domain and code.
/// * [invalidArgument] (1): no slot ids left after dropping empty ones and duplicates, or more
///   than 10 slots in one request.
/// * [endpointUnavailable] (2): no inline banners endpoint can be resolved (a reverse proxy
///   without the device API path).
/// * [rateLimited] (3): manual requests are limited to 5 per session, then one per 3 minutes;
///   the slots keep their banners.
/// * [invalidResponse] (4): the server answered without a `slots` object.
/// * [ownerChanged] (5): a user change is not confirmed by the server yet, or the user or the
///   app changed while the request was in flight.
///
/// The native codes match one to one: iOS errors of the `com.pushwoosh.inline` domain carry 1-5,
/// its transport errors (other domains) come as 0; Android `PushwooshInlineException` codes are 0-5.
class PushwooshInlineException implements Exception {
  static const int other = 0;
  static const int invalidArgument = 1;
  static const int endpointUnavailable = 2;
  static const int rateLimited = 3;
  static const int invalidResponse = 4;
  static const int ownerChanged = 5;

  /// One of the constants above.
  final int code;

  /// What went wrong, as the native SDK put it.
  final String message;

  PushwooshInlineException(this.code, this.message);

  factory PushwooshInlineException._fromPlatform(PlatformException e) =>
      PushwooshInlineException(int.tryParse(e.code) ?? other, e.message ?? e.code);

  @override
  String toString() => 'PushwooshInlineException($code, $message)';
}

/// Inline banners as data, for apps that draw banners themselves, and the events of every slot.
///
/// Slots shown by [PushwooshInlineSlot] are requested, drawn and reported by the native SDK;
/// nothing here is needed for them. The request limits and the show rules are the native SDK's.
class PushwooshInline {
  PushwooshInline._();

  static const MethodChannel _channel = MethodChannel('pushwoosh_inapp');
  static const EventChannel _events = EventChannel('pushwoosh_inapp/inline_events');

  static PushwooshInlineColorScheme _colorScheme = PushwooshInlineColorScheme.app;
  static Brightness? _appBrightness;
  static String? _sentScheme;

  static final Stream<Map<Object?, Object?>> _eventStream =
      _events.receiveBroadcastStream().map((event) => event as Map<Object?, Object?>);

  /// Requests the banners of up to 10 slots now. Completes once the server answered; a slot the
  /// server leaves empty collapses. Fails with [PushwooshInlineException], and the slots keep
  /// what they showed. Manual requests are limited to 5 per session, then one per 3 minutes:
  /// slots on screen in a [PushwooshInlineSlot] are requested without this call.
  static Future<void> requestSlots(List<String> slotIds) async {
    try {
      await _channel.invokeMethod<void>('requestSlots', <String, dynamic>{'slotIds': slotIds});
    } on PlatformException catch (e) {
      throw PushwooshInlineException._fromPlatform(e);
    }
  }

  /// The banner [slotId] holds now, `null` when the slot is empty. Reading a banner does not
  /// count as showing it: call [trackShown] once the app put it on screen.
  static Future<PushwooshInlineBanner?> banner(String slotId) async {
    final value = await _channel.invokeMethod<Object?>('banner', <String, dynamic>{'slotId': slotId});
    return PushwooshInlineBanner._fromMap(value);
  }

  /// Reports that the app showed [bannerId] of [slotId] itself; counted once per banner version.
  static Future<void> trackShown(String slotId, String bannerId) =>
      _channel.invokeMethod<void>('trackShown', <String, dynamic>{'slotId': slotId, 'bannerId': bannerId});

  /// Reports a tap on [bannerId] of [slotId] drawn by the app; [elementId] = the tapped element,
  /// `null` = the banner itself.
  static Future<void> trackClick(String slotId, String bannerId, [String? elementId]) =>
      _channel.invokeMethod<void>('trackClick',
          <String, dynamic>{'slotId': slotId, 'bannerId': bannerId, 'elementId': elementId});

  /// Closes [bannerId] in [slotId]: the slot becomes empty at once, the banner does not come back
  /// before its expire date, and the slot later gets its next banner.
  static Future<void> dismiss(String slotId, String bannerId) =>
      _channel.invokeMethod<void>('dismiss', <String, dynamic>{'slotId': slotId, 'bannerId': bannerId});

  /// Theme banners are drawn in; [PushwooshInlineColorScheme.app] by default.
  static PushwooshInlineColorScheme get colorScheme => _colorScheme;

  static set colorScheme(PushwooshInlineColorScheme value) {
    _colorScheme = value;
    _applyColorScheme();
  }

  /// A slot got a new banner or a slot that had one became empty (`banner` is `null`). Only changes
  /// count, as in the native SDKs: a slot that was empty and stays empty after the server's answer
  /// gets no event.
  static Stream<PushwooshInlineEvent> get onSlotUpdated => _on('updated');

  /// A banner was shown: half of it stayed on screen for 0.3 s, or the app called [trackShown].
  /// Once per banner version.
  static Stream<PushwooshInlineEvent> get onSlotShown => _on('shown');

  /// A banner was tapped; see [PushwooshInlineEvent.elementId].
  static Stream<PushwooshInlineEvent> get onSlotClicked => _on('clicked');

  /// A banner was closed (its close button, a close action or [dismiss]) and its slot collapsed.
  static Stream<PushwooshInlineEvent> get onSlotDismissed => _on('dismissed');

  static Stream<PushwooshInlineEvent> _on(String type) => _eventStream
      .where((event) => event['event'] == type)
      .map((event) => PushwooshInlineEvent._(event['slotId'] as String,
          PushwooshInlineBanner._fromMap(event['banner']), event['elementId'] as String?));

  static void _reportAppBrightness(Brightness brightness) {
    _appBrightness = brightness;
    _applyColorScheme();
  }

  static void _applyColorScheme() {
    final brightness = _appBrightness;
    final scheme = _colorScheme == PushwooshInlineColorScheme.app && brightness != null
        ? (brightness == Brightness.dark ? 'dark' : 'light')
        : _colorScheme.toString().split('.').last;
    if (scheme == _sentScheme) {
      return;
    }
    _sentScheme = scheme;
    _channel.invokeMethod<void>('setColorScheme', <String, dynamic>{'colorScheme': scheme});
  }
}

/// An inline banner slot. No visible height while the slot has no banner (0.01 logical pixels:
/// Flutter does not paint a zero-height item at the top of a list or in a `SliverToBoxAdapter`,
/// and the native view has to be on screen to request its slot); when one arrives the slot grows to
/// the banner's height with an animation, so a `Column` or a list makes room for it, and collapses
/// again when the slot becomes empty or the banner is closed.
///
/// The native SDK requests the slot when it first appears on screen, draws the banner and
/// counts it as shown once at least half of it stays on screen for 0.3 s; taps and the close
/// button are reported too. Events reach [PushwooshInline]'s streams.
///
/// What counts as on screen is the part of the slot Flutter draws: the widget clips the banner to
/// its scroll view (so a slot behind a bottom navigation bar or an app bar is not visible) and
/// hides it while another route (a page that does not cover the screen, a dialog, a bottom
/// sheet, a menu) is open over the slot's route. Widgets painted over the slot inside the same
/// route (a `Stack` overlay, a floating action button, a pinned header outside the slot's scroll
/// view) are not taken into account.
///
/// ```dart
/// Column(children: [
///   const DealsView(),
///   const PushwooshInlineSlot(slotId: 'home_top'),
///   const RecentlyViewedView(),
/// ])
/// ```
class PushwooshInlineSlot extends StatefulWidget {
  /// The slot this widget shows. Another id shows that slot instead.
  final String slotId;

  const PushwooshInlineSlot({Key? key, required this.slotId}) : super(key: key);

  @override
  State<PushwooshInlineSlot> createState() => _PushwooshInlineSlotState();
}

class _PushwooshInlineSlotState extends State<PushwooshInlineSlot> {
  static const String _viewType = 'pushwoosh_inapp/inline_slot';
  static const Duration _animation = Duration(milliseconds: 500);
  static const double _emptyHeight = 0.01;

  double _height = 0;
  MethodChannel? _viewChannel;
  ModalRoute<dynamic>? _route;
  Rect? _lastClip;
  Rect? _sentClip;
  bool _sentHidden = false;

  @override
  void initState() {
    super.initState();
    _afterEveryFrame();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    // A nested Material Theme does not update the CupertinoTheme around it (Flutter 3.47), so it goes first.
    final materialTheme = context.findAncestorWidgetOfExactType<Theme>() != null;
    PushwooshInline._reportAppBrightness(
        materialTheme ? Theme.of(context).brightness : CupertinoTheme.brightnessOf(context));
  }

  @override
  void didUpdateWidget(PushwooshInlineSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.slotId != oldWidget.slotId) {
      _height = 0;
    }
  }

  @override
  void dispose() {
    _viewChannel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _onPlatformViewCreated(int id) {
    _viewChannel?.setMethodCallHandler(null);
    _viewChannel = MethodChannel('$_viewType/$id')..setMethodCallHandler(_onViewCall);
    _sentClip = null;
    _sentHidden = false;
  }

  void _afterEveryFrame() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateVisibleArea();
        _afterEveryFrame();
      }
    });
  }

  /// Tells the native view which part of the screen Flutter draws the slot in and whether a route
  /// is open over it: the native SDK measures the share of the banner on screen by its own view
  /// geometry and sees neither Flutter's clips nor its routes.
  void _updateVisibleArea() {
    final channel = _viewChannel;
    final box = context.findRenderObject();
    if (channel == null || box is! RenderBox || !box.attached || !box.hasSize) {
      return;
    }
    final clip = _clipOf(box);
    final stable = clip == _lastClip;
    _lastClip = clip;
    if (!stable) {
      // The clip moves (a route transition, an animation): left off until a frame finds it in place.
      SchedulerBinding.instance.scheduleFrame();
    }
    final target = stable ? clip : null;
    final hidden = _isCovered();
    if (target == _sentClip && hidden == _sentHidden) {
      return;
    }
    _sentClip = target;
    _sentHidden = hidden;
    channel.invokeMethod<void>('setVisibleArea', <String, dynamic>{
      'clip': target == null ? null : <double>[target.left, target.top, target.right, target.bottom],
      'hidden': hidden,
    });
  }

  /// A route open over the slot's route; a page still sliding in over it is not one yet, and once
  /// a page covers the route Flutter stops drawing it.
  bool _isCovered() {
    final route = _route;
    if (route == null || route.isCurrent) {
      return false;
    }
    return route.secondaryAnimation?.status != AnimationStatus.forward;
  }

  /// The clips of the slot's ancestors in global coordinates, `null` = nothing clips it.
  static Rect? _clipOf(RenderBox slot) {
    final bounds = Offset.zero & slot.size;
    Rect? clip;
    var movesWithSlot = true;
    RenderObject child = slot;
    Object? parent = child.parent;
    while (parent is RenderObject) {
      if (parent is RenderAbstractViewport) {
        movesWithSlot = false;
      }
      final parentClip = parent.describeApproximatePaintClip(child);
      // A clip that scrolls with the slot and holds all of it changes nothing; sent, it would lag a frame behind the scroll.
      if (parentClip != null &&
          !(movesWithSlot && _holds(parentClip, MatrixUtils.transformRect(slot.getTransformTo(parent), bounds)))) {
        final global = MatrixUtils.transformRect(parent.getTransformTo(null), parentClip);
        clip = clip == null ? global : clip.intersect(global);
      }
      child = parent;
      parent = parent.parent;
    }
    return clip;
  }

  static bool _holds(Rect outer, Rect inner) =>
      outer.left <= inner.left + 0.5 &&
      outer.top <= inner.top + 0.5 &&
      outer.right >= inner.right - 0.5 &&
      outer.bottom >= inner.bottom - 0.5;

  Future<void> _onViewCall(MethodCall call) async {
    if (call.method == 'heightChanged' && mounted) {
      setState(() => _height = (call.arguments as num).toDouble());
    }
  }

  @override
  Widget build(BuildContext context) {
    final animated = !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: _height),
      duration: animated ? _animation : Duration.zero,
      curve: Curves.easeOutCubic,
      builder: (context, height, child) => SizedBox(
        height: height < _emptyHeight ? _emptyHeight : height,
        // A native view is created only once it has a size: an empty slot keeps a 1 px view that
        // hangs below the slot, takes no taps and draws nothing.
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: height < 1 ? 1 : height,
          maxHeight: height < 1 ? 1 : height,
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey<String>(widget.slotId), child: _platformView()),
    );
  }

  Widget _platformView() {
    final creationParams = <String, dynamic>{'slotId': widget.slotId};
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return UiKitView(
        viewType: _viewType,
        creationParams: creationParams,
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onPlatformViewCreated,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return PlatformViewLink(
        viewType: _viewType,
        surfaceFactory: (context, controller) => AndroidViewSurface(
          controller: controller as AndroidViewController,
          gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
          hitTestBehavior: PlatformViewHitTestBehavior.opaque,
        ),
        onCreatePlatformView: (params) => PlatformViewsService.initExpensiveAndroidView(
          id: params.id,
          viewType: _viewType,
          layoutDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
          creationParams: creationParams,
          creationParamsCodec: const StandardMessageCodec(),
          onFocus: () => params.onFocusChanged(true),
        )
          ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
          ..addOnPlatformViewCreatedListener(_onPlatformViewCreated)
          ..create(),
      );
    }
    return const SizedBox.shrink();
  }
}
