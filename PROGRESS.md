# Progress

Spec version implemented: see `SPEC_VERSION` (1.2.0).

| Step | Status | Notes |
|---|---|---|
| S1 | Done, awaiting owner confirmation | XcodeGen project, tokens, 23 icons, app icon, CI build, TestFlight upload workflow |
| S2 | Done (dev branch) | SwiftData Tag/Event, default tags on first launch, Debug-only sample data |
| S3 | Done (dev branch) | Home: week strip, ring card, large/compact cards, empty state |
| S4–S8 | Not started | |

## S1 notes
- Project is generated from `project.yml` (XcodeGen); the `.xcodeproj` is not committed.
- `MyPlan/Tokens.swift` mirrors `design/tokens.json` (1.2.0). Icons are template images in `Assets.xcassets/Icons` (`AppIcon.house.image`, tinted at runtime).
- Home is a shell: title "My Plan" only.
- CI (`.github/workflows/build.yml`): simulator build on every push; the claude/** branch run commits `screenshots/01-home.png` (simulator, clock fixed to 09:42). Pushes to main and manual runs also archive and upload to TestFlight when these Secrets exist: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`. Without them the upload step is skipped.
- Screenshot is the empty shell, so there is nothing to compare against `design/screens/01-home.png` yet (S3).
- Build verified green on GitHub Actions (macos-26, simulator). The archive/upload step has not run yet (no Secrets); it is untested until the first upload.

## Segment 1 (S2 + S3) notes
- Build and unit tests pass on CI. `screenshots/01-home.png` (sample data, clock fixed 09:42) matches `design/screens/01-home.png` apart from: tag gradients follow tokens 1.2.0 (Dining is cyan to blue, not the blue in the PNG); compact-card icons are the filled `plus-cross` / `house` as design-spec says; status bar is the real simulator one.
- Sample data: Debug build + launch argument `-UseSampleData` only (in-memory store, fixed now). Not compiled into Release.
- Decisions where the spec is silent:
  - Ring card shows the event in progress (earliest start), else the next timed event today; all-day events never go in the ring. The ring event is not repeated in the list below.
  - NEXT ring fill = 1 - minutes/60 (empty when an hour or more away). Durations of 60+ min read like `in 2 h 15 min`.
  - Large card = first remaining event not yet finished today (all-day counts); on other days the first event of the day. Finished events stay below as compact cards, in time order.
  - An event shows on every day it overlaps (multi-day, past midnight). All-day events store start/end as dates and show `All day`.
  - Default tags are created once on first launch; deleted defaults do not come back.
  - Swiping the week strip moves the selected date by 7 days.
  - New event start = the next whole hour of the current time, on the selected day.
- Settings, month, and add/edit/delete buttons exist on Home but are wired in segments 2 and 3.
