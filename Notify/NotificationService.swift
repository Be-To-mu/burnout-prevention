import BurnoutCore
import UserNotifications

/// Rewrites the laptop's generic push using the app's snapshot. Never touches EventKit or HealthKit.
final class NotificationService: UNNotificationServiceExtension {
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var original: UNNotificationContent?

    override func didReceive(_ request: UNNotificationRequest,
                             withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        self.contentHandler = contentHandler
        original = request.content
        guard let payload = PushPayload(userInfo: request.content.userInfo) else { return contentHandler(request.content) }

        let snapshot = SnapshotStore.read()
        if let snapshot { updateCheckIn(for: payload, snapshot: snapshot) }
        if payload.kind == .spike || payload.kind == .calm {
            PendingStore.appendSpike(eventID: snapshot.flatMap { currentEvent(at: payload.at, events: $0.events)?.id },
                                     at: payload.at, hr: payload.hr, profile: payload.profile, kind: payload.kind)
        }
        guard let composed = compose(payload, snapshot: snapshot),
              let content = request.content.mutableCopy() as? UNMutableNotificationContent else {
            return contentHandler(request.content)   // laptop's generic text, unchanged
        }
        content.title = composed.title
        content.body = composed.body
        content.categoryIdentifier = composed.category
        content.interruptionLevel = composed.passive ? .passive : .timeSensitive
        if composed.passive { content.sound = nil }
        var info = content.userInfo
        for (k, v) in composed.userInfo { info[k] = v }
        content.userInfo = info
        contentHandler(content)
    }

    override func serviceExtensionTimeWillExpire() {
        if let contentHandler, let original { contentHandler(original) }
    }
}
