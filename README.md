# Rubber Band Routes · CIS5120 A5

Plan a loop around a distance or time goal, reshape it with stops, and follow progress and turn cues on iPhone and Apple Watch.

## AI Usage

Swift implementation done using Codex with the GPT-6-Astra model on xhigh efforts.

## Open and run

Requires Xcode 16 or later with iOS 17+ and watchOS 10+ simulator runtimes. This repository includes two projects:

- `HelloWorld/HelloWorld.xcodeproj`: choose **HelloWorld** for the phone or **HelloWorld Watch** for the watch. The initial screen remains Hello World; **Hello styles** opens the shared style showcase.
- `RubberBandRoutes/RubberBandRoutes.xcodeproj`: choose **RubberBandRoutes** or **RubberBandRoutes Watch** for the functional prototype. Hello styles is also available from setup and from the Watch app.

For physical devices, select your own development team and compatible bundle identifiers for both companion targets. Do not commit personal signing changes. Allow location on iPhone and Workouts on Watch. Use a paired phone/watch for connectivity and haptic validation; independent simulators cannot establish those results.

Hello World references the same appearance helpers, style screen, and additional Inter fonts as the main project. Keep both folders together. Inter's license is bundled in the font directories.

## Demo flow

1. Choose Distance or Time, adjust pace, and tap **Throw the band**. Time goals convert to distance at the selected pace.
2. Allow location and wait for a fresh fix. The actual location is the start and finish.
3. Tap a named place, double-tap the map, drag a route segment, or browse the **places list** to add a stop. The list also changes the map view between University City and Center City; it does not relocate the start. Named pins are approximate outdoor demo locations.
4. Remove a pinned stop using its visible remove button. If the closest available loop differs from the goal by more than 10%, the planner explains the difference.
5. Start, then follow the recorded trace and remaining route. During a walk, adding a stop pauses the walk and offers **Keep / Undo** on either connected device.
6. On Watch, open **Route overview** to see the loop and the last phone position. **Haptic settings** offers approach + turn, at-turn only, and off, plus explicit left/right previews.
7. **Finish** asks for confirmation, stops tracking and the Watch workout, and displays distance, active time, pace, goal difference, and the GPS trace. The summary is session-only and is not saved after dismissal.

## What is implemented

| Milestone | Implementation |
| --- | --- |
| Hello World | Shared SwiftUI starter on phone and Watch; baseline existed before this PR |
| Hello styles | Shared typography, semantic colors, state labels, and interactive example card on both platforms |
| Loop creation | Existing MapKit walking planner; added feedback for routes outside the 10% target tolerance |
| Cross-device syncing | Existing status/cues plus a bounded loop overview, selected stops, and phone position; latest packet cached on Watch |
| Tracking | Existing GPS filtering, pause/resume, trace, and rerouting; added error recovery, fresh-start check, and finish summary |
| Haptic feedback | Existing autonomous cues; added persistent preferences and previews; expired cues removed from Watch display |
| Interactive map | Existing campus map; added Center City pins, area browsing, searchable places, visible removal, and help |

Slack means less than 20% above the goal; Taut means 20% to below 50%; Stretching means at least 50%. Labels and symbols supplement color. Fonts now scale with Dynamic Type; full large-text usability still needs device review.

## Sync behavior and limits

`CompanionLink` sends the latest state through WatchConnectivity application context and immediate messages when reachable. The route overview samples at most 400 points and 30 stops, preserving path endpoints. Navigation on the phone retains full-resolution geometry. This bounds message size, but the Watch map is an overview rather than independent navigation.

Watch progress and cues originate on iPhone. The Watch caches its last packet for reopening, labels a non-live connection and progress older than 30 seconds, hides turn arrows older than 12 seconds, and does not replay expired cues. Map tiles are not cached by this app. Keep the phone nearby for live guidance; autonomous here means cues play without a user tap, not standalone Watch GPS routing.

Protocol changes add route/position data and a `finished` state. Install matching phone and Watch versions for the demo. Existing packets without route/position still decode; an older app does not understand the new finished state.

## Validation

Run platform-independent protocol tests:

```sh
swift test
```

Build both simulator apps with their embedded companions:

```sh
xcodebuild -project HelloWorld/HelloWorld.xcodeproj -scheme HelloWorld -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project RubberBandRoutes/RubberBandRoutes.xcodeproj -scheme RubberBandRoutes -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

GitHub Actions runs protocol tests and simulator builds and captures Hello World/style screenshots. See `docs/VALIDATION.md` for the manual acceptance checklist and pending device work.

## Implementation references

- [Apple: transferring data with Watch Connectivity](https://developer.apple.com/documentation/watchconnectivity/transferring-data-with-watch-connectivity)
- [Apple: MapKit for SwiftUI](https://developer.apple.com/documentation/mapkit/mapkit-for-swiftui)
