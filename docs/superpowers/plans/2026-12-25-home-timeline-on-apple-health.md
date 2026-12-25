# Home timeline on Apple Health Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Put the stress timeline home screen on top of Alexei's Apple Health work. The timeline becomes the single stress calculation, and it also drives the meeting check-ins.

**Architecture:** Branch `tom/home` starts at `origin/main` (d6ae272), with the design, `StressTimeline` and the 5-minute sample HRV cherry-picked. `DashboardAnalysis.compute` builds the timeline from `HealthHistory`, which gains workouts, and derives each meeting's `MeetingEvidence.elevation` from it. The views come over from `tom/home-timeline`, adapted to Alexei's Apple Health states.

**Tech Stack:** Swift 6, SwiftUI (iOS 26), HealthKit, Swift Testing, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-22-home-timeline-design.md`, including the "Update 25 Dec" section. The earlier plan `2026-12-22-home-timeline.md` holds the view details (tiles, card copy, ticks, gestures); reuse them.

## Global Constraints

- Everything in the earlier plan's Global Constraints still holds.
- Gap fill: a window with no reading takes the level of the readings around it only when those are **≤ 15 minutes** apart.
- Check-in elevation: **sustained** = a timeline peak inside the meeting **and** at least 3 stress windows in a row (15 minutes) inside it. **repeated** = any stress window with a level above 0.7 inside it. Otherwise **none**. The lift comes from Alexei's `MeetingAnalyzer`; `observedZ` = the highest timeline level inside the meeting.
- No-heart-rate copy: not connected → "Connect Apple Health" (plus the sample data path). Connected but empty → "No heart rate readings in 4 weeks" + "Health settings".
- Never push without asking Tom first.

## Review Focus

1. **Apple Health connected but with some types denied** (`history.failed`): the graph shows what it has, and the "couldn't be loaded" line still shows.
2. **Readings every 7–10 minutes** (a real watch at rest): no hatching. Test in Task 1.
3. **A meeting with no readings:** elevation `.none`, no check-in. Test in Task 1.
4. **Switching between sample data and Apple Health:** the timeline is cleared, then rebuilt from the new source. Test in Task 2.
5. **A meeting that crosses the edge of the history:** the evidence only uses windows inside the meeting.

---

### Task 1: Gap fill and meeting evidence in `StressTimeline`

**Files:** Modify `Core/Sources/BurnoutCore/StressTimeline.swift`. Test `Core/Tests/BurnoutCoreTests/StressTimelineTests.swift`.

**Produces:** `public func evidence(for interval: DateInterval, lift: Double?) -> MeetingEvidence` on `StressTimeline`.

Gap fill: after the raw per-window z is computed, a window with no reading (and not active or asleep) takes the linear interpolation of the nearest windows with readings on each side, when the time between those two windows' starts is ≤ 900 s. Smoothing runs after the fill.

- [ ] **Step 1:** Write `fillsGapsUpToFifteenMinutes` (readings at 10:00 and 10:10 only → the 10:05 window is not `.unknown`), `leavesLongerGapsUnknown` (10:00 and 10:20 → 10:05, 10:10 and 10:15 are `.unknown`), and `evidenceFromTimeline`:
  - a peak plus 15 minutes of stress inside `All-hands` → `.sustained`, with `observedZ` the highest level;
  - a single 5-minute bump inside a meeting → `.repeated`;
  - a meeting with no readings → `.none`, with `lift` passed through unchanged.
- [ ] **Step 2:** Run `swift test --package-path Core --filter StressTimelineTests`. Expected: they fail.
- [ ] **Step 3:** Implement it.
- [ ] **Step 4:** Run `swift test --package-path Core`. Expected: all pass.
- [ ] **Step 5:** Commit: "Fill short heart-rate gaps and derive meeting evidence from the stress timeline".

### Task 2: The dashboard builds the timeline from Apple Health or sample data

**Files:**
- Modify: `App/HealthSource.swift` (add `workouts(from:to:)` to `HealthReader`, and `workouts` to `HealthHistory.load`, failure-tolerant like the others)
- Modify: `App/HealthStore.swift` (workout read type on device only)
- Modify: the fakes in `App/SimulatorDemo.swift` and `AppTests/`
- Modify: `App/DashboardAnalysis.swift` (add `timeline: StressTimeline?`; drop `series` and `meetings`; `pastMeetings` evidence = `timeline.evidence(for:lift: analyzer.analyze(...).lift)`)
- Modify: `App/AppModel.swift` (add `timeline`, `timelineStart`; remove `stressSeries`, `StressPoint` and `meetingIntervals`; clear `timeline` in `useAppleHealth`)
- Test: `AppTests/AppModelTests.swift`

- [ ] **Step 1:** Add the expectations to the existing sample-data test: `timeline` non-nil, with stress and recovery windows and peaks; after `useAppleHealth`, the timeline is rebuilt from the new reader. Add a test that a meeting's check-in follows timeline peaks: a sample meeting with a peak `needsCheckIn`.
- [ ] **Step 2:** Run `xcodebuild test … -only-testing:AppTests/AppModelTests`. Expected: compile failure.
- [ ] **Step 3:** Implement the changes listed under Files.
- [ ] **Step 4:** Run the same command. Expected: it passes.
- [ ] **Step 5:** Commit: "Build the stress timeline from Apple Health and drive check-ins from it".

### Task 3: Home, Relax and Profile on Alexei's screens

**Files:**
- Bring over `App/Views/HomeView.swift` and `App/Views/HomeTimelineView.swift` from `tom/home-timeline` (`git show tom/home-timeline:<path>`).
- `HomeView`'s empty state uses the copy from the Global Constraints, with Alexei's `useAppleHealth(true)`, `canSwitchHealthSource` and "Health settings" sheet.
- `TodayView` → `RelaxView`, as in the earlier plan. Remove the weekly rhythm, the Apple Health card and steps today.
- `ProfileView` + `ProfileSections` (from `InsightsView`), as in the earlier plan. Add an "Apple Health" card when `usesAppleHealth`: a "Connected" status, "Steps today: N" when `todaySteps` is set, and "Switch to sample data". Demo setup is shown only when not `usesAppleHealth`.
- Delete: `TrendsView.swift`, `StressWeek.swift`, `WeeklyRhythm.swift`, `WeeklyRhythmView.swift`, `RhythmField.swift`, `StressWeekTests.swift`, `WeeklyRhythmTests.swift`, and the `StressLineChart`.
- `CheckInsSection`: replace the `stressSeries` check with `model.timeline != nil`.
- `BurnoutApp`: the three tabs.

- [ ] **Step 1:** Run `git grep -n "stressSeries\|TrendsView\|WeeklyRhythm\|TodayView\|InsightsView\|StressWeek"` and note every call site.
- [ ] **Step 2:** Make the changes, then run `xcodegen generate`.
- [ ] **Step 3:** Run the full `xcodebuild test`. Expected: TEST SUCCEEDED.
- [ ] **Step 4:** Build for the device, install, and check on Tom's iPhone: both data sources, drag, pinch.
- [ ] **Step 5:** Commit: "Make the stress timeline Doula's home on Apple Health; Relax and Profile tabs; drop Trends and weekly rhythm".

### Task 4: Ship

- [ ] Core and app tests green, a fresh whole-branch review, then **ask Tom** before pushing `tom/home` and fast-forwarding `main`. If `origin/main` has moved again, rebase onto it first.
