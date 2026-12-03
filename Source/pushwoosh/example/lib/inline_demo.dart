import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pushwoosh_inapp/pushwoosh_inapp.dart';

const String _topSlot = 'flutter_inline_top';
const String _bottomSlot = 'flutter_inline_bottom';
const String _customSlot = 'flutter_inline_custom';

/// Inline banners: two slot widgets drawn by the native SDK (one at the top, one below the
/// screen in the list) and one slot drawn by the app itself through the data API.
class InlineDemoScreen extends StatefulWidget {
  const InlineDemoScreen({super.key});

  @override
  State<InlineDemoScreen> createState() => _InlineDemoScreenState();
}

class _InlineDemoScreenState extends State<InlineDemoScreen> {
  final List<String> _log = <String>[];
  final List<StreamSubscription<PushwooshInlineEvent>> _subscriptions =
      <StreamSubscription<PushwooshInlineEvent>>[];
  PushwooshInlineBanner? _customBanner;
  bool _darkTheme = false;

  @override
  void initState() {
    super.initState();
    /**
     * PUSHWOOSH CODE
     *    |   |
     *   _|   |_
     *   \     /
     *    \   /
     *     \_/
     */
    _subscriptions.addAll(<StreamSubscription<PushwooshInlineEvent>>[
      PushwooshInline.onSlotUpdated.listen((event) {
        _addLog('updated ${event.slotId}: ${event.banner?.bannerId ?? 'empty'}');
        if (event.slotId == _customSlot) {
          setState(() => _customBanner = event.banner);
        }
      }),
      PushwooshInline.onSlotShown
          .listen((event) => _addLog('shown ${event.slotId}: ${event.banner?.bannerId}')),
      PushwooshInline.onSlotClicked.listen((event) => _addLog(
          'clicked ${event.slotId}: ${event.banner?.bannerId}, element ${event.elementId ?? 'banner'}')),
      PushwooshInline.onSlotDismissed
          .listen((event) => _addLog('dismissed ${event.slotId}: ${event.banner?.bannerId}')),
    ]);
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  void _addLog(String line) {
    debugPrint('PW_INLINE $line');
    if (!mounted) {
      return;
    }
    setState(() {
      _log.insert(0, line);
      if (_log.length > 30) {
        _log.removeLast();
      }
    });
  }

  Future<void> _requestCustomSlot() async {
    /**
     * PUSHWOOSH CODE
     *    |   |
     *   _|   |_
     *   \     /
     *    \   /
     *     \_/
     */
    try {
      await PushwooshInline.requestSlots(<String>[_customSlot]);
      _addLog('requestSlots ok');
    } on PushwooshInlineException catch (e) {
      _addLog('requestSlots error ${e.code}: ${e.message}');
    }
    await _readCustomBanner();
  }

  Future<void> _readCustomBanner() async {
    final banner = await PushwooshInline.banner(_customSlot);
    _addLog('banner $_customSlot: ${banner ?? 'empty'}');
    if (mounted) {
      setState(() => _customBanner = banner);
    }
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      );

  Widget _colorSchemes() => Wrap(
        spacing: 8,
        children: PushwooshInlineColorScheme.values
            .map((scheme) => ChoiceChip(
                  label: Text(scheme.name),
                  selected: PushwooshInline.colorScheme == scheme,
                  onSelected: (_) => setState(() => PushwooshInline.colorScheme = scheme),
                ))
            .toList(),
      );

  Widget _customCard() {
    final banner = _customBanner;
    if (banner == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text('The slot is empty.'),
      );
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('${banner.bannerId} v${banner.version} (${banner.format})',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('payload: ${banner.payload}'),
            Text('expireDate: ${banner.expireDate?.toLocal() ?? 'never'}, test: ${banner.isTest}'),
            if (banner.html != null) Text('html: ${banner.html!.length} characters'),
            Wrap(
              spacing: 8,
              children: <Widget>[
                TextButton(
                  onPressed: () => PushwooshInline.trackShown(banner.slotId, banner.bannerId),
                  child: const Text('TRACK SHOWN'),
                ),
                TextButton(
                  onPressed: () => PushwooshInline.trackClick(banner.slotId, banner.bannerId, 'cta'),
                  child: const Text('TRACK CLICK'),
                ),
                TextButton(
                  onPressed: () => PushwooshInline.dismiss(banner.slotId, banner.bannerId),
                  child: const Text('DISMISS'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _darkTheme ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Inline banners'),
          actions: <Widget>[
            Row(children: <Widget>[
              const Text('Dark'),
              Switch(value: _darkTheme, onChanged: (value) => setState(() => _darkTheme = value)),
            ]),
          ],
        ),
        // The bottom slot comes up from under this bar: only the part above it counts as on screen.
        bottomNavigationBar: NavigationBar(destinations: const <Widget>[
          NavigationDestination(icon: Icon(Icons.view_agenda), label: 'Banners'),
          NavigationDestination(icon: Icon(Icons.list), label: 'Events'),
        ]),
        body: ListView(
          children: <Widget>[
            _section('Slot widget: $_topSlot'),
            /**
             * PUSHWOOSH CODE
             *    |   |
             *   _|   |_
             *   \     /
             *    \   /
             *     \_/
             */
            const PushwooshInlineSlot(key: ValueKey<String>(_topSlot), slotId: _topSlot),
            _section('Color scheme'),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _colorSchemes()),
            _section('Own rendering through the data API: $_customSlot'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, children: <Widget>[
                ElevatedButton(onPressed: _requestCustomSlot, child: const Text('REQUEST SLOT')),
                ElevatedButton(onPressed: _readCustomBanner, child: const Text('READ BANNER')),
              ]),
            ),
            const SizedBox(height: 8),
            _customCard(),
            _section('Routes over the slots: no show while they are open'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, children: <Widget>[
                ElevatedButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                          appBar: AppBar(title: const Text('Screen over inline')),
                          body: const Center(child: Text('Go back to see the slots again'))))),
                  child: const Text('OPEN SCREEN OVER'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).push(PageRouteBuilder<void>(
                      opaque: false,
                      pageBuilder: (_, __, ___) => Scaffold(
                          backgroundColor: Colors.teal,
                          appBar: AppBar(title: const Text('Page over inline, opaque: false'))))),
                  child: const Text('OPEN PAGE (NOT OPAQUE)'),
                ),
                ElevatedButton(
                  onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => const SizedBox(
                          height: 2000, child: Center(child: Text('Close the sheet to see the slots again')))),
                  child: const Text('OPEN SHEET'),
                ),
              ]),
            ),
            _section('Events'),
            ..._log.map((line) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  child: Text(line, style: const TextStyle(fontSize: 12)),
                )),
            _section('Scroll down for $_bottomSlot'),
            ...List<Widget>.generate(
                12, (index) => ListTile(title: Text('Item ${index + 1}'), dense: true)),
            // The event log above grows: the key keeps the slot's native view instead of building a new one.
            const PushwooshInlineSlot(key: ValueKey<String>(_bottomSlot), slotId: _bottomSlot),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}
