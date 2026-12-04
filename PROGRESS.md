# Progress

Spec version implemented: see `SPEC_VERSION` (1.2.0).

| Step | Status | Notes |
|---|---|---|
| S1 | Done, awaiting owner confirmation | XcodeGen project, tokens, 23 icons, app icon, CI build, TestFlight upload workflow |
| S2–S8 | Not started | |

## S1 notes
- Project is generated from `project.yml` (XcodeGen); the `.xcodeproj` is not committed.
- `MyPlan/Tokens.swift` mirrors `design/tokens.json` (1.2.0). Icons are template images in `Assets.xcassets/Icons` (`AppIcon.house.image`, tinted at runtime).
- Home is a shell: title "My Plan" only.
- CI (`.github/workflows/build.yml`): simulator build on every push; the claude/** branch run commits `screenshots/01-home.png` (simulator, clock fixed to 09:42). Pushes to main and manual runs also archive and upload to TestFlight when these Secrets exist: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`. Without them the upload step is skipped.
- Screenshot is the empty shell, so there is nothing to compare against `design/screens/01-home.png` yet (S3).
- Build verified green on GitHub Actions (macos-26, simulator). The archive/upload step has not run yet (no Secrets); it is untested until the first upload.
