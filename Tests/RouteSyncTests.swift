import Foundation
import XCTest
@testable import RouteSyncCore

final class RouteSyncTests: XCTestCase {
    func testRouteAndLivePositionSurviveWireRoundTrip() throws {
        let points = [RoutePoint(latitude: 39.95, longitude: -75.19), RoutePoint(latitude: 39.96, longitude: -75.18)]
        let route = SyncedRoute(id: UUID(), meters: 1600, points: points,
                                stops: [RouteStop(name: "Penn Park", point: points[1])])
        let cue = TurnCue(turnID: "leg/turn", direction: .left, stage: .approaching)
        let state = WristState(mode: .walking, amount: "0.2", detail: "mi to spare", cue: cue, position: points[0])
        let packet = WristUpdate(date: Date(), cueDate: Date(), state: state, route: route)
        let decoded = try JSONDecoder().decode(WristUpdate.self, from: JSONEncoder().encode(packet))
        XCTAssertEqual(decoded.route, route)
        XCTAssertEqual(decoded.state, state)
    }

    func testLargeLoopRemainsBoundedAndKeepsStartAndFinish() throws {
        let points = (0..<10_000).map { RoutePoint(latitude: 39.95 + Double($0) / 1_000_000, longitude: -75.19) }
        let route = SyncedRoute(id: UUID(), meters: 5000, points: points, stops: [])
        XCTAssertEqual(route.points.count, 400)
        XCTAssertEqual(route.points.first, points.first)
        XCTAssertEqual(route.points.last, points.last)
        XCTAssertEqual(route.points.map(\.latitude), route.points.map(\.latitude).sorted())
        let packet = WristUpdate(date: Date(), cueDate: nil,
                                 state: WristState(mode: .ready, amount: "", detail: "loop"), route: route)
        XCTAssertLessThan(try JSONEncoder().encode(packet).count, 60_000)
    }

    func testLegacyStatusPacketStillDecodes() throws {
        let data = Data(#"{"date":0,"state":{"mode":"ready","band":"slack","amount":"","detail":"loop"}}"#.utf8)
        let update = try JSONDecoder().decode(WristUpdate.self, from: data)
        XCTAssertNil(update.route)
        XCTAssertNil(update.state.position)
        XCTAssertEqual(update.state.mode, .ready)
    }

    func testClearedRouteDoesNotResurrectCachedGeometry() throws {
        let packet = WristUpdate(date: Date(), cueDate: nil, state: WristState(mode: .ready, amount: "", detail: ""))
        let data = try JSONEncoder().encode(packet)
        XCTAssertNil(try JSONDecoder().decode(WristUpdate.self, from: data).route)
    }

    func testStaleAndFuturePacketsCannotBeFresh() {
        let now = Date(timeIntervalSince1970: 1000)
        let packet = WristUpdate(date: now, cueDate: nil, state: WristState(mode: .walking, amount: "", detail: ""))
        XCTAssertTrue(packet.isFresh(at: now.addingTimeInterval(20)))
        XCTAssertFalse(packet.isFresh(at: now.addingTimeInterval(31)))
        XCTAssertFalse(packet.isFresh(at: now.addingTimeInterval(-1)))
    }

    func testHapticPreferencesRespectBothCueStages() {
        XCTAssertTrue(HapticPreference.all.allows(.approaching))
        XCTAssertTrue(HapticPreference.all.allows(.immediate))
        XCTAssertFalse(HapticPreference.immediate.allows(.approaching))
        XCTAssertTrue(HapticPreference.immediate.allows(.immediate))
        XCTAssertFalse(HapticPreference.off.allows(.approaching))
        XCTAssertFalse(HapticPreference.off.allows(.immediate))
    }

    func testFinishedStateCanBeSentToEndWatchWorkout() throws {
        let state = WristState(mode: .finished, amount: "1.5 mi", detail: "15:00 · finished")
        XCTAssertEqual(try JSONDecoder().decode(WristState.self, from: JSONEncoder().encode(state)), state)
    }
}
