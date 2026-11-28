# Burnout prevention: design

*28 Nov 2026 · hackathon, 5-hour build · iPhone app + laptop demo controller*

## Intent

People in meeting-heavy jobs burn out because the same kinds of events keep draining them and recovery never gets put in the calendar. The app spots a stress spike, works out which **type** of event caused it, and protects the rest of the week. It moves similar events if it can, nudges if it can't, and books downtime that is proven to work **for this person**. Learning each person's own recovery is the core idea: for some it's walking, for others a movie.

**Demo success:** in about 2 minutes the judges see a spike triggered from the laptop, a notification on the phone that names the event and proposes moving a similar event later in the week, one tap that moves it in the real calendar, and a downtime suggestion that differs between two people's profiles.

## Goals
- Spike → event type → similar upcoming events → **always try to move first**, delivered as a **notification** while the app is in the background. Prep + recovery blocks are only the fallback.
- Learn what *unusual* stress is for this person (no fixed threshold), and combine the numbers with the person's own confirmation ("that was very stressful"), so the app has both quantitative and qualitative evidence. The aim is to prevent those levels in future, not only detect them.
- Learn which event types stress the person and which downtime activities bring them back down, and show the evidence (sample counts).
- Put concrete downtime events, using the person's best activity, into empty gaps in the calendar.

## Non-goals (MVP)
- Real wearable data (Huawei Band). Health data is **sample data written into Apple Health** (see below), so the app reads it exactly as it would read a real watch's data.
- The Ask Margin chat assistant and everything else in `MVP_PROMPT.md` (score from sleep, meetings and email; gauge-first Today screen).
- App Store readiness, multiple users, accounts, a cloud backend.

## Anti-goals
- A demo that only works because the laptop scripted the answer (approach A). The phone must make the decision.
- Saving a calendar addition or edit before the user grants Calendar access and accepts the proposed details. For changes to invited events, ask the organiser.
- Presenting simulated data as real. The app labels it as sample data.

## Constraints
- 5 hours, 2 people (Tom, Alexei). Paid Apple developer account available.
- **The sample calendar already exists in a Gmail account's Google Calendar, covering more than a week.** The iPhone gets it by adding that Google account in iOS Settings, after which EventKit sees it like any other calendar. Confirmed additions and edits to the selected Google calendar sync through iOS.
- **Demo account:** `burnouttest53@gmail.com`. The password is shared within the team only and **never goes in the repo**.
- The phone and laptop are connected during the demo (iPhone Personal Hotspot). The laptop needs internet to reach Apple's push service, and the hotspot provides it.
- iOS suspends background apps, so delivery is a **visible push notification** from the laptop through APNs.

## Approaches considered
| | How | Trade-off |
|---|---|---|
| **A. Laptop writes the message** | The laptop composes the full alert text | Simplest and most reliable, but the phone does no thinking. Breaks if the calendar changes. **Fallback only.** |
| **B. Silent push wakes the app** | The app wakes, decides, and posts a local notification | The real-product design, but iOS may delay or drop silent pushes. Too risky on stage. |
| **C. Notification Service Extension** ✅ | A visible push with `mutable-content: 1`. The extension on the phone rewrites the alert using the app's calendar snapshot and learned history | Phone logic is real and iOS runs the extension reliably. About 1 h more than A. **Chosen.** |

**Fallback ladder:** if the extension fails at runtime, the laptop's generic text ("Stress spike detected, tap to see what to protect") still shows, and tapping it opens the app, which computes and shows the same proposal in-app. If the extension isn't working by **hour 3.5**, stop and rely on tap-to-open. Approach A is the last resort.

## Design

### Components
```
Laptop (Python)                         iPhone
┌──────────────────────┐   APNs push   ┌───────────────────────────────────────┐
│ Control page         │ ────────────▶ │ Notification Service Extension         │
│  Stress spike        │               │  reads App Group snapshot → Planner →  │
│  Calm down           │               │  rewrites alert + action buttons       │
│  Profile: walker /   │               └───────────────────────────────────────┘
│    movie person      │   /state      ┌───────────────────────────────────────┐
│ /register (token)    │ ◀───────────▶ │ App (SwiftUI)                          │
└──────────────────────┘  (foreground) │  EventKit ← Google demo calendar       │
                                       │  HealthKit (sample data) · learners ·  │
                                       │  Planner                              │
                                       │  writes snapshot · handles actions     │
                                       └───────────────────────────────────────┘
```

