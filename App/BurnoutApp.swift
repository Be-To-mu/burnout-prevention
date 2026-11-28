import BurnoutCore
import EventKit
import SwiftUI
import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate {
    /// Set by BurnoutApp before launch finishes.
    @MainActor static var model: AppModel?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        NotificationActions.shared.model = AppDelegate.model
        NotificationActions.shared.register()
        application.registerForRemoteNotifications()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        Task { @MainActor in AppDelegate.model?.registerPushToken(token) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Push registration failed: \(error.localizedDescription)")
    }
}

@main
struct BurnoutApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: AppModel

    @State private var tab = "today"
    @State private var library = ActivityLibrary()
    @AppStorage("onboarded") private var onboarded = false

    init() {
        #if DEBUG && targetEnvironment(simulator)
        let m = SimulatorDemo.tsvPath != nil ? AppModel(health: SimulatorDemo.MemoryHealth()) : AppModel()
        _tab = State(initialValue: SimulatorDemo.tab ?? "today")
        if SimulatorDemo.tsvPath != nil { UserDefaults.standard.set(!SimulatorDemo.showOnboarding, forKey: "onboarded") }
        #else
        let m = AppModel()
        #endif
        _model = State(initialValue: m)
        AppDelegate.model = m
    }

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                Tab("Doula", systemImage: "sun.horizon", value: "today") { TodayView(openProfile: { tab = "profile" }) }
                Tab("Insights", systemImage: "waveform.path.ecg", value: "insights") { InsightsView() }
                Tab("Profile", systemImage: "person.crop.circle", value: "profile") { ProfileView() }
                    .badge(model.openCheckIns.count)
            }
            .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { onboarded = !$0 })) {
                OnboardingView {
                    onboarded = true
                    Task {
                        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge, .timeSensitive])
                        await model.requestPermissions()
                        if model.demoMode { await model.loadSamples(preservingResponses: true) } else { await model.refresh() }
                    }
                }
                .environment(library)
            }
            .tint(Theme.bark)
            .environment(library)
            .sheet(item: $model.notificationSheet) { item in
                Group {
                    switch item.content {
                    case .checkIn(let eventID, let title, let observedHR):
                        NotificationCheckInView(eventID: eventID, eventTitle: title, observedHR: observedHR)
                    case .proposal(let plan):
                        ProposalView(plan: plan)
                    }
                }
                .environment(model)
            }
            .environment(model)
            .task {
                #if DEBUG && targetEnvironment(simulator)
                let skipNotificationPrompt = SimulatorDemo.tsvPath != nil
                #else
                let skipNotificationPrompt = false
                #endif
                guard onboarded else { return }   // first run: onboarding asks once it's done
                if !skipNotificationPrompt {
                    _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge, .timeSensitive])
                }
                await model.requestPermissions()
                #if DEBUG && targetEnvironment(simulator)
                if let path = SimulatorDemo.tsvPath {
                    await SimulatorDemo.seed(model.calendar, path: path)
                    await model.loadSamples()
                    return
                }
                #endif
                // Demo: fresh sample data on every launch.
                if model.demoMode { await model.loadSamples(preservingResponses: true) } else { await model.refresh() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
                Task { await model.refresh() }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.startPolling(); Task { await model.refresh() } } else { model.stopPolling() }
        }
    }
}
