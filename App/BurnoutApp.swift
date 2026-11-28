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

    init() {
        let m = AppModel()
        _model = State(initialValue: m)
        AppDelegate.model = m
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                Tab("Today", systemImage: "house") { RootView() }
                Tab("Calendar", systemImage: "calendar") {
                    CalendarView(store: model.calendar) {
                        Task { await model.refresh() }
                    }
                }
            }
            .environment(model)
            .task {
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge, .timeSensitive])
                await model.requestPermissions()
                await model.refresh()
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

/// Temporary until the real screens (plan Task 12) land.
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            List {
                Section("Status · Sample data") {
                    switch model.status {
                    case .calm: Text("Calm")
                    case .spike(let hr): Text("Stress spike · \(Int(hr)) bpm")
                    }
                    Text(model.laptopConnected ? "Laptop connected" : "Laptop not connected").foregroundStyle(.secondary)
                    ForEach(model.permissionProblems, id: \.self) { Text($0).foregroundStyle(.red) }
                    if let e = model.lastError { Text(e).foregroundStyle(.red) }
                }
                Section("What stresses you") {
                    ForEach((model.snapshot?.factorScores ?? []).filter(\.isStressor).prefix(5), id: \.self) { s in
                        Text("\(s.factor.label): +\(Int(s.lift * 100))% · \(s.samples) events")
                    }
                }
                Section("What helps you recover") {
                    ForEach(model.snapshot?.recovery ?? [], id: \.self) { r in
                        Text("\(r.activity.label): −\(Int(r.drop * 100))% · \(r.samples) times")
                    }
                }
                Section("Coming up") {
                    ForEach(model.flaggedUpcoming, id: \.event.id) { f in
                        VStack(alignment: .leading) { Text(f.event.title); Text(f.reason).font(.caption).foregroundStyle(.secondary) }
                    }
                }
                Section {
                    Button("Load sample data") { Task { await model.loadSamples() } }.disabled(model.isWorking)
                    Button("Reset demo", role: .destructive) { Task { await model.reset() } }.disabled(model.isWorking)
                }
            }
            .navigationTitle("Burnout")
        }
    }
}
