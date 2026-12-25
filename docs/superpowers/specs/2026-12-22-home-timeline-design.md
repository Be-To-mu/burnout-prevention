# Home timeline: stress, recovery and meetings in one scrollable graph

*22 Dec 2026 · Tom · new home screen and tab structure*

## Intent

The home screen shows, at a glance, when the body was stressed and when it recovered, next to the meetings and activity that explain it. It looks back, not at the live moment: asking someone if they are stressed mid-meeting does not help, looking back on the day does. Mock-up: board 32 on the [concept canvas](https://claude.ai/artifact/GcjDKKkaiq7NKDdF4ijSw1). Background on the stress model: [design note](https://claude.ai/artifact/CHKznpyzuVJ46EG4LwnAdQ).

## Tabs

The home screen and the Trends tab showed nearly the same thing, so the app moves to three tabs:

| Tab | What it is | Built from |
|---|---|---|
| **Doula** (home) | The scrollable stress and recovery graph, tiles and most stressful moment (below) | New; replaces Trends |
| **Relax** | A place to quickly plan relax moments and define what relaxes you: favourites, "What calms you", add an activity, schedule one | Today's Doula page, without the calendar button, the "Today · Calm" card and the profile button |
| **Profile** | What Doula has learned and the person's settings: health data, what stresses you, what helps you recover, check-ins, settings, demo setup (choose calendar, load sample data) | Today's Insights tab renamed, with the profile sheet and settings folded in |

The Trends tab and its `StressWeek` model go away once the home graph replaces them.

## Goals

- One graph on the Doula home screen, under the "Doula" title.
- Vertical axis: "↑ Stressed" above the graph, "↓ Recovery" below it, a faint centre line between. No "Usual" label.
- The line is coloured by level: moss at the centre, rust towards stressed, teal towards recovery, with the soft filament fill of the Trends tab.
- Scroll left to go back in time, right up to now. Pinch to zoom between 1 day and 7 days wide. A "Now ›" button returns to now.
- Stress is shown as **peaks**: a dot on each, the biggest in view highlighted with its time.
- Meetings from the calendar are pale green bands behind the line.
- Activity (walks, runs, workouts) is a grey band where the line pauses, labelled when zoomed in. No data is a hatched band.
- Under the graph, for what is in view: tiles for Meetings (time), Active (time), Peaks (count), Recovery (time); then a "Most stressful moment" card (time, the meeting it fell in, when it was back to calm), or "No stress peaks in this stretch".

## Non-goals

- Live, minute-by-minute stress or in-the-moment prompts.
- Beat-to-beat HRV, breathing rate or extra hardware.
- Changing notifications, the spike threshold logic or check-ins (separate work).

## Anti-goals

- Exercise shown as stress.
- A gap with no explanation: every pause in the line is either grey (active) or hatched (no data).
- Sample data presented as real: keep the "Sample data" label.

## The stress model

Each 5-minute window gets one state, checked in this order (Firstbeat's order):

1. **Active:** a workout, a step burst (more than 300 steps in 15 minutes, as `learnBaseline` uses today) or a calendar walk. The line pauses.
2. **Recovery:** heart rate at or below the person's usual for that hour and HRV above their usual.
3. **Stress:** heart rate above usual while still, and HRV below usual.
4. **Unknown:** too little data. Hatched.

The plotted level stays the heart-rate z-score against the hourly baseline (`Baseline.z`), so the existing maths carries over, but it is shown only for windows labelled stress or recovery, and its sign must agree with the HRV check. Peaks are local highs above 0.7 at least an hour apart, as `StressWeek.peaks` does today.

HRV: Series 12 and Ultra 4 record HRV about every 5 minutes, which is fine enough. "Usual" HRV is the mean per hour of day over 28 days, like heart rate.

## Approaches considered

| Approach | Trade-off | Picked |
|---|---|---|
| A. New `StressTimeline` model in `BurnoutCore` + a new SwiftUI `Canvas` view on the home screen | Testable model, view reused by Trends later; most new code | **Yes** |
| B. Extend `TrendsView` / `StressWeek` and embed it on home | Less code, but `StressWeek` is locked to 08:00–18:00 day windows and a day/week toggle | No |
| C. Swift Charts with a scrollable domain | Built-in scroll, but no pinch zoom between 1 and 7 days and no filament style | No |

## Parts

- `Core/Sources/BurnoutCore/StressTimeline.swift` (new): from heart rate, HRV, steps, workouts, meetings and the baseline, build 5-minute windows `{start, state, level}` plus peaks. Pure functions, unit-tested with `swift test`.
- `SampleData.swift`: write HRV every 5 minutes while awake (lower in stressful meetings, higher after walks), so the sample data shows all four states.
- `HealthStore` / `AppModel`: read HRV and workouts for the 28-day history; publish the timeline.
- `App/Views/HomeTimelineView.swift` (new): the graph as a SwiftUI `Canvas`, `DragGesture` to scroll, `MagnifyGesture` to zoom, clamped to 24–168 hours and to now; tiles and the most-stressful card below. VoiceOver reads the range, the peak count and the most stressful moment.
- `HomeView` (new) is the Doula tab. `TodayView` becomes `RelaxView` (the Relax tab). `InsightsView` becomes `ProfileView`'s tab, merging the current profile sheet and settings. `BurnoutApp` lists the three tabs.

## Decided

- Home screen, "Doula" at the top. Starts on the last 24 hours ending now.
- Axis labels above and below the graph so it uses the full width.
- No legend line under the graph; no balls on the centre line; no strips on top of meetings.
- Recovery tile shows time; Peaks shows a count.

## Calls made by Claude (correct if wrong)

- Recovery tile shows time, like Meetings and Active.
- The home screen has no buttons next to "Doula": the calendar choice and the profile both live in the Profile tab.
- Planning a relax moment still writes to the calendar when the person confirms it; only the calendar button and wording leave the Relax tab.

## Update 25 Dec: on top of Alexei's Apple Health work

Alexei's `main` (d6ae272) added real Apple Health, a weekly rhythm diagram, an improved usual-heart-rate baseline and meeting analysis. Tom decided:

- **Data:** use Alexei's Apple Health connection and data pull (`HealthReader`, `HealthHistory`, sample data kept separate). Workouts are added to it. All of it feeds our timeline.
- **Stress:** the timeline (the Garmin/Firstbeat-style rules above) is the one stress calculation. It uses Alexei's improved `learnBaseline` as "usual".
- **Gaps:** a real watch records heart rate every few minutes. A window without a reading takes the level of the readings around it when those are at most 15 minutes apart; only longer gaps are hatched as no data.
- **HRV:** a real Apple Watch records HRV far less often than every 5 minutes, so most windows fall back to heart rate alone. Accepted; to be checked on a device.
- **Check-ins:** "That meeting looked stressful. Was it?" comes from the timeline. A completed meeting is *sustained* when a peak falls inside it and stress lasts more than 15 minutes in a row, *repeated* when it has a stress window above 0.7 but not that, otherwise *none*. The heart-rate lift used for learning stays Alexei's. The laptop's live push demo is unchanged.
- **Removed:** the Trends tab, the weekly rhythm diagram, the Insights stress line chart and the 30-minute stress series. The home graph replaces them all.
- **No heart rate:** when Apple Health isn't connected, the home screen shows "Connect Apple Health" (with the sample data option). When it is connected but has no heart rate, it shows "No heart rate readings in 4 weeks" with a link to Health settings.
- **Profile:** shows the Apple Health connection when connected (status, steps today, switch to sample data).

## Left to the builder

Colours from `Theme` plus the stress gradient in the mock-up; filament count and line widths; tick spacing per zoom level; how far back to load (28 days).

## Update 25 Dec (evening): peaks, bands, scale and who triggers stress

Graph (Tom decided):

- **Peak categories** under the graph, every peak in view listed under its own: *Most stressful* (1.645 or more above usual, the top 5% of a normal curve), *Stressful* (1.0–1.645, top 16%), *Might require attention* (the other peaks, 0.7–1.0). Each has its own red; an empty one says "None". Tapping a row or a peak selects it.
- **Bands** (option A of the canvas): three red tints above the centre line at those thresholds, and three teal tints below it at the mirrored ones (-0.7, -1.0, -1.645), darker further out.
- **Scale:** fixed for the whole 4-week history, so the graph never re-scales while scrolling. Top = the highest point in that history (no peak is cut); bottom = where recovery stays 99% of the time (lower dips sit on the edge). Never tighter than -1.2…1.8. Reason: heart rate falls much less below usual than it rises above it, so a symmetric ±3 scale left the bottom quarter empty.
- Tiles pulse their part of the graph once over 1.5 s. Above the graph: "Now →" (a button) when looking back, plain "Now" at the live edge; no label on the graph itself. "←" at the bottom left when there is older data.

Who triggers stress, people or the meeting (Tom's rules, confirmed):

- A completed meeting is **stressful** when a timeline peak falls inside it, unless the person answered its check-in "Not really".
- **A stressful meeting** gives +1 flag to the meeting (every occurrence of a recurring or similar meeting is one meeting) and +1 to each person in it (organizer and attendees, not the person themself or rooms).
- **A flagged person or meeting without a peak** counts a calm sighting; every 3 calm sightings remove 1 flag, down to 0. A new stressful sighting starts the calm count again.
- **A person is the trigger** at 3 or more flags that came from **at least 2 different meetings**. Without that condition everyone in one recurring meeting would reach 3 flags together with the meeting, and people could not be told from the meeting.
- **A meeting is the trigger** at 3 or more flags when none of its people is a trigger.
- **How strongly it lines up** is shown as "peaked in 4 of 5 meetings with them".
- This **replaces the people part** of Alexei's stressor learning: person factors no longer come from the heart-rate regression; the other factors (back-to-back, heavy days, topics, …) stay his. Domains stay too.
- Shown in Profile under "What stresses you", and on a peak's row ("with Jan · 2 flags").
