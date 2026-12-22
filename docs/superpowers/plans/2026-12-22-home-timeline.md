# Home timeline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the Doula home and Trends tabs with one scrollable, zoomable stress and recovery timeline, and regroup the app into three tabs: Doula, Relax and Profile.

**Architecture:** A pure `StressTimeline` model in `BurnoutCore` labels every 5-minute window (active, recovery, stress, steady or unknown), finds peaks and summarises any visible range. `AppModel` builds it on refresh. A SwiftUI `Canvas` view draws it, with a drag gesture to pan and a magnify gesture to zoom, using a tested `TimelineViewport`.

**Tech Stack:** Swift 6, SwiftUI (iOS 26), HealthKit, EventKit, Swift Testing, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-22-home-timeline-design.md` (mock-up: board 32 on the concept canvas).

## Global Constraints

- Window length: 5 minutes. Peaks: local highs above **0.7**, at least **1 hour** apart. Level clamped to **±3**.
- Zoom: **24 h** to **168 h** wide. The view never ends after now, or starts before the first loaded data (history is `AppModel.historyDays` = 28).
- Active: more than **300 steps in 15 minutes**, a HealthKit workout, or a calendar event where `activity(for:) != nil` and the activity is walk, run, gym or yoga.
- Axis copy: "↑ Stressed" above the graph and "↓ Recovery" below it. No "Usual" label, no legend line, no balls on the centre line, no strips on top of meetings.
- Tiles, in order: Meetings (time), Active (time), Peaks (count), Recovery (time). Card: "Most stressful moment", or "No stress peaks in this stretch".
- Tabs: Doula (`sun.horizon`), Relax (`leaf`), Profile (`person.crop.circle`, badge = open check-ins). Trends is removed.
- Keep the "Sample data" label. Colours from `Theme`: rust `stressText`, moss `moss`, teal `oxygen`, meetings `pale`.
- Never pass `--remove-existing-content` to devicectl.

## Review Focus

1. **No health data yet** (fresh install): home shows the setup card (choose demo calendar / load sample data), not an empty or crashed graph. Owned by Task 4.
2. **HRV missing for a window** (a real watch that samples HRV sparsely): the state falls back to heart rate alone, rather than going unknown. Test in Task 1.
3. **A range with no peaks, or one that is all active or unknown:** the summary has `topPeak == nil` and zero counts, no division by zero. Test in Task 1.
4. **A pinch or drag past the limits** (before 28 days, after now, under 24 h or over 168 h): the viewport clamps. Tests in Task 1.
5. **Night-time**, when sample data has no heart rate: sleep segments read as recovery, not as hatched no-data. Test in Task 1.

---

### Task 1: `StressTimeline` and `TimelineViewport` in BurnoutCore

**Files:**
- Create: `Core/Sources/BurnoutCore/StressTimeline.swift`
- Test: `Core/Tests/BurnoutCoreTests/StressTimelineTests.swift` (use `testCal`, `at(_:_:_:)`, `ev(...)` from `Helpers.swift`)

**Interfaces (Produces):**
```swift
public enum TimelineState: String, Sendable { case active, recovery, stress, steady, unknown }
public struct TimelineWindow: Sendable, Equatable { public let start: Date; public let state: TimelineState; public let level: Double? } // nil for active/unknown
public struct TimelinePeak: Sendable, Equatable { public let time: Date; public let level: Double }
public struct TimelineMeeting: Sendable, Equatable { public let interval: DateInterval; public let title: String }
public struct TimelineSummary: Sendable, Equatable {
    public let meetings: TimeInterval; public let active: TimeInterval; public let recovery: TimeInterval
    public let peaks: Int; public let topPeak: TimelinePeak?; public let topMeeting: String?; public let calmBy: Date?
}
public struct StressTimeline: Sendable {
    public static let step: TimeInterval = 300
    public let windows: [TimelineWindow]; public let peaks: [TimelinePeak]; public let meetings: [TimelineMeeting]
    public let active: [DateInterval]          // merged active stretches, for grey bands
    public init(hr: [HRPoint], hrv: [(Date, Double)], steps: [(Date, Double)], sleep: [SleepSegment],
                workouts: [DateInterval], events: [CalEvent], baseline: Baseline, hrvBaseline: Baseline,
                from: Date, to: Date, calendar: Calendar = .current)
    public func summary(in range: DateInterval) -> TimelineSummary
}
public struct TimelineViewport: Sendable, Equatable {
    public static let minSpan: TimeInterval = 86_400, maxSpan: TimeInterval = 604_800
    public var end: Date; public var span: TimeInterval
    public var range: DateInterval { get }
    public func panned(by seconds: TimeInterval, earliest: Date, now: Date) -> TimelineViewport   // + = later
    public func zoomed(by scale: Double, anchor: Double, earliest: Date, now: Date) -> TimelineViewport // scale > 1 = zoom in; anchor 0…1 across the width stays put
}
```

Rules (per window `[t, t+5m)`, in this order):
1. **active** if it overlaps a workout, a calendar walk/run/gym/yoga event, or a 15-minute step bucket over 300.
2. **recovery** if it lies in a sleep segment whose stage is not `.awake`: level `min(z, -1)` when there is heart rate, else `-1.2`.
3. No heart rate samples → **unknown**.
4. `z` = mean `baseline.z` of the window's samples, then a 3-window centred moving average, clamped ±3. `hz` = `hrvBaseline.z` of the HRV sample nearest `t` within 10 minutes, or nil.
5. **stress** if `z > 0.5` and (`hz == nil` or `hz < 0`); **recovery** if `z < -0.5` and (`hz == nil` or `hz > 0`); otherwise **steady**, with the level clamped to ±0.5 (the HRV disagreed, so the line stays near the centre).

Peaks: among stress windows, local maxima with level > 0.7. Walk them highest first and drop any within 1 hour of one already kept, then sort by time. Summary: meetings = the merged meeting time clipped to the range; active = the active time clipped; recovery = 5 min × the recovery windows in range; `topPeak` = the highest peak in range; `topMeeting` = the title of the meeting covering `topPeak.time`; `calmBy` = the start of the first window after `topPeak` whose level ≤ 0.3. Meetings = events with `activity(for:) == nil`, not all-day, ending before `to`.

- [ ] **Step 1: Write the failing tests**

```swift
@Test func labelsStressOnlyWhenHrvAgrees()      // HR z≈+2 for 30 min with HRV z −1 → stress windows, and one peak at the window with the highest level
@Test func fallsBackToHeartRateWithoutHrv()     // same HR, hrv: [] → stress
@Test func hrvDisagreementStaysSteady()         // HR z +2, HRV z +1 → .steady, every level within −0.5…0.5
@Test func stepsAndWalksAreActiveNotStress()    // 400 steps in a bucket at a stress HR → .active, level nil, no peak; ev("w","Lunch walk",12,0,12,30) → active
@Test func sleepIsRecoveryWithoutHeartRate()    // sleep segment 23:00–07:00, no HR → .recovery, level −1.2
@Test func gapIsUnknown()                       // no HR, awake → .unknown
@Test func peaksAreAnHourApart()                // two highs 40 min apart → 1 peak (the higher); 90 min apart → 2
@Test func summaryOfQuietRangeIsEmpty()         // a range of only unknown → peaks 0, topPeak nil, recovery 0
@Test func summaryNamesMeetingAndCalmBy()       // peak inside ev("a","All-hands",15,0,16,0) → topMeeting "All-hands", calmBy == the first window ≤ 0.3 after it
@Test func viewportClampsPanAndZoom()           // pan +2 days past now → end == now; pan before earliest → start == earliest;
                                                // zoomed(by: 10) → span 86_400; zoomed(by: 0.01) → span 604_800; zoom at anchor 0.25 keeps that time under the anchor
