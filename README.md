# Doula · Burnout prevention

Doula is an iPhone wellness app. It looks for associations between calendar events, heart rate and personal check-ins. It suggests ways to rearrange the week and make time for recovery. Stress and recovery trends are estimates.

The [design](docs/superpowers/specs/2026-11-28-burnout-prevention-design.md) and [implementation plan](docs/superpowers/plans/2026-11-28-burnout-prevention.md) define the demo. [The earlier Margin prompt](MVP_PROMPT.md) is historical. Chat, email ingestion and clinical risk scoring are outside this demo.

## Connect Apple Health

Tap **Connect Apple Health** on Today or in **Profile → Settings**. Choose which types to share. Doula reads up to 28 days of heart rate, resting heart rate, heart rate variability (SDNN), sleep and steps, plus the latest blood oxygen measurement in that period. Calendar access is optional. Open Today or pull down to refresh after a device sync. This is not continuous monitoring.

The Apple Health source is read-only and excludes tagged demo samples. Doula processes readings on the iPhone, pauses laptop polling and keeps personal check-ins separate. An empty result can mean missing readings or limited access. Review permissions in the Health app. **Switch to sample data** in Settings returns to the demo without revoking iOS permissions. Only load samples on a dedicated test device because the demo writes to HealthKit.

### How meeting check-ins work

Doula compares readings taken during a completed meeting with the usual heart rate for each local hour. Apple Health comparisons need quiet readings from at least three different days for that hour. Each day counts equally. Within a minute, duplicate readings are removed and the median is used. Periods with more than 300 recorded steps in 15 minutes are excluded.

- Three readings at least two minutes apart must span at least half the meeting. A gap over 15 minutes, including either edge, rules out an automatic assessment.
- Each reading represents at most 2½ minutes on either side. Doula shows a heart-rate change and uses it for learning only when this covers at least 70% of the meeting.
- Three spaced readings above the threshold with no intervening low can prompt a check-in. Automatic stress moments also require the 70% coverage and a run with gaps of at most five minutes. Other check-ins count as stress moments only after a positive rating.

These are conservative rules tested with synthetic data. Cross-device accuracy is unverified. You can rate any past meeting even when the watch provided too little data for a comparison.

## Run the demo

1. Follow the [build instructions](AGENTS.md#build). Use a dedicated test calendar with dummy attendees. For Google Calendar, add the demo account in iOS Settings and enable calendar sync. Use a test iPhone or a simulator containing only synthetic data.
2. Prepare four weeks of past meetings and downtime. Include at least three examples of each activity to compare. Schedule a meeting during the demo and two similar meetings in the next seven days. Include one meeting organised by someone else. Leave free time the following week.
3. Open **Calendar** from Today, grant full access and select the demo calendar. Use **+** to add missing events. Review the destination, title and times before tapping **Add** or **Save**.
4. Tap **Load sample data** and grant the requested Health permissions on the test device. Doula writes tagged samples for the past 28 days, then reads them through HealthKit. An empty result leaves read access unknown. Changing the sample profile loads a new history.
5. Start the controller on a trusted network. Use a personal hotspot for the device rehearsal.

   ```sh
   uv run --directory laptop uvicorn server:app --host 0.0.0.0 --port 8787
   ```

   Open [the controller](http://localhost:8787) on the laptop. In **Profile → Settings**, enter the laptop address reachable from the phone. For Simulator on the same Mac, use `http://127.0.0.1:8787`. The HTTP controller is for a trusted demo network. It has no user authentication.

6. For background delivery, configure the APNs sandbox using [laptop/.env.example](laptop/.env.example) and a build signed with Push Notifications and App Groups. Keep credentials, device tokens and account passwords out of Git.

## Rehearsal

| Action | Expected result |
| --- | --- |
| **Stress spike** during a meeting | Today shows the simulated reading. With a current snapshot, the notification extension makes the alert passive. |
| **End event** in demo mode | The check-in uses the meeting and reading from the original spike, even after **Calm down**. If APNs is unavailable or rejects the request, the connected app opens the question once in the foreground. |
| **Very stressful** or **A bit** | Doula looks for meetings sharing a learned stress factor, starting with the busiest day. **Not really** records feedback and ends the flow. |
| **Move it** or **Ask to move** | An organiser can confirm a free slot on the selected calendar. For an invitation, Doula opens an email draft for the organiser. A move without a free slot cannot be applied. |
| **Can't move this** or no response | Doula offers 15 minutes of preparation and 20 minutes of recovery where free. The timeout is one minute in demo mode and 30 minutes otherwise. A timeout never changes the calendar. |
| **Keep it** | The timeout is cancelled. If still possible, Doula schedules a reminder for 19:00 on the previous evening. |
| **Walker** and **Movie lover** | Compare recovery rankings, sample counts and the proposed 30-minute break. The result depends on the test calendar and observed samples. |
| **Reset** | Doula restores tracked edits and removes its additions on the selected calendar. It clears tagged demo health samples, answers, ratings and pending reminders. Reopening the app leaves the cleared history empty. |

The controller's optional **Review calendar move** works from localhost. It asks the phone for a change that leaves a 20-minute break between close meetings. Review the calendar and both times before confirming. The phone rechecks the proposal and expires it after five minutes.

## How decisions work

- The phone learns a resting range for each hour. Sustained high readings while still count towards a spike. Short or interrupted sleep lowers the threshold. Check-ins adapt it. Lower daily heart rate variability can reinforce measured evidence. Blood oxygen provides context only.
- A ranking needs at least three observations. Recovery compares the hour before an activity with the activity and the following hour. Sleep adjusts the ranking by up to two percentage points. Favourites remain available for manual booking.
- The planner checks the next seven days and reads 21 days ahead to cover every possible destination through the following Friday. Existing downtime also blocks a move. Suggested moves keep a 15-minute margin. Automatic downtime proposals use 09:00–20:00 today or tomorrow.
- Outside demo mode, an in-meeting spike schedules the question for two minutes after the meeting. With no active or recent meeting, the question waits for the calm signal. A meeting that ended within 30 minutes can provide context. The extension uses the shared snapshot only. A missing, unreadable or stale snapshot leaves the generic push intact.
- HealthKit readings and learned scores stay on the phone. The controller generates simulated readings and receives the push token. A requested calendar review shares the relevant event details with the laptop. Use dummy contacts and events.

## Verification

Run the [test suites](AGENTS.md#verification) on a dedicated simulator. For the optional calendar tests, set `DEMO_TSV` to a synthetic export with an event at 14:20 UTC on 28 November 2026, relevant meetings the following week and four weeks of recovery history. The debug simulator launch argument `-simDemo <path>` uses a local fixture calendar and in-memory health data.

Rehearse APNs delivery, the background refresh scheduled by iOS and Google Calendar synchronisation on a signed device. Confirm an edited event in Google Calendar and repeat after Reset.
