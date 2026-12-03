# Validation and demo acceptance

Baseline: main commit `ff14215113e7328654734575d5b358d57bfb46d3`. Existing planning, GPS tracking, Watch workout, turn haptics, and rerouting were team work before this contribution.

## Automated checks

- SwiftPM tests cover route + position serialization, large-route size bounds and endpoints, legacy packets, clearing route data, freshness, haptic policy, and the finished state.
- GitHub Actions compiles both Xcode projects and their embedded Watch targets without signing.
- Simulator capture launches Hello World and Hello styles on iPhone and Watch. These screenshots demonstrate rendering only; they do not validate GPS, pairing, haptic feel, or background delivery.
- `plutil -lint` checks both Xcode project files. `git diff --check` checks whitespace.

The authoring Mac has no Xcode installation; local `swift test` also encounters a Command Line Tools manifest-linking error. Use CI results for simulator build and protocol test outcomes.

## Manual acceptance checklist (pending physical-device execution)

| Scenario | Expected behavior |
| --- | --- |
| Hello World, phone + Watch | Hello World visible; Hello styles opens and scrolls |
| Larger text and VoiceOver | Readable state labels; buttons and places usable without map gestures |
| Distance/time goal | Time conversion respects pace; loop returns to actual start; mismatch explained above 10% |
| University City / Center City | Camera switches area, real start preserved, pins selectable through list |
| Deny / revoke location | Guidance and Settings action shown; an active session pauses on denial |
| GPS unavailable / stale fix | Error guidance appears; start rejects a fix older than 15 seconds |
| Add / remove stops | List and map agree; visible removal works before start; no removal mid-walk |
| Route sync / reopen Watch | Overview and stops visible; cached state visibly ages; no old cue replay |
| Disconnect / reconnect | Non-live status shown; latest application context replaces older state |
| Keep / Undo from Watch | Matching proposal applied; old proposal IDs ignored; delivery failure displayed |
| Haptic choices | Off suppresses automatic cues; at-turn suppresses approach; previews available |
| Wrist down | Cues continue with Workout permission; test left/right recognizability in person |
| Pause / resume | Active time and trace exclude paused movement; no line bridges a GPS gap |
| Finish | Confirmation shown; GPS and Watch workout end; summary matches distance/time/trace |
| Network unavailable | Existing route remains visible; new directions fail with Retry |

Record device/OS, scenario, observed result, and date after executing checks. Sandy reports personal use and informal conversations with other runners; those are distinct from device acceptance testing of this PR. No measured experience improvements or completed paired-device runs are claimed.
