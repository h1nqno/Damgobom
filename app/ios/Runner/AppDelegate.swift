import Flutter
import LinkPresentation
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    private let reminderID = "damgobom.weekly"
    private let tapKey = "damgobom.reminderTapped"
    private var localChannel: FlutterMethodChannel?

    override func application(_ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let result = super.application(application, didFinishLaunchingWithOptions: launchOptions)
        UNUserNotificationCenter.current().delegate = self
        return result
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
        let channel = FlutterMethodChannel(name: "com.example.damgobom/local",
            binaryMessenger: engineBridge.applicationRegistrar.messenger())
        localChannel = channel
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { return }
            do {
                switch call.method {
                case "pendingShares":
                    result(try ShareInbox.pending())
                case "acknowledgeShare":
                    guard let id = call.arguments as? String else { throw ShareInbox.InboxError.invalidRecord }
                    try ShareInbox.acknowledge(id)
                    result(nil)
                case "consumeReminderTap":
                    let tapped = UserDefaults.standard.bool(forKey: self.tapKey)
                    UserDefaults.standard.removeObject(forKey: self.tapKey)
                    result(tapped)
                case "configureReminder":
                    let arguments = call.arguments as? [String: Any] ?? [:]
                    self.configureReminder(enabled: arguments["enabled"] as? Bool ?? false,
                        requestPermission: arguments["requestPermission"] as? Bool ?? false, result: result)
                case "pageTitle":
                    self.pageTitle(call.arguments as? String, result: result)
                case "youtubeTitle":
                    self.youtubeTitle(call.arguments as? String, result: result)
                case "shareFile":
                    self.shareFile(call.arguments as? [String: Any], result: result)
                default: result(FlutterMethodNotImplemented)
                }
            } catch {
                result(FlutterError(code: "LOCAL_STORAGE", message: "기기 저장 내용을 처리하지 못했습니다.", details: nil))
            }
        }
    }

    // Web page title via LinkPresentation (handles redirects and encodings).
    private func pageTitle(_ value: String?, result: @escaping FlutterResult) {
        guard let value, let url = ShareInbox.validURL(value) else { return result(nil) }
        let provider = LPMetadataProvider()
        provider.timeout = 8
        provider.shouldFetchSubresources = false
        provider.startFetchingMetadata(for: url) { metadata, _ in
            _ = provider // Keep the provider alive until it finishes.
            DispatchQueue.main.async { result(metadata?.title) }
        }
    }

    // YouTube title via the official oEmbed endpoint (no API key).
    private func youtubeTitle(_ value: String?, result: @escaping FlutterResult) {
        var components = URLComponents(string: "https://www.youtube.com/oembed")!
        components.queryItems = [URLQueryItem(name: "url", value: value), URLQueryItem(name: "format", value: "json")]
        guard value != nil, let url = components.url else { return result(nil) }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        URLSession.shared.dataTask(with: request) { data, response, _ in
            var title: String?
            if (response as? HTTPURLResponse)?.statusCode == 200, let data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                title = json["title"] as? String
            }
            DispatchQueue.main.async { result(title) }
        }.resume()
    }

    // Export: write a temporary file and present the share sheet for it.
    private func shareFile(_ arguments: [String: Any]?, result: @escaping FlutterResult) {
        guard let name = arguments?["name"] as? String, !name.contains("/"),
              let text = arguments?["text"] as? String,
              var top = UIApplication.shared.connectedScenes
                .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController
        else { return result(false) }
        while let presented = top.presentedViewController { top = presented }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try text.write(to: url, atomically: true, encoding: .utf8) } catch { return result(false) }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = top.view
        sheet.popoverPresentationController?.sourceRect = CGRect(
            x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
        sheet.completionWithItemsHandler = { _, completed, _, _ in
            try? FileManager.default.removeItem(at: url)
            result(completed)
        }
        top.present(sheet, animated: true)
    }

    private func configureReminder(enabled: Bool, requestPermission: Bool, result: @escaping FlutterResult) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            if requestPermission && settings.authorizationStatus == .notDetermined {
                center.requestAuthorization(options: [.alert, .sound, .badge]) { _, error in
                    if error != nil {
                        DispatchQueue.main.async { result(FlutterError(code: "NOTIFICATIONS", message: "알림 권한 요청에 실패했습니다.", details: nil)) }
                    } else {
                        self.configureReminder(enabled: enabled, requestPermission: false, result: result)
                    }
                }
                return
            }
            let allowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
            guard enabled && allowed else {
                center.removePendingNotificationRequests(withIdentifiers: [self.reminderID])
                center.removeDeliveredNotifications(withIdentifiers: [self.reminderID])
                let status = allowed ? "authorized" : settings.authorizationStatus == .denied ? "denied" : "notDetermined"
                DispatchQueue.main.async { result(status) }
                return
            }
            let content = UNMutableNotificationContent()
            content.title = "담고봄"
            content.body = "저장한 링크를 확인해 보세요"
            content.sound = .default
            var components = DateComponents()
            components.weekday = 1
            components.hour = 20
            components.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            center.add(UNNotificationRequest(identifier: self.reminderID, content: content, trigger: trigger)) { error in
                DispatchQueue.main.async {
                    if error != nil {
                        result(FlutterError(code: "NOTIFICATIONS", message: "알림을 예약하지 못했습니다.", details: nil))
                    } else { result("authorized") }
                }
            }
        }
    }

    override func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.notification.request.identifier == reminderID {
            UserDefaults.standard.set(true, forKey: tapKey)
            localChannel?.invokeMethod("reminderTapped", arguments: nil)
            completionHandler()
        } else {
            super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
        }
    }
}