### Phone app
- **CalendarStore (EventKit, full access).** Reads the chosen demo calendar, defaulting to the demo Google account's calendar when available. For each event it keeps title, start, end, whether the user is the organiser, and attendee count. The calendar screen lets users choose the demo calendar, add events, and edit the title and times of events they organise. The editor shows the details and destination calendar before the user taps **Add** or **Save**.
- **Event similarity (title + description + people).** Each event gets a text profile: title, the calendar description (Google copies the invite body into it), organiser and attendee domains. Similarity uses on-device sentence embeddings (Apple `NaturalLanguage`, `NLEmbedding.sentenceEmbedding`) on title + description, plus a bonus for the same organiser or attendees. Events above a threshold join the same **event group**, so "Client demo – Acme" and "Pitch walkthrough for Globex" can match even with different titles. Groups are computed in the app and stored in the snapshot. The extension only looks them up, because it has too little memory to run embeddings. Downtime activities (walk, gym, yoga, movie, run...) are tagged by keyword.
- **Invite emails (stretch).** Reading the invite emails themselves needs Gmail sign-in (OAuth) and about 45+ min. Google already puts the invite text in the event description, so the MVP uses that. Reading Gmail directly is a stretch goal.
- **Simulated health data in Apple Health (HealthKit).** A **Load sample health data** step writes about 4 weeks of sample data into HealthKit, aligned with the demo calendar:
  - **Heart rate:** every few minutes, with a baseline of about 66 bpm and noise.
  - **Lifts from stress:** heart rate rises from the profile's hidden stress causes.
  - **Drops from recovery:** heart rate falls from the profile's recovery activities.
  - **HRV (SDNN):** a few readings a day, lower on stressful days.
  - **Resting heart rate:** daily.
  - **Blood oxygen (SpO₂):** periodic, mostly 95–99%.
  - **Sleep:** nightly stages, shorter and more broken after heavy days.
  - **Steps:** low during meetings, high during walks.

  Every sample carries metadata `{burnout_demo: true, profile}` so **Reset** deletes exactly the sample data and nothing else. The data shows up in the Health app, so a judge can open Health and see it. The app reads everything back through normal HealthKit queries, as a real product would. HealthKit works in the Simulator too, so the whole loop can be built there. During the live demo, a spike or calm-down from the laptop is also written into HealthKit by the app when it next runs (on a notification action or when opened). Health data is locked while the phone is locked, so the extension reads only the snapshot, never HealthKit.
- **How each signal is used.**
  - **Heart rate:** stress spikes and lift per factor.
  - **HRV:** a second stress signal; low HRV on a day strengthens the evidence.
  - **Sleep:** short or broken sleep lowers the next day's spike threshold, because the person is more vulnerable. Sleep after a downtime activity counts towards its recovery score.
  - **Resting heart rate + HRV trend over weeks:** a simple **burnout trend** on Today (rising resting heart rate, falling HRV, shrinking sleep).
  - **SpO₂:** shown for context only, not used in decisions.
