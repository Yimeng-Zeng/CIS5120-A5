import Combine
import HealthKit
import WatchKit

/// Owns workout runtime and haptic delivery even while SwiftUI isn't rendering the face.
final class WatchWalk: NSObject, ObservableObject, HKWorkoutSessionDelegate {
    let link = CompanionLink()
    @Published var workoutIssue: String?
    private let health = HKHealthStore()
    private var workout: HKWorkoutSession?
    private var requesting = false
    private var attempted = false
    private var latest: WristUpdate?
    private var observed: AnyCancellable?
    private var played = Set<String>()

    override init() {
        super.init()
        observed = link.$update.compactMap { $0 }.sink { [weak self] in self?.apply($0) }
    }

    private func apply(_ update: WristUpdate) {
        latest = update
        if update.state.mode == .ready || update.state.mode == .finished {
            workout?.end()
            workout = nil
            attempted = false
            played.removeAll()
            return
        }
        if workout == nil, !requesting, !attempted, update.isFresh(at: Date()) {
            authorizeAndStart()
        }
        alignWorkout()
        guard let cue = update.state.cue, let cueDate = update.cueDate, (0...12).contains(Date().timeIntervalSince(cueDate)),
              preference.allows(cue.stage),
              workout?.state == .running || WKApplication.shared().applicationState == .active,
              played.insert(cue.eventID).inserted else { return }
        let type: WKHapticType = cue.direction == .left ? .click : .directionUp
        WKInterfaceDevice.current().play(type)
        if cue.stage == .immediate || update.state.band == .stretching {
            let delay = cue.direction == .left ? 0.32 : 0.85
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.latest?.state.cue == cue, self.preference.allows(cue.stage),
                      self.workout?.state == .running || WKApplication.shared().applicationState == .active else { return }
                WKInterfaceDevice.current().play(type)
            }
        }
    }

    private var preference: HapticPreference {
        HapticPreference(rawValue: UserDefaults.standard.string(forKey: HapticPreference.storageKey) ?? "all") ?? .all
    }

    func preview(_ direction: TurnDirection) {
        // Previews are explicit user actions and work even with autonomous cues off.
        WKInterfaceDevice.current().play(direction == .left ? .click : .directionUp)
    }

    private func authorizeAndStart() {
        attempted = true
        guard HKHealthStore.isHealthDataAvailable() else { return }
        requesting = true
        let type = HKObjectType.workoutType()
        health.requestAuthorization(toShare: [type], read: []) { [weak self] _, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.requesting = false
                guard let state = self.latest?.state, state.mode != .ready, state.mode != .finished else { return }
                guard self.health.authorizationStatus(for: type) == .sharingAuthorized else {
                    self.workoutIssue = "Allow Workouts in Health permissions for wrist-down turn cues."
                    return
                }
                do {
                    let config = HKWorkoutConfiguration()
                    config.activityType = .walking
                    config.locationType = .outdoor
                    let session = try HKWorkoutSession(healthStore: self.health, configuration: config)
                    self.workout = session
                    session.delegate = self
                    session.startActivity(with: Date())
                } catch { self.workoutIssue = error.localizedDescription }
            }
        }
    }

    private func alignWorkout() {
        guard let workout, let state = latest?.state else { return }
        if state.mode == .walking && workout.state == .paused { workout.resume() }
        if (state.mode == .paused || state.mode == .proposal) && workout.state == .running { workout.pause() }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                        from fromState: HKWorkoutSessionState, date: Date) {
        DispatchQueue.main.async {
            guard self.workout === workoutSession else { return }
            if toState == .ended { self.workout = nil } else { self.alignWorkout() }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            guard self.workout === workoutSession else { return }
            self.workoutIssue = error.localizedDescription
        }
    }
}

final class WatchDelegate: NSObject, WKApplicationDelegate {
    let walk = WatchWalk()
    func handle(_ configuration: HKWorkoutConfiguration) {
        // The iPhone asks watchOS to open the companion. Only its current walk state starts a workout.
        walk.link.requestCurrentState()
    }
}
