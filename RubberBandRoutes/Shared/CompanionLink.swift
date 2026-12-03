import Combine
#if os(iOS)
import HealthKit
#endif
import Foundation
import OSLog
import WatchConnectivity

final class CompanionLink: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var update: WristUpdate?
    @Published private(set) var reachable = false
    @Published private(set) var connectionHint = "Connecting…"
    @Published private(set) var deliveryIssue: String?
    private let log = Logger(subsystem: "RubberBandRoutes", category: "Companion")
    #if os(iOS)
    var onChoice: ((UUID, StretchChoice) -> Void)?
    #endif

    override init() {
        super.init()
        #if os(watchOS)
        if let data = UserDefaults.standard.data(forKey: "lastWalkOverview") {
            update = try? JSONDecoder().decode(WristUpdate.self, from: data)
        }
        #endif
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    #if os(iOS)
    func publish(_ state: WristState) {
        guard state != update?.state else { return }
        let now = Date()
        let cueDate = state.cue == update?.state.cue ? update?.cueDate : (state.cue == nil ? nil : now)
        update = WristUpdate(date: now, cueDate: cueDate, state: state, route: update?.route)
        sendCurrent()
    }

    func publishRoute(_ route: SyncedRoute?) {
        guard route != update?.route else { return }
        let state = update?.state ?? WristState(mode: .ready, amount: "", detail: "Plan a loop on iPhone")
        update = WristUpdate(date: Date(), cueDate: update?.cueDate, state: state, route: route)
        sendCurrent()
    }

    func openWatchForWalk() {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
              WCSession.default.isWatchAppInstalled, HKHealthStore.isHealthDataAvailable() else { return }
        let config = HKWorkoutConfiguration()
        config.activityType = .walking
        config.locationType = .outdoor
        HKHealthStore().startWatchApp(with: config) { [log] _, error in
            if let error { log.debug("Could not open Watch automatically: \(error.localizedDescription)") }
        }
    }

    private func sendCurrent() {
        guard WCSession.isSupported(), let update, let data = try? JSONEncoder().encode(update) else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        let message = ["walk": data]
        do { try session.updateApplicationContext(message) }
        catch { log.error("Could not update Watch context: \(error.localizedDescription)") }
        if session.isReachable { session.sendMessage(message, replyHandler: nil, errorHandler: { [log] error in log.debug("Live update: \(error.localizedDescription)") }) }
    }

    func sessionWatchStateDidChange(_ session: WCSession) { refresh(session) }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #else
    func requestCurrentState() { refresh(WCSession.default) }

    func choose(_ choice: StretchChoice, for id: UUID) {
        let session = WCSession.default
        guard session.isReachable, update?.state.proposalID == id else {
            deliveryIssue = "Open the iPhone app to confirm this change."
            return
        }
        deliveryIssue = nil
        session.sendMessage(["choice": choice.rawValue, "proposal": id.uuidString], replyHandler: nil) { [weak self] error in
            self?.log.error("Stretch decision delivery: \(error.localizedDescription)")
            DispatchQueue.main.async { self?.deliveryIssue = "Change not delivered. Try again on iPhone." }
            self?.refresh(session)
        }
    }

    private func receive(_ message: [String: Any]) {
        guard let data = message["walk"] as? Data, let incoming = try? JSONDecoder().decode(WristUpdate.self, from: data),
              update.map({ incoming.date > $0.date }) ?? true else { return }
        update = incoming
        UserDefaults.standard.set(data, forKey: "lastWalkOverview")
        deliveryIssue = nil
        log.info("Received iPhone state: \(incoming.state.mode.rawValue, privacy: .public)")
    }
    #endif

    private func refresh(_ session: WCSession) {
        DispatchQueue.main.async {
            self.reachable = session.isReachable
            #if os(iOS)
            if !session.isPaired { self.connectionHint = "Pair an Apple Watch to see your route on your wrist" }
            else if !session.isWatchAppInstalled { self.connectionHint = "Install Rubber Band Routes on your Watch" }
            else { self.connectionHint = session.isReachable ? "Watch available for live updates" : "Watch not live · latest route queued" }
            self.sendCurrent()
            #else
            self.connectionHint = session.isReachable ? "iPhone available" : "iPhone not live · showing last update"
            self.receive(session.receivedApplicationContext)
            if session.isReachable { session.sendMessage(["refresh": true], replyHandler: nil, errorHandler: { _ in }) }
            #endif
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if activationState == .activated { refresh(session) }
    }
    func sessionReachabilityDidChange(_ session: WCSession) { refresh(session) }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async {
            #if os(iOS)
            if message["refresh"] as? Bool == true, let current = self.update {
                self.update = WristUpdate(date: Date(), cueDate: current.cueDate, state: current.state, route: current.route)
            }
            if let raw = message["choice"] as? String, let choice = StretchChoice(rawValue: raw),
               let token = message["proposal"] as? String, let id = UUID(uuidString: token),
               self.update?.state.proposalID == id {
                self.onChoice?(id, choice)
            }
            self.sendCurrent()
            #else
            self.receive(message)
            #endif
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        #if os(watchOS)
        DispatchQueue.main.async { self.receive(applicationContext) }
        #endif
    }
}