```
Write each with exact `#expect`s on the states, levels and dates above. Build the baselines with `Baseline(mean: [h: 60], sd: [h: 5])` for every hour, and the HRV one with `mean 50, sd 10`.

- [ ] **Step 2:** Run `swift test --package-path Core --filter StressTimelineTests`. Expected: it fails to compile (no `StressTimeline`).
- [ ] **Step 3:** Implement `StressTimeline.swift` to the interface and rules above.
- [ ] **Step 4:** Run `swift test --package-path Core`. Expected: every test passes.
- [ ] **Step 5:** Commit with the message "Add a five-minute stress timeline with peaks, active stretches and a viewport".

### Task 2: Sample data writes HRV every 5 minutes

**Files:**
- Modify: `Core/Sources/BurnoutCore/SampleData.swift` (the `for hour in [8, 13, 20]` HRV loop, about line 94)
- Test: `Core/Tests/BurnoutCoreTests/SampleDataTests.swift:54`

**Interfaces:** It produces only data, for the `StressTimeline.init` from Task 1.

HRV is written in the same 5-minute loop as heart rate, from 07:00 to 23:00: `55 + 3·normal`, × **0.85** on a cause day (this keeps the existing odd/even-day test true), × **0.7** inside a cause meeting, × **0.9** in other meetings, × **1.2** for 60 minutes after a walk ends.

