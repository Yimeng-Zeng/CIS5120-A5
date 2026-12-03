import Foundation

enum TurnDirection: String, Codable { case left, right }
enum CueStage: String, Codable { case approaching, immediate }

struct TurnCue: Equatable, Codable {
    let turnID: String
    let direction: TurnDirection
    let stage: CueStage
    var eventID: String { turnID + "/" + stage.rawValue }
}

struct WristState: Codable, Equatable {
    enum Mode: String, Codable { case ready, walking, paused, proposal, finished }
    enum Band: String, Codable { case slack, taut, stretching }
    var mode: Mode
    var band: Band = .slack
    var amount: String
    var detail: String
    var cue: TurnCue?
    var proposalID: UUID?
    var position: RoutePoint?
}

struct WristUpdate: Codable {
    let date: Date
    let cueDate: Date?
    let state: WristState
    var route: SyncedRoute? = nil

    func isFresh(at now: Date, within seconds: TimeInterval = 30) -> Bool {
        (0...seconds).contains(now.timeIntervalSince(date))
    }
}

enum StretchChoice: String { case undo, keep }
