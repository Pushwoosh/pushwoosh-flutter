import PushwooshCore
import PushwooshInboxKit
import UIKit
import XCTest

@testable import pushwoosh_inbox

final class PushwooshInboxPluginTests: XCTestCase {

    private func attributes(_ style: [String: Any]) -> PushwooshInboxKitAttributes {
        PushwooshInboxPlugin.attributes(from: style, image: { _ in nil })
    }

    // MARK: - Dark theme

    func testInboxKitFollowsTheSystemThemeWithoutAStyle() {
        XCTAssertTrue(attributes([:]).enableDarkTheme)
    }

    func testEachLegacyCardColorKeepsTheInboxLight() {
        for key in ["backgroundColor", "defaultTextColor", "titleColor", "readTitleColor",
                    "descriptionColor", "readDescriptionColor", "dateColor"] {
            XCTAssertFalse(attributes([key: "#000000"]).enableDarkTheme, key)
        }
    }

    func testExplicitDarkThemeWinsOverLegacyColors() {
        XCTAssertTrue(attributes(["titleColor": "#000000", "enableDarkTheme": true]).enableDarkTheme)
    }

    func testExplicitLightThemeWithoutLegacyColors() {
        XCTAssertFalse(attributes(["enableDarkTheme": false]).enableDarkTheme)
    }

    func testBarAndButtonColorsKeepTheSystemTheme() {
        let style: [String: Any] = [
            "barBackgroundColor": "#FFFFFF",
            "barTextColor": "#000000",
            "barAccentColor": "#000000",
            "accentColor": "#FF0000",
            "buttonTextColor": "#FFFFFF",
            "buttonBackgroundColor": "#6750A4",
            "pinIndicatorColor": "#FF0000",
        ]
        XCTAssertTrue(attributes(style).enableDarkTheme)
    }

    func testUnparsableLegacyColorKeepsTheSystemTheme() {
        XCTAssertTrue(attributes(["titleColor": "black"]).enableDarkTheme)
    }

    // MARK: - Buttons

    func testButtonFontSizeOfTheDefaultKeepsTheInboxKitFont() {
        let inboxKitFont = PushwooshInboxKitAttributes().style.buttonFont
        XCTAssertEqual(attributes(["buttonFontSize": Double(inboxKitFont.pointSize)]).style.buttonFont, inboxKitFont)
    }

    func testButtonFontSizeSetsTheSize() {
        XCTAssertEqual(attributes(["buttonFontSize": 18.0]).style.buttonFont.pointSize, 18)
    }

    // MARK: - Message JSON

    func testMessageTypeTravelsUnderTheKeyDartReads() throws {
        let types: [PWInboxMessageType] = [.plain, .richmedia, .URL, .deeplink]
        for type in types {
            let json = PushwooshInboxPlugin.jsonString(StubInboxMessage(type: type))
            let object = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
            XCTAssertEqual(object["messageType"] as? Int, type.rawValue)
            XCTAssertNil(object["type"])
        }
    }

    func testTappedButtonOfEachKindTravelsUnderTheKeysDartReads() throws {
        let cases: [(PushwooshInboxButton, [String: Any])] = [
            (PushwooshInboxButton(title: "Open", action: .openURL(URL(string: "https://example.com/sale")!)),
             ["title": "Open", "action": "openURL", "url": "https://example.com/sale"]),
            (PushwooshInboxButton(title: "Close", action: .dismiss), ["title": "Close", "action": "dismiss"]),
            (PushwooshInboxButton(title: "Read", action: .markRead), ["title": "Read", "action": "markRead"]),
            (PushwooshInboxButton(title: "Save", action: .custom(["tag": "save"])),
             ["title": "Save", "action": "custom", "payload": ["tag": "save"]]),
        ]
        for (button, expected) in cases {
            let json = PushwooshInboxPlugin.jsonString(StubInboxMessage(type: .plain), tappedButton: button)
            let object = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
            XCTAssertEqual(object["code"] as? String, "CODE-1")
            let tapped = try XCTUnwrap(object["tappedButton"] as? NSDictionary, button.title)
            XCTAssertEqual(tapped, expected as NSDictionary, button.title)
        }
    }

    func testMessageTapCarriesNoButton() throws {
        let json = PushwooshInboxPlugin.jsonString(StubInboxMessage(type: .plain))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        XCTAssertNil(object["tappedButton"])
    }

    // MARK: - Message taps

    private func inboxController(_ style: [String: Any], onTap: @escaping (String) -> Void = { _ in })
        -> PushwooshInboxKitViewController {
        PushwooshInboxPlugin.inboxController(style: style, image: { _ in nil }, onTap: onTap)
    }

    // MARK: - Navigation theme

