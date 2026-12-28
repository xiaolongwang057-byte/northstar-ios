import Foundation
import Combine
import UserNotifications

final class NotificationManager: ObservableObject {
    static let shared = NotificationManager()
    private let key = "northstar.dailyReminder.enabled"
    private let identifier = "northstar.daily.research"

    @Published var enabled: Bool = false
    @Published var authorizationDenied = false

    init() {
        enabled = UserDefaults.standard.bool(forKey: key)
    }

    func syncState() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let isAuth = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
                self.authorizationDenied = (settings.authorizationStatus == .denied)
                if !isAuth && self.enabled {
                    self.enabled = false
                    UserDefaults.standard.set(false, forKey: self.key)
                }
            }
        }
    }

    func setEnabled(_ on: Bool) {
        let center = UNUserNotificationCenter.current()
        if on {
            center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.authorizationDenied = !granted
                    if granted {
                        self.schedule(center: center)
                    } else {
                        self.enabled = false
                        UserDefaults.standard.set(false, forKey: self.key)
                    }
                }
            }
        } else {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            enabled = false
            UserDefaults.standard.set(false, forKey: key)
        }
    }

    private func schedule(center: UNUserNotificationCenter) {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        let content = UNMutableNotificationContent()
        content.title = "NorthStar Lab"
        content.body = "Daily market structure research and watchlist check-in."
        content.sound = .default
        var comps = DateComponents()
        comps.hour = 16
        comps.minute = 30
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let req = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(req) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.enabled = true
                UserDefaults.standard.set(true, forKey: self.key)
            }
        }
    }
}