- [ ] **Step 1:** Change the test at line 54 to `#expect(day.hrv.count == day.heartRate.count)`, and add `@Test func hrvDipsInCauseMeetings()`: the mean HRV during cause meetings is lower than the mean outside meetings on the same days.
- [ ] **Step 2:** Run `swift test --package-path Core --filter SampleDataTests`. Expected: the two tests fail.
- [ ] **Step 3:** Implement the rule above. Do not consume extra `random` draws before the heart-rate draw, or the existing determinism test may change. Draw the HRV noise right after the heart-rate noise, in the same loop.
- [ ] **Step 4:** Run `swift test --package-path Core`. Expected: everything passes, including `LearnersTests`, which use `hrv`.
- [ ] **Step 5:** Commit with the message "Write sample HRV every five minutes, lower in stressful meetings".

### Task 3: AppModel builds the timeline (workouts + HRV baseline)

**Files:**
- Modify: `App/HealthSource.swift` (add `func workouts(from: Date, to: Date) async throws -> [DateInterval]`)
- Modify: `App/HealthStore.swift` (add `HKWorkoutType.workoutType()` to the read set only, not to share; implement with an `HKSampleQuery`)
- Modify: `App/SimulatorDemo.swift` `MemoryHealth`, `AppTests/AppModelTests.swift` `FakeHealth`: return `[]`
- Modify: `App/AppModel.swift`: in `refresh()`, after `baseline`, add `let hrvBaseline = learnBaseline(hr: hrv.map { HRPoint(date: $0.0, bpm: $0.1) }, steps: steps, busy: past)` and `timeline = StressTimeline(...)` over `from...t`. Remove `stressSeries`, `StressPoint` and `meetingIntervals`.
- Test: `AppTests/AppModelTests.swift`

**Interfaces:**
- Consumes: `StressTimeline.init` (Task 1).
- Produces: `AppModel.timeline: StressTimeline?` (`private(set)`, nil until there is heart rate) and `AppModel.timelineStart: Date` (= `now() - historyDays days`).

