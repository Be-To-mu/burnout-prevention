# Burnout Prevention

## Repository map

| Need | Start here |
| --- | --- |
| Product and scope | [README](README.md), [design](docs/superpowers/specs/2026-11-28-burnout-prevention-design.md), [implementation plan](docs/superpowers/plans/2026-11-28-burnout-prevention.md) |
| iPhone app and extension | [XcodeGen project](project.yml), [app entry point](App/BurnoutApp.swift), [notification service](Notify/NotificationService.swift) |
| Decision logic and synthetic fixtures | [Swift package](Core/Package.swift), [Core tests](Core/Tests/BurnoutCoreTests) |
| Platform integrations | [HealthKit](App/HealthStore.swift), [EventKit](App/CalendarStore.swift), [Simulator tests](AppTests) |
| Laptop controller | [Server](laptop/server.py), [APNs](laptop/apns.py), [tests](laptop/tests) |
| Marketing videos | [Remotion project](marketing/videos/README.md) |

## Product and platform

- Build a native iPhone app with SwiftUI and Apple frameworks. Keep platform integrations and decision logic testable with synthetic inputs.
- Describe insights as wellness trends and make uncertainty clear. Keep health data on device and out of logs and analytics.
- Request HealthKit and Calendar access in context. Only generate and write tagged sample health data. Empty HealthKit results leave read authorization unknown. [HealthKit authorization](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data)
- Use `HealthStore.write(_:profile:)` to load the current profile's history. Pass `replacingHistory: false` for live demo readings.
- Use the selected demo calendar. A user action must precede any change, and invited events require asking the organiser.
- Give screens clear hierarchy, support Dynamic Type and VoiceOver, and trim copy the controls already convey.
- Keep health data off the Lock Screen if a future break timer uses Live Activities. The timer needs to work when Live Activities are disabled. [Apple Live Activities guide](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)

## Build

- Copy `Config.example.xcconfig` to `Config.xcconfig` and set `DEVELOPMENT_TEAM` for device builds.
- Run `xcodegen generate`. Make project changes in `project.yml`.
- Build with `xcodebuild -scheme Burnout -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build`.
- In `laptop/`, run `uv run uvicorn server:app --host 0.0.0.0 --port 8787`. Configure push credentials using `laptop/.env.example`.

## Personal (free team) device build

A free Personal Team can't sign push notifications or App Groups, so use the personal entitlements and your own bundle ID.
Laptop pushes won't arrive in the background; everything else works.

```sh
xcodebuild -scheme Burnout -destination 'id=<device UDID>' -allowProvisioningUpdates \
  DEVELOPMENT_TEAM=<personal team ID> DOULA_BUNDLE_ID=com.<you>.doula \
  DOULA_APP_ENTITLEMENTS=App/App.personal.entitlements DOULA_NOTIFY_ENTITLEMENTS=Notify/Notify.personal.entitlements build
xcrun devicectl device install app --device <UDID> <DerivedData>/Build/Products/Debug-iphoneos/Burnout.app
```
Never pass `--remove-existing-content` to devicectl: it wipes the app's data. Trust the developer profile once in iOS Settings → General → VPN & Device Management.

## Verification

- Start with a narrow test. Use `swift test --package-path Core --filter <test>` or `xcodebuild test -scheme Burnout -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -only-testing:AppTests/<test>`.
- Run the full suites once at the end with `swift test --package-path Core`, `uv run --directory laptop pytest -q`, and the Simulator test command without `-only-testing`. Run HealthKit tests on a synthetic-only Simulator and grant the requested access there.
- Inspect Simulator interactions through the accessibility tree and use screenshots for visual checks. Verify Google Calendar sync and APNs delivery on an iPhone during rehearsal.
- Search by symbol or filename with `rg`. Check missing-data behavior, and report checks and verification gaps in the handoff. Stop after two unsuccessful attempts at the same fix.

## Secrets

Keep `*.p8`, device tokens, `Config.xcconfig`, `laptop/.env`, and the demo account password out of Git.
