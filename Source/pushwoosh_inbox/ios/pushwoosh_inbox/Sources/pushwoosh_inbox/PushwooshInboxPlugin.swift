import Flutter
import UIKit
import PushwooshCore
import PushwooshFramework
import PushwooshInboxKit

public class PushwooshInboxPlugin: NSObject, FlutterPlugin {
    private let registrar: FlutterPluginRegistrar
    private let channel: FlutterMethodChannel
    private weak var inboxController: UIViewController?

    init(registrar: FlutterPluginRegistrar, channel: FlutterMethodChannel) {
        self.registrar = registrar
        self.channel = channel
        super.init()
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "pushwoosh_inbox", binaryMessenger: registrar.messenger())
        let instance = PushwooshInboxPlugin(registrar: registrar, channel: channel)
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any]
        switch call.method {
        case "presentInboxUI":
            presentInboxUI(style: arguments ?? [:])
            result(nil)
        case "messagesWithNoActionPerformedCount":
            Pushwoosh.inbox.messagesWithNoActionPerformedCount { count, error in
                Self.complete(result, count: count, error: error)
            }
        case "unreadMessagesCount":
            Pushwoosh.inbox.unreadMessagesCount { count, error in
                Self.complete(result, count: count, error: error)
            }
        case "messagesCount":
            Pushwoosh.inbox.messagesCount { count, error in
                Self.complete(result, count: count, error: error)
            }
        case "loadMessages", "loadCachedMessages":
            Pushwoosh.inbox.loadMessages { messages, error in
                if let error = error {
                    result(Self.flutterError(error))
                    return
                }
                result((messages ?? []).map { Self.jsonString($0) })
            }
        case "readMessage":
            Pushwoosh.inbox.readMessages(withCodes: Self.codes(fromCode: arguments?["code"]))
            result(nil)
        case "readMessages":
            Pushwoosh.inbox.readMessages(withCodes: arguments?["codes"] as? [String] ?? [])
            result(nil)
        case "deleteMessage":
            Pushwoosh.inbox.deleteMessages(withCodes: Self.codes(fromCode: arguments?["code"]))
            result(nil)
        case "deleteMessages":
            Pushwoosh.inbox.deleteMessages(withCodes: arguments?["codes"] as? [String] ?? [])
            result(nil)
        case "performAction":
            Pushwoosh.inbox.performActionForMessage(withCode: arguments?["code"] as? String)
            result(nil)
        case "getTabs":
            let tabs = Pushwoosh.inbox.getTabs()?.tabs ?? []
            result(tabs.map { ["id": $0.identifier, "title": $0.title] })
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Inbox screen

    private func presentInboxUI(style: [String: Any]) {
        let controller = Self.inboxController(style: style, image: image(forAsset:)) { [channel] json in
            channel.invokeMethod("onMessageTap", arguments: json)
        }
        controller.navigationItem.title = style["barTitle"] as? String ?? "Inbox"
        controller.navigationItem.rightBarButtonItem = Self.closeButton(style: style, target: self,
                                                                         action: #selector(closeInbox))

        let navigation = Self.inboxNavigation(root: controller, style: style)
        topViewController()?.present(navigation, animated: true)
        inboxController = navigation
    }

    /// The close button of an inbox screen. Before iOS 26 the system close button keeps its own gray, so with bar colors
    /// of the app it is an `xmark` in `barAccentColor`, else `barTextColor`, as the Done button of the legacy inbox was.
    static func closeButton(style: [String: Any], target: Any?, action: Selector) -> UIBarButtonItem {
        let accent = color(style, "barAccentColor")
        let system = UIBarButtonItem(barButtonSystemItem: .close, target: target, action: action)
        system.tintColor = accent
        if #available(iOS 26, *) {
            return system
        }
        guard let tint = accent ?? color(style, "barTextColor") else { return system }
        let close = UIBarButtonItem(image: UIImage(systemName: "xmark"), style: .plain, target: target, action: action)
        close.tintColor = tint
        return close
    }

    /// The plugin's navigation around an inbox screen. Its bar takes the theme of the inbox, not of the system:
    /// a light inbox keeps a light bar with dark title and close button under the dark system theme too.
    static func inboxNavigation(root controller: PushwooshInboxKitViewController,
                                style: [String: Any]) -> UINavigationController {
        let navigation = UINavigationController(rootViewController: controller)
        if !controller.attributes.enableDarkTheme {
            navigation.overrideUserInterfaceStyle = .light
        }
        applyBarStyle(style, to: navigation.navigationBar)
        return navigation
    }

    @objc private func closeInbox() {
        inboxController?.dismiss(animated: true)
    }

    private static var tapForwarderKey: UInt8 = 0

    /// An inbox screen whose taps go to `onTap` as message JSON. Each screen keeps its own
    /// `handleMessageTap`, so presenting another inbox does not change how this one handles taps.
    static func inboxController(style: [String: Any],
                                image loadImage: (String) -> UIImage?,
                                onTap: @escaping (String) -> Void) -> PushwooshInboxKitViewController {
        let controller = PushwooshInboxKitViewController(attributes: attributes(from: style, image: loadImage))
        let forwarder = InboxTapForwarder(handlesTaps: style["handleMessageTap"] as? Bool ?? false, onTap: onTap)
        controller.delegate = forwarder
        // The delegate is weak: the screen owns its forwarder.
        objc_setAssociatedObject(controller, &tapForwarderKey, forwarder, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return controller
    }

    /// `PWInboxStyle` keys of the legacy inbox that set fixed colors of the message cards.
    static let legacyContentColorKeys = [
        "backgroundColor", "defaultTextColor", "titleColor", "readTitleColor",
        "descriptionColor", "readDescriptionColor", "dateColor",
    ]

    static func attributes(from style: [String: Any], image loadImage: (String) -> UIImage?) -> PushwooshInboxKitAttributes {
        var attributes = PushwooshInboxKitAttributes()
        func color(_ key: String) -> UIColor? { Self.color(style, key) }
        func image(_ key: String) -> UIImage? { (style[key] as? String).flatMap(loadImage) }

        if let format = style["dateFormat"] as? String {
            let formatter = DateFormatter()
            formatter.dateFormat = format
            attributes.style.dateFormatter = { formatter.string(from: $0) }
        }
        if let text = style["listEmptyMessage"] as? String {
            attributes.emptyMessage = text
        }
        if let text = style["listErrorMessage"] as? String {
            attributes.errorMessage = text
        }
        if let image = image("defaultImage") {
            attributes.style.imagePlaceholder = image
        }
        if let color = color("accentColor") {
            attributes.style.unreadBadgeColor = color
        }
        if let color = color("backgroundColor") {
            attributes.style.backgroundColor = color
        }
        // The legacy inbox drew titles and descriptions in defaultTextColor unless their own colour was set.
        let titleColor = color("titleColor") ?? color("defaultTextColor")
        let descriptionColor = color("descriptionColor") ?? color("defaultTextColor")
        if let color = titleColor {
            attributes.style.titleColorUnread = color
        }
        if let color = color("readTitleColor") ?? titleColor {
            attributes.style.titleColorRead = color
        }
        if let color = descriptionColor {
            attributes.style.bodyColorUnread = color
        }
        if let color = color("readDescriptionColor") ?? descriptionColor {
            attributes.style.bodyColorRead = color
        }
        if let color = color("dateColor") {
            attributes.style.dateColor = color
        }

        if let enabled = style["swipeToDeleteEnabled"] as? Bool {
            attributes.swipeToDeleteEnabled = enabled
        }
        if let enabled = style["automaticReadOnDisplay"] as? Bool {
            attributes.automaticReadOnDisplay = enabled
        }
        if let enabled = style["automaticReadOnDisappear"] as? Bool {
            attributes.automaticReadOnDisappear = enabled
        }
        if let enabled = style["enableDarkTheme"] as? Bool {
            attributes.enableDarkTheme = enabled
        } else if legacyContentColorKeys.contains(where: { color($0) != nil }) {
            // Legacy colors were picked for the always-light InboxUI: dark cards would hide them.
            attributes.enableDarkTheme = false
        }
        if let enabled = style["pinningEnabled"] as? Bool {
            attributes.pinningEnabled = enabled
        }
        if let visible = style["pinIndicatorVisible"] as? Bool {
            attributes.pinIndicatorVisible = visible
        }
        if let color = color("pinIndicatorColor") {
            attributes.style.pinIndicatorColor = color
        }
        if let image = image("pinIndicatorImage") {
            attributes.style.pinIndicatorImage = image
        }
        if let enabled = style["inlineButtonsEnabled"] as? Bool {
            attributes.inlineButtonsEnabled = enabled
        }
        if let color = color("buttonTextColor") {
            attributes.style.buttonTextColor = color
        }
        if let color = color("buttonBackgroundColor") {
            attributes.style.buttonBackgroundColor = color
        }
        if let size = style["buttonFontSize"] as? Double {
            attributes.style.buttonFont = attributes.style.buttonFont.withSize(CGFloat(size))
        }
        if let radius = style["buttonCornerRadius"] as? Double {
            attributes.style.buttonCornerRadius = CGFloat(radius)
        }
        return attributes
    }

    private static func applyBarStyle(_ style: [String: Any], to bar: UINavigationBar) {
        if let color = Self.color(style, "barAccentColor") {
            bar.tintColor = color
        }
        let background = Self.color(style, "barBackgroundColor")
        let text = Self.color(style, "barTextColor")
        guard background != nil || text != nil else { return }

        let standard = UINavigationBarAppearance()
        let scrollEdge = UINavigationBarAppearance()
        if let background = background {
            // The title and the system close button take the theme of the bar the app colored, not of the system.
            bar.overrideUserInterfaceStyle = isLight(background) ? .light : .dark
            standard.configureWithOpaqueBackground()
            standard.backgroundColor = background
            scrollEdge.configureWithOpaqueBackground()
            scrollEdge.backgroundColor = background
        } else {
            standard.configureWithDefaultBackground()
            scrollEdge.configureWithTransparentBackground()
        }
        if let text = text {
            standard.titleTextAttributes = [.foregroundColor: text]
            scrollEdge.titleTextAttributes = [.foregroundColor: text]
        }
        bar.standardAppearance = standard
        bar.compactAppearance = standard
        bar.scrollEdgeAppearance = scrollEdge
    }

    /// Whether dark content reads better on the color than light content, by WCAG relative luminance.
    private static func isLight(_ color: UIColor) -> Bool {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        func linear(_ c: CGFloat) -> CGFloat { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let luminance = 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        return luminance > 0.179
    }

    private func topViewController() -> UIViewController? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
        var controller = window?.rootViewController
        while let presented = controller?.presentedViewController {
            controller = presented
        }
        return controller
    }

    // MARK: - Style values

    private static func color(_ style: [String: Any], _ key: String) -> UIColor? {
        guard let value = style[key] as? String else { return nil }
        return color(fromHex: value)
    }

    private func image(forAsset asset: String) -> UIImage? {
        let key = registrar.lookupKey(forAsset: asset)
        guard let path = Bundle.main.path(forResource: key, ofType: nil) else { return nil }
        return UIImage(contentsOfFile: path)
    }

    /// Accepts `#RGB`, `#RRGGBB`, `#AARRGGBB`, `0xRRGGBB` and `0xAARRGGBB`, as the legacy inbox did.
    static func color(fromHex value: String) -> UIColor? {
        let pattern = "^(#[0-9A-F]{3}|(0x|#)([0-9A-F]{2})?[0-9A-F]{6})$"
        guard value.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }

        var hex = value
        if hex.hasPrefix("#") {
            hex.removeFirst()
        } else {
            hex.removeFirst(2)
        }
        if hex.count == 3 {
            hex = hex.map { "\($0)\($0)" }.joined()
        }
        if hex.count == 6 {
            hex = "FF" + hex
        }
        guard let argb = UInt32(hex, radix: 16) else { return nil }
        return UIColor(red: CGFloat((argb >> 16) & 0xFF) / 255,
                       green: CGFloat((argb >> 8) & 0xFF) / 255,
                       blue: CGFloat(argb & 0xFF) / 255,
                       alpha: CGFloat((argb >> 24) & 0xFF) / 255)
    }

    // MARK: - Messages

    static func jsonString(_ message: PWInboxMessageProtocol, tappedButton: PushwooshInboxButton? = nil) -> String {
        var dictionary: [String: Any] = [
            "messageType": message.type.rawValue,
            "imageUrl": message.imageUrl ?? "",
            "code": message.code ?? "",
            "title": message.title ?? "",
            "message": message.message ?? "",
            "sendDate": message.sendDate.map { sendDateFormatter.string(from: $0) } ?? "",
            "isRead": message.isRead,
            "isActionPerformed": message.isActionPerformed,
            "actionParams": message.actionParams ?? [:],
        ]
        if let customData = message.actionParams?["u"] {
            dictionary["customData"] = customData
        }
        if let button = tappedButton {
            dictionary["tappedButton"] = buttonDictionary(button)
        }
        guard JSONSerialization.isValidJSONObject(dictionary),
              let data = try? JSONSerialization.data(withJSONObject: dictionary, options: .prettyPrinted) else {
            return ""
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func buttonDictionary(_ button: PushwooshInboxButton) -> [String: Any] {
        var dictionary: [String: Any] = ["title": button.title]
        switch button.action {
        case .openURL(let url):
            dictionary["action"] = "openURL"
            dictionary["url"] = url.absoluteString
        case .dismiss:
            dictionary["action"] = "dismiss"
        case .markRead:
            dictionary["action"] = "markRead"
        case .custom(let payload):
            dictionary["action"] = "custom"
            dictionary["payload"] = payload
        @unknown default:
            break
        }
        return dictionary
    }

    private static let sendDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        return formatter
    }()

    private static func codes(fromCode code: Any?) -> [String] {
        guard let code = code as? String else { return [] }
        return [code]
    }

    private static func complete(_ result: FlutterResult, count: Int, error: Error?) {
        if let error = error {
            result(flutterError(error))
        } else {
            result(count)
        }
    }

    private static func flutterError(_ error: Error) -> FlutterError {
        let nsError = error as NSError
        return FlutterError(code: "Error \(nsError.code)", message: nsError.domain, details: nsError.localizedDescription)
    }
}

/// Reports the taps of one inbox screen and tells InboxKit whether to run their default action.
private final class InboxTapForwarder: NSObject, PushwooshInboxKitDelegate {
    private let handlesTaps: Bool
    private let onTap: (String) -> Void

    init(handlesTaps: Bool, onTap: @escaping (String) -> Void) {
        self.handlesTaps = handlesTaps
        self.onTap = onTap
    }

    func inboxKit(_ vc: PushwooshInboxKitViewController, didSelect message: PWInboxMessageProtocol) -> Bool {
        onTap(PushwooshInboxPlugin.jsonString(message))
        return !handlesTaps
    }

    func inboxKit(_ vc: PushwooshInboxKitViewController,
                  didTapButton button: PushwooshInboxButton,
                  onMessage message: PWInboxMessageProtocol) -> Bool {
        onTap(PushwooshInboxPlugin.jsonString(message, tappedButton: button))
        return !handlesTaps
    }
}