    /// The interface styles the inbox navigation bar and the inbox list resolve their colors in, on screen under the
    /// given system theme.
    private func styles(_ style: [String: Any], system: UIUserInterfaceStyle)
        -> (bar: UIUserInterfaceStyle, inbox: UIUserInterfaceStyle) {
        let root = inboxController(style)
        let navigation = PushwooshInboxPlugin.inboxNavigation(root: root, style: style)
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: UIScreen.main.bounds)
        window.overrideUserInterfaceStyle = system
        window.rootViewController = navigation
        window.isHidden = false
        defer { window.isHidden = true }
        navigation.view.layoutIfNeeded()
        return (navigation.navigationBar.traitCollection.userInterfaceStyle, root.traitCollection.userInterfaceStyle)
    }

    private func barStyle(_ style: [String: Any], system: UIUserInterfaceStyle) -> UIUserInterfaceStyle {
        styles(style, system: system).bar
    }

    func testBarWithItsOwnBackgroundTakesTheThemeOfThatBackground() {
        XCTAssertEqual(barStyle(["barBackgroundColor": "#FFFFCC"], system: .dark), .light)
        XCTAssertEqual(barStyle(["barBackgroundColor": "#65F09A"], system: .dark), .light)
        XCTAssertEqual(barStyle(["barBackgroundColor": "#100A5C"], system: .light), .dark)
        XCTAssertEqual(barStyle(["barBackgroundColor": "#100A5C", "enableDarkTheme": false], system: .dark), .dark)
    }

    func testBarBackgroundLeavesTheInboxListInItsOwnTheme() {
        XCTAssertEqual(styles(["barBackgroundColor": "#FFFFCC"], system: .dark).inbox, .dark)
        XCTAssertEqual(styles(["barBackgroundColor": "#100A5C", "enableDarkTheme": false], system: .dark).inbox, .light)
    }

    func testLightInboxKeepsALightBarUnderTheDarkSystemTheme() {
        XCTAssertEqual(barStyle(["enableDarkTheme": false], system: .dark), .light)
        XCTAssertEqual(barStyle(["titleColor": "#100A5C"], system: .dark), .light)
        XCTAssertEqual(barStyle(["enableDarkTheme": false], system: .light), .light)
    }

    func testBarOfAnInboxThatMayGoDarkFollowsTheSystemTheme() {
        XCTAssertEqual(barStyle([:], system: .dark), .dark)
        XCTAssertEqual(barStyle(["enableDarkTheme": true, "titleColor": "#100A5C"], system: .dark), .dark)
        XCTAssertEqual(barStyle([:], system: .light), .light)
    }

    // MARK: - Close button

    private func closeButton(_ style: [String: Any]) -> UIBarButtonItem {
        PushwooshInboxPlugin.closeButton(style: style, target: nil, action: Selector(("closeInbox")))
    }

    private func isSystemClose(_ button: UIBarButtonItem) -> Bool {
        button.image == nil
    }

    func testCloseButtonTakesTheBarAccentColorThenTheBarTextColor() {
        let accent = PushwooshInboxPlugin.color(fromHex: "#190EB8")
        let text = PushwooshInboxPlugin.color(fromHex: "#100A5C")
        let withAccent = closeButton(["barAccentColor": "#190EB8", "barTextColor": "#100A5C", "barBackgroundColor": "#65F09A"])
        let withText = closeButton(["barTextColor": "#100A5C"])

        XCTAssertEqual(withAccent.tintColor, accent)
        if #available(iOS 26, *) {
            XCTAssertTrue(isSystemClose(withAccent))
            XCTAssertTrue(isSystemClose(withText))
        } else {
            // The system close button of earlier iOS keeps its own gray whatever its tint.
            XCTAssertFalse(isSystemClose(withAccent))
            XCTAssertFalse(isSystemClose(withText))
            XCTAssertEqual(withText.tintColor, text)
        }
    }

    func testCloseButtonWithoutBarTintColorsIsTheSystemOne() {
        XCTAssertTrue(isSystemClose(closeButton([:])))
        XCTAssertTrue(isSystemClose(closeButton(["enableDarkTheme": false, "titleColor": "#100A5C"])))
        XCTAssertTrue(isSystemClose(closeButton(["barBackgroundColor": "#65F09A"])))
    }

    func testInboxKeepsItsTapHandlingAfterAnotherInboxWithoutItOpens() throws {
        var taps: [String] = []
        let first = inboxController(["handleMessageTap": true], onTap: { taps.append($0) })
        let second = inboxController([:])
        let message = StubInboxMessage(type: .URL)
        let button = PushwooshInboxButton(title: "Open", action: .openURL(URL(string: "https://example.com")!))

        let firstDelegate = try XCTUnwrap(first.delegate)
        XCTAssertFalse(firstDelegate.inboxKit(first, didSelect: message))
        XCTAssertFalse(firstDelegate.inboxKit(first, didTapButton: button, onMessage: message))
        XCTAssertEqual(taps.count, 2)

        let secondDelegate = try XCTUnwrap(second.delegate)
        XCTAssertTrue(secondDelegate.inboxKit(second, didSelect: message))
        XCTAssertTrue(secondDelegate.inboxKit(second, didTapButton: button, onMessage: message))
    }
}

private final class StubInboxMessage: NSObject, PWInboxMessageProtocol {
    let type: PWInboxMessageType
    let code: String! = "CODE-1"
    let title: String! = "title"
    let imageUrl: String! = nil
    let message: String! = "message"
    let sendDate: Date! = Date(timeIntervalSince1970: 0)
    let isRead = false
    let isActionPerformed = false
    let actionParams: [AnyHashable: Any]! = [:]
    let attachmentUrl: String! = nil
    let tabId: String? = nil

    init(type: PWInboxMessageType) {
        self.type = type
    }
}
