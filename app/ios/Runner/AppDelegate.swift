import Flutter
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
                default: result(FlutterMethodNotImplemented)
                }
            } catch {
                result(FlutterError(code: "LOCAL_STORAGE", message: "기기 저장 내용을 처리하지 못했습니다.", details: nil))
            }
        }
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
