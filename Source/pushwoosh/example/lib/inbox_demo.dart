import 'package:flutter/material.dart';
import 'package:pushwoosh_inbox/pushwoosh_inbox.dart';

/// The iOS-only InboxKit settings of pushwoosh_inbox. A switch left as it is sends nothing,
/// so the inbox keeps the InboxKit default; Android ignores all of them.
class InboxDemoScreen extends StatefulWidget {
  const InboxDemoScreen({super.key});

  @override
  State<InboxDemoScreen> createState() => _InboxDemoScreenState();
}

class _InboxDemoScreenState extends State<InboxDemoScreen> {
  static const List<(String, String, bool)> _switches = [
    ('swipeToDeleteEnabled', 'Swipe to delete', true),
    ('automaticReadOnDisplay', 'Read on display', true),
    ('automaticReadOnDisappear', 'Read when the inbox closes', true),
    ('enableDarkTheme', 'Dark theme', true),
    ('pinningEnabled', 'Pinned messages on top', true),
    ('pinIndicatorVisible', 'Pin mark', true),
    ('inlineButtonsEnabled', 'Message buttons', true),
    ('handleMessageTap', 'Handle message taps in the app', false),
  ];

  final Map<String, bool> _changed = {};
  bool _customStyle = false;

  PWInboxStyle _style() {
    final style = PWInboxStyle()
      ..swipeToDeleteEnabled = _changed['swipeToDeleteEnabled']
      ..automaticReadOnDisplay = _changed['automaticReadOnDisplay']
      ..automaticReadOnDisappear = _changed['automaticReadOnDisappear']
      ..enableDarkTheme = _changed['enableDarkTheme']
      ..pinningEnabled = _changed['pinningEnabled']
      ..pinIndicatorVisible = _changed['pinIndicatorVisible']
      ..inlineButtonsEnabled = _changed['inlineButtonsEnabled']
      ..handleMessageTap = _changed['handleMessageTap'];
    if (_customStyle) {
      style
        ..barTitle = 'Messages'
        ..barBackgroundColor = '#65F09A'
        ..barTextColor = '#100A5C'
        ..barAccentColor = '#190EB8'
        ..accentColor = '#190EB8'
        ..backgroundColor = '#F5F4FF'
        ..titleColor = '#100A5C'
        ..readTitleColor = '#6B6890'
        ..descriptionColor = '#3D3A6B'
        ..readDescriptionColor = '#8F8DAB'
        ..dateColor = '#6B6890'
        ..dateFormat = 'd MMM'
        ..listEmptyMessage = 'No messages yet'
        ..listErrorMessage = 'Could not load messages'
        ..defaultImage = 'assets/images/logo.png'
        ..pinIndicatorColor = '#190EB8'
        ..buttonTextColor = '#FFFFFF'
        ..buttonBackgroundColor = '#190EB8'
        ..buttonFontSize = 14
        ..buttonCornerRadius = 10;
    }
    return style;
  }

  Future<void> _showTabs() async {
    final tabs = await PushwooshInbox.getTabs();
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('INBOX TABS'),
        content: Text(tabs.isEmpty
            ? 'No tabs (none configured, inbox not loaded yet, or Android)'
            : tabs.map((tab) => '${tab.id}: ${tab.title}').join('\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Inbox settings (iOS)')),
      body: ListView(
        children: [
          for (final (String key, String label, bool inboxKitDefault) in _switches)
            SwitchListTile(
              title: Text(label),
              subtitle: Text(_changed.containsKey(key) ? key : '$key: InboxKit default'),
              value: _changed[key] ?? inboxKitDefault,
              onChanged: (value) => setState(() => _changed[key] = value),
            ),
          SwitchListTile(
            title: const Text('Custom colors, texts and images'),
            subtitle: const Text('PWInboxStyle fields, old and new'),
            value: _customStyle,
            onChanged: (value) => setState(() => _customStyle = value),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton(
                  onPressed: () => PushwooshInbox.presentInboxUI(style: _style()),
                  child: const Text('SHOW INBOX'),
                ),
                ElevatedButton(
                  onPressed: () => setState(() {
                    _changed.clear();
                    _customStyle = false;
                  }),
                  child: const Text('RESET TO DEFAULTS'),
                ),
                ElevatedButton(
                  onPressed: _showTabs,
                  child: const Text('GET TABS'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
