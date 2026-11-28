# burnout-prevention
Burnout prevention

[Margin MVP build prompt](MVP_PROMPT.md) (superseded by the demo plan below)

## Demo plan: stress spike → reschedule (planning session, 28 Nov)

An iPhone app that spots a stress spike, links it to the kind of calendar event you were in, and protects the rest of your week: it moves, or nudges about, similar events and books downtime that actually works for you.

### What the judges see
1. **Today's calendar** has a "Client demo" happening now, plus two similar events later in the week (e.g. "Client demo – Acme" on Wednesday and "Product demo" on Thursday).
2. **On the laptop, click "Stress spike".** The app sees heart rate well above the person's baseline while they're barely moving, and checks what's on the calendar right now.
3. **The app links the spike to that event type** and finds the similar events later in the week. A **notification** arrives (the app is usually in the background):
   > Stress spike during "Client demo" (heart rate +32% above your normal). You have 2 more demos this week. Thursday is already packed: move "Product demo" to Mon 10:00?  [Move it] [Keep it]
4. **Tap "Move it"** and the event moves in the real iPhone calendar.

### Move or nudge
- **Movable** (you organised it, few attendees): suggest a free slot, usually the following week. It picks the event in the busiest day.
- **Hard to move** (many attendees, or someone else's invite): nudge instead. Block 15 min before it to prepare and 20 min after to recover. (EventKit can't properly move an event someone else owns.)

### Downtime that fits the person
- The app learns what lowers **this** person's stress: walking, a movie, the gym, and so on. After each downtime block it compares heart rate during and after against their normal level, and activities that bring it down move up the list.
- It puts real downtime events in empty gaps in the calendar, using the top activity (e.g. "Walk, Wed 15:30–15:50").
- In the demo, a laptop button loads a few weeks of history ("walks work, movies don't") so the judges can see a different person get a different suggestion.

### Data (decided: no watch input for the MVP)
- **No wearable data.** Heart rate is simulated. Spikes and calm-downs are triggered by hand from the laptop controller.
- **4 weeks of sample data:** a filled calendar of sample events (meetings, demos, downtime such as walks, gym, movies) with matching simulated heart rate history. That history is what the app learns from: which event types stress this person, and which downtime actually brings them back down.
- Sample events go in a separate **"Margin Demo" calendar** on the iPhone, so they show up in the real Calendar app and **Reset** can remove them cleanly.
- **Learning what recovery is for each person matters most.** It drives the downtime suggestions.
- No HealthKit means the whole app can run in the **Simulator** for development. Test notifications and the laptop connection on a real iPhone.
- Later: read real heart rate from Apple Health (Huawei Health sync is patchy, and HRV isn't needed). Heart rate above the person's own baseline while their step count is low is the stress signal.

### Out of scope for the MVP
- **Ask Margin** chat assistant.
- The rest of `MVP_PROMPT.md` (score from sleep, meetings and email; gauge-first Today screen). **This README is the current plan.**

### Laptop demo controller
- A small local server on the laptop with a control page. Buttons: **Set up demo week** (creates the 3 events), **Stress spike**, **Calm down**, **Load 4 weeks of sample data**, **Reset**.
- The phone and laptop are connected during the demo. Use the iPhone's **Personal Hotspot** with the laptop joined by Wi-Fi or USB, so the phone can always reach the laptop. The laptop's address is a field in the app.
- **Open issue, background:** iOS pauses background apps, so the app can't keep checking the laptop. Options:
  - **Laptop sends a real push notification.** Needs a paid Apple developer account and about 45 min of setup.
  - **Keep the app awake in the background.** A hackathon trick, about 10 min. Not allowed in the App Store, but fine for a demo.
