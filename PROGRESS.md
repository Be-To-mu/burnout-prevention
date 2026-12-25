## Apple Health verification

Device Hub timed out twice when opening the synthetic simulator. Source-switching tests use an in-memory HealthSource. HealthKit integration is tested separately on a synthetic-only simulator with XCTest accessibility controls for the permission sheet.

## Irregular meeting readings

The Simulator test host repeatedly timed out polling the demo laptop and registering for pushes. App tests now disable automatic laptop traffic and supply synthetic controller states directly. Live controller delivery remains a separate device check.
