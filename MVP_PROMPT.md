# Margin MVP build prompt

Build Margin, a five-hour native iPhone MVP in the burnout-prevention repo. Use Swift and SwiftUI. Follow `AGENTS.md` if it is present.

Build for Apple Watch owners in meeting-heavy jobs who want to spot unsustainable work patterns and protect time for recovery. Focus on the Today and Ask Margin screens.

## Today

Show a 0–100 Stress Score, its seven-day trend, and the signals that moved it. Calculate the score with a documented, deterministic rule that compares recent sleep, meeting load, and after-hours email activity against the user’s own baseline. Show which sources contributed. If there isn’t enough history, show “Learning your baseline.” Present the score as a personal wellness estimate.

Find one recovery pattern worth acting on. Compare sleep after weekdays with yoga, gym, or walks scheduled against weekdays with similar meeting loads. Show both sample counts and require at least three days per group. Describe what the data shows as an association. A scheduled event may not have happened.

## Ask Margin

Add a chat assistant that opens from the score. Support questions like “Why is my score higher?”, “What helped me recover last week?”, and “What should I protect tomorrow?” Ground answers in the same score breakdown, activity comparisons, and calendar availability as Today.

Use Apple Foundation Models for on-device free-text chat when available. Send the model only the summaries it needs. Give the Simulator and unsupported devices a clearly labeled guided mode with suggested questions and answers calculated from the same data.

Make one recommendation actionable. For example, “On similar workdays with yoga scheduled, you slept 35 minutes longer. You have a free slot tomorrow at 12:30.” Let the user review and confirm the event in the native Calendar editor. In Demo Mode, update the sample schedule.

## Five-hour scope

Build the complete Simulator demo first with four weeks of clearly labeled sample data. Then wire opt-in HealthKit sleep and EventKit calendar reads. Use sample email counts for the demo. A local import of aggregate counts and a break-timer Live Activity are stretch goals. Keep personal data on device.

Deliver a runnable Xcode project and a 60-second walkthrough showing score → explanation → recovery pattern → calendar action. Test the score and activity comparison with missing data. Record the build command in `AGENTS.md` and report what was verified on a physical iPhone.