- [ ] **Step 1:** Add `@Test func refreshBuildsTimelineFromSamples()`: load the samples (as the existing tests do), refresh, then expect `model.timeline` non-nil, at least one `.stress` window and one `.recovery` window, and `!peaks.isEmpty`.
- [ ] **Step 2:** Run `xcodebuild test -scheme Burnout -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -only-testing:BurnoutTests/AppModelTests`. Expected: compile failure.
- [ ] **Step 3:** Implement the changes listed under Files.
- [ ] **Step 4:** Run the same command. Expected: it passes. Fix any compile errors in views that used `stressSeries` (`InsightsView`'s `StressLineChart`: delete it) or `meetingIntervals` (Trends: deleted in Task 4).
- [ ] **Step 5:** Commit with the message "Build the stress timeline on refresh, with workouts and an HRV baseline".

### Task 4: Home graph view and the three tabs

**Files:**
- Create: `App/Views/HomeView.swift` (the Doula tab: title row "Doula" with nothing beside it, then `HomeTimelineCard`)
- Create: `App/Views/HomeTimelineView.swift` (`HomeTimelineCard`: the range label, "Now ›" chip, `Canvas` graph, tiles and the most-stressful card)
- Rename: `App/Views/TodayView.swift` → `App/Views/RelaxView.swift` (`struct RelaxView`)
- Modify: `App/Views/ProfileView.swift` (becomes the Profile tab)
- Delete: `App/Views/TrendsView.swift`, `App/StressWeek.swift`, `AppTests/StressWeekTests.swift`, `App/Views/InsightsView.swift` (its sections move into `ProfileView`)
- Modify: `App/BurnoutApp.swift:63-67`
- Run `xcodegen generate` after the file changes.

**Interfaces:** It consumes `AppModel.timeline`, `AppModel.timelineStart`, `TimelineViewport` and `StressTimeline.summary(in:)`.

What each screen holds:
- **Home card:**
  - The range label, e.g. "Mon 21 – Tue 22 Dec" (`Date.FormatStyle` weekday + day, month on the last).
  - "Now ›" is shown when `viewport.end < now - 300`, and animates back.
  - Graph: about 372 pt tall. Hatched no-data, grey active bands (labelled with the activity name when `span ≤ 36 h`), pale meeting bands and a centre line. The line is coloured by level (rust > 0, moss ≈ 0, teal < 0) with a soft filament glow, and is broken over active and unknown windows. Peak dots; the top peak gets a halo and an "HH:MM" label that flips left near the right edge. A Now dot. Ticks every 3 h when `span ≤ 30 h`, every 6 h when `≤ 60 h`, otherwise day labels ("TUE 22").
  - `DragGesture` → `panned(by: -dx / width * span)`. `MagnifyGesture` → `zoomed(by: magnification, anchor: startLocation.x / width)`.
  - VoiceOver: one accessibility element, labelled with the range, the peak count and the most stressful moment.
  - The tiles and the card use `summary(in: viewport.range)`. Card copy: "Wednesday 15:00 · during All-hands · Back to calm by 15:55".
  - When `timeline == nil`: the old setup card (the `todayLabel` + "Choose demo calendar" / "Load sample data" buttons and the permission problem line, moved from `TodayView.today`).
- **Relax:**
  - `PageTitle("Relax")`, with no calendar or profile icons and no `today` card.
  - Keeps: favourites, "What calms you" + add, "Calm over time", and the sheets for catalog and scheduling.
  - The proposed-downtime "Review …" button moves here, above the favourites.
- **Profile:**
  - The existing title + gear + dark summary card.
  - Then the Insights sections in this order: `CheckInsSection`, Health data, Protecting your week, What stresses you, What helps you recover.
  - Then "Stressful moments" (the old `stressList`).
  - Then a "Demo setup" section with "Choose demo calendar" (the `CalendarView` sheet) and "Load sample data".
  - The Calming/Stressful picker and the calming list go (they live in Relax). `isSheet` usages of `ProfileView` go.

- [ ] **Step 1:** Run `grep -rn "TodayView\|InsightsView\|TrendsView\|StressWeek\|ProfileView()" App AppTests` and note every call site.
- [ ] **Step 2:** Make the file changes above, then run `xcodegen generate`.
- [ ] **Step 3:** Run `xcodebuild test -scheme Burnout -destination 'platform=iOS Simulator,name=iPhone 18 Pro'`. Expected: every test passes, with the SmokeTests updated for the new tab names.
- [ ] **Step 4:** Run in the simulator with sample data. Screenshot the home screen at 24 h, after a drag back, and zoomed out to 7 days, plus Relax and Profile. Check each against board 32 and the Global Constraints.
- [ ] **Step 5:** Commit with the message "Make the stress timeline Doula's home, split Relax and Profile tabs, drop Trends".

### Task 5: Ship

- [ ] **Step 1:** Run `swift test --package-path Core` and the full `xcodebuild test`. Both must pass.
- [ ] **Step 2:** Build for the device and install on Tom's iPhone (`00008140-000845222E63001C`) as in `AGENTS.md`'s personal-team section.
- [ ] **Step 3:** Push `tom/home-timeline`. Then fast-forward `main` to it and push `main` (Tom approved the merge to main on 22 Dec). Do not push `tom/scaffold-core`.
