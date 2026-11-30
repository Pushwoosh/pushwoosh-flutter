## Installation

Install the library from pub:

```yaml
dependencies:
pushwoosh_inapp: '^2.3.27'
```

Use the same version as `pushwoosh_flutter` and upgrade the two together.

## What it does

The package adds the `PushwooshInApp` module of the native iOS SDK to the app. The module shows native in-app
messages: the ones the Pushwoosh server sends and the ones shown with `Pushwoosh.getInstance.presentInApp(config)`.
The package has no Dart API of its own and nothing to call: adding it to `pubspec.yaml` is the whole integration.

- **Swift Package Manager** (Flutter 3.44+, or 3.27 - 3.43 with Swift Package Manager on): `pushwoosh_flutter`
  does not bring the module. Without `pushwoosh_inapp` the app shows no native in-app messages and `presentInApp`
  does nothing; the log shows the warning `native in-app detected but PushwooshInApp module is not linked, skipping`
  for an in-app from the server and `presentInApp skipped: the native In-App module is not linked` for a
  `presentInApp` call. HTML in-app messages (Rich Media) do not need the module.
- **CocoaPods**: `pushwoosh_flutter` still brings the module, so the package adds nothing there. Keeping it in
  `pubspec.yaml` is safe and keeps native in-app messages when the project moves to Swift Package Manager.

Android needs nothing: there `pushwoosh_flutter` shows in-app messages by itself, and the package has no Android part.
