# AGENTS.md

Plan: `docs/superpowers/plans/2026-11-28-burnout-prevention.md` · Spec: `docs/superpowers/specs/2026-11-28-burnout-prevention-design.md`

## Build
- One-time: `cp Config.example.xcconfig Config.xcconfig` and set `DEVELOPMENT_TEAM` (needed for device builds only).
- Generate project: `xcodegen generate` (never edit `Burnout.xcodeproj` by hand; it is not committed).
- Core logic tests (fast, on Mac): `cd Core && swift test`
- App build: `xcodebuild -scheme Burnout -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build`
- App tests: `xcodebuild test -scheme Burnout -destination 'platform=iOS Simulator,name=iPhone 18 Pro'`
- Laptop controller: `cd laptop && uv run uvicorn server:app --host 0.0.0.0 --port 8787`

## Secrets
Never commit `*.p8`, `Config.xcconfig`, `laptop/.env`, or the demo account password.
