# Margin MVP build prompt

Build Margin, a five-hour native iPhone MVP in the burnout-prevention repo. Use Swift and SwiftUI. Follow `AGENTS.md` if it is present.

Build for Apple Watch owners in meeting-heavy jobs who want to spot unsustainable work patterns and protect time for recovery. Focus on the Today and Ask Margin screens.

## Design direction

- Draw on Pasito’s friendly, prominent activity metric and Sanoa’s bold condensed typography and strong contrast. Give Margin its own identity with deep pine, warm cream, a restrained citrus accent, and an original layout and graphics. [Pasito](https://www.pasito.app/) · [Sanoa](https://www.sanoawraps.com/)
- Give the score the most space on Today. Put the trend and contributing signals in simple aligned rows, with one clear **Ask Margin** action near the score. Use the same typography and color roles in chat. Skip taglines, decorative badges, and stacks of interchangeable cards.

## Today

Make a large radial gauge the focal point. Place the 0–100 Stress Score at its center in bold, stable-width numerals. On the first Today appearance of each cold launch, sweep the arc from empty to the actual score as the number counts up in sync. Ease into the final value over about 800 ms. Start once the score is ready and play it once per launch. With Reduce Motion enabled, show the final value immediately. Expose the final score to VoiceOver as a single value and keep the text legible at larger Dynamic Type sizes.

Show the seven-day trend and the signals that moved the score. Calculate it with a documented, deterministic rule that compares recent sleep, meeting load, and after-hours email activity against the user’s own baseline. Show which sources contributed. If there isn’t enough history, show “Learning your baseline” with an unfilled gauge and no numeric value. Present the score as a personal wellness estimate.

Find one recovery pattern worth acting on. Compare sleep after weekdays with yoga, gym, or walks scheduled against weekdays with similar meeting loads. Show both sample counts and require at least three days per group. Describe what the data shows as an association. A scheduled event may not have happened.

## Ask Margin

Add a chat assistant that opens from the score. Support questions like “Why is my score higher?”, “What helped me recover last week?”, and “What should I protect tomorrow?” Ground answers in the same score breakdown, activity comparisons, and calendar availability as Today.

Use Apple Foundation Models for on-device free-text chat when available. Send the model only the summaries it needs. Give the Simulator and unsupported devices a clearly labeled guided mode with suggested questions and answers calculated from the same data.

Make one recommendation actionable. For example, “On similar workdays with yoga scheduled, you slept 35 minutes longer. You have a free slot tomorrow at 12:30.” Let the user review and confirm the event in the native Calendar editor. In Demo Mode, update the sample schedule.

## Five-hour scope

Build the complete Simulator demo first with four weeks of clearly labeled sample data. Then wire opt-in HealthKit sleep and EventKit calendar reads. Use sample email counts for the demo. A local import of aggregate counts and a break-timer Live Activity are stretch goals. Keep personal data on device.

Deliver a runnable Xcode project and a 60-second walkthrough showing the gauge reveal, score explanation, recovery pattern, and calendar action. In the Simulator, verify the gauge on cold launch, on return from chat, and with Reduce Motion enabled. Test the score and activity comparison with missing data. Record the build command in `AGENTS.md` and report what was verified on a physical iPhone.