- **Personal stress model (learned, not fixed).** From the history the app learns this person's normal range: baseline and spread of heart rate at rest, by time of day. "Unusual stress" = heart rate beyond their own usual range (starting at ≥ 2 standard deviations above their time-of-day baseline for ≥ 5 min while still), and the threshold adapts with their confirmations: a confirmed "very stressful" at a lower lift lowers their threshold, and repeated "not stressful" raises it. Live state comes from the laptop: a spike push, or `/state` while the app is open.
- **Never interrupt during the event.** The person may be presenting or in a meeting. When a spike happens during an event, the app only records it. The extension rewrites the push into a **passive** notification (no sound or banner, Notification Centre only): "Noted, I'll check in after Client demo."
- **Check-in after the event ends** (end time + 2 min, or when the spike calms if there's no event). One notification asks **"Client demo looked stressful. Was it?"** (Very / A bit / Not really), and the move proposal follows. The answer also feeds the threshold and the learners. In real use the app schedules this for the event's end. In the demo, the laptop's **End event** button sends it, so the judges don't wait.
- The sample history includes some past answers, so the demo starts with evidence.
- **Stress factors: anything can be the cause.** Every past event is described by its factors:
  - **Event group:** the similarity group.
  - **People:** organiser, each attendee, and their domain.
  - **Subject:** key topics from the title and description.
  - **Time:** time of day and weekday.
  - **Load:** duration, back-to-back (≤ 10 min gap before), and meeting minutes already that day.
  - **Format:** online or in person, if location or link is present.

  For each factor value, the app computes the average heart rate lift versus the personal baseline, the share confirmed stressful, and sample counts. A simple regularised regression over all factors together (about 100 events, fast on device) separates causes that overlap, e.g. Jan is in most demos. A factor is a **known stressor** with ≥ 3 samples and either an unusual lift or mostly "very stressful" confirmations.
- **Explanation names the real cause.** "It's not demos, it's meetings with Jan: +28% across 6 meetings, any topic. You called 5 of 6 very stressful." The planner's "similar upcoming events" are those sharing the **strongest factor(s)**, not just the same event type. If the strongest factor is load, e.g. back-to-back days, it proposes moving whatever makes that day back-to-back.
- **Demo profiles have hidden causes.** The sample-data generator bakes a cause into each profile (e.g. profile 1: a specific person; profile 2: back-to-back afternoons), and the app has to discover it.
- **Recovery learner.** For each downtime activity, the heart rate drop during the block and 60 min after, versus the hour before, with a sample count. Ranked best first, needing ≥ 3 samples. Wording describes an association, not a cause: "after walks your heart rate settled 18% faster (9 walks)".
- **Planner (shared source, used by both the app and the extension).** On a spike at time *t*:
  1. (Runs at the post-event check-in.) Current event = the calendar event covering *t*. If none, the most recent event that ended within 30 min.
  2. Similar events = upcoming events in the next 7 days that share the strongest stress factor(s) of the current event.
  3. **Always aim to move.** Pick the similar event on the busiest day (most booked minutes). Proposed slot = the first free gap of the same length next week, 09:00–17:00, avoiding days that already hold an event from this group.
     - **The user is the organiser:** the notification offers **Move it** (moves through EventKit), **Can't move this**, and **Keep it**.
     - **Someone else organises it:** the notification offers **Ask to move** (opens a pre-written email to the organiser proposing the new slot), **Can't move this**, and **Keep it**.
  4. **Fallback only:** if the user taps **Can't move this**, or ignores the notification (no response within a timeout: 30 min in real use, about 1 min in demo mode), the app sends a follow-up proposing a 15-min "Prep" block before and a 20-min "Recover" block after, where free.
  5. A stressor event that stays in the calendar gets a heads-up the evening before with that recovery plan.
  6. Downtime proposal: the top recovery activity in the next free gap of ≥ 30 min today or tomorrow.
- **Snapshot (App Group JSON).** Upcoming 14 days of events, the type table, the recovery ranking, the baseline and the active profile. Rewritten on launch, on `EKEventStoreChanged`, and on background refresh. The extension reads only this file and never touches EventKit.
- **Notification actions.** Category `MOVE_OWN` offers Move it / Can't move this / Keep it. Category `MOVE_ASK` offers Ask to move / Can't move this / Keep it. Category `FALLBACK` offers Add prep + recovery / Dismiss. A separate confirmation question asks: Very stressful / A bit / Not really. Unanswered move proposals are tracked so the fallback fires on timeout. The handlers run in the app (launched in the background) and write the change through EventKit, then post a short confirmation.
- **Screens (minimal).**
  - **Today:** current status (calm/spike) and the week ahead with flagged stressor events and proposed downtime.
  - **Insights:** which factors stress you (event type, people, subject, time, load), with heart rate lift and your own confirmations, and what helps you recover, with counts.
  - **Settings:** laptop address, calendar, profile and a "sample data" note.
  - Opening from a notification shows the proposal sheet.

### Laptop controller (Python)
- Small HTTP server with a one-page control panel. `POST /register {token}` stores the device token. `GET /state` returns `{stress: calm|spike, hr, profile, at}` for the app while it's open.
- **End event:** sends the post-event check-in push (the real app schedules it for the event's end time).
- **Stress spike:** sets the state and sends an APNs alert push (sandbox, token auth with a `.p8` key, HTTP/2) with `mutable-content: 1`, the generic fallback text, and `{kind: "spike", hr, at, profile}`.
- **Calm down:** sets the state and sends a push ("Back to normal").
- **Reset demo.** The app records the original title or times when it changes them, and tracks events it creates. The control page’s Reset restores those fields and removes app-created events so the demo can be rerun. Moving an organiser event with attendees may email them, so the sample attendees should be dummy addresses.
- **Load sample health data / Reset** (per profile): tells the app to write or delete the HealthKit sample data.
- **Profile switch (walker / movie person):** sets the state. Every push carries the profile, so the extension uses it even if the app is suspended.

## What's needed from the team
- The demo Google account added on the demo iPhone (Settings → Apps → Calendar → Calendar Accounts) and the calendar name.
- In the sample data (`burnouttest53@gmail.com`): one demo-type event at demo time plus two similar ones later in the week (one organised by the test account, one organised by someone else, ideally with a different title but a similar description), plus several weeks of past events and downtime blocks, with descriptions. **Use dummy attendee addresses.**
- An APNs auth key (`.p8`), Key ID, Team ID and the bundle ID registered with Push and App Groups.

## Left to the builder
- Exact thresholds: the similarity cut-off, the starting deviation and how fast it adapts (tune against the real sample calendar).
- Visual design. No direction has been agreed; keep it clean and simple.
- Python framework and the APNs client library.
- How the laptop address is entered (text field is fine).

## Build order (timeboxed)
1. Xcode project with app + extension + App Group. Planner, learners and the sample-data generator as plain Swift with unit tests against a fixture calendar (Simulator). **~1 h 15**
2. HealthKit sample-data write/read/reset, EventKit read of the Google calendar, the snapshot writer, and the Today and Insights screens. **~1 h**
3. Laptop server, APNs push, token registration. **~45 min**
4. Service Extension rewrite and the notification actions moving events. **~1 h.** Checkpoint at hour 3.5, falling back to tap-to-open.
5. Rehearse the demo on the real iPhone and reset the calendar between runs. **~45 min**
