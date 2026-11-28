import Foundation
import Testing
@testable import BurnoutCore

struct MoveLogTests {
    @Test func firstMoveKeepsOriginal() {
        let original = DateInterval(start: at(0, 9, 0), end: at(0, 10, 0))
        var log = MoveLog()
        log.recordMove(eventID: "meeting", originalStart: original.start, originalEnd: original.end)
        #expect(log.restorePlan.moves == ["meeting": original])
        #expect(log.restorePlan.deletes.isEmpty)
    }

    @Test func secondMoveStillRestoresOriginal() throws {
        let original = DateInterval(start: at(0, 9, 0), end: at(0, 10, 0))
        var log = MoveLog()
        log.recordMove(eventID: "meeting", originalStart: original.start, originalEnd: original.end)
        log = try JSONDecoder().decode(MoveLog.self, from: JSONEncoder().encode(log))
        log.recordMove(eventID: "meeting", originalStart: at(1, 14, 0), originalEnd: at(1, 15, 0))
        #expect(log.restorePlan.moves == ["meeting": original])
    }

    @Test func createdEventsAreDeleted() {
        var log = MoveLog()
        log.recordCreated(eventID: "prep")
        log.recordCreated(eventID: "walk")
        log.recordMove(eventID: "prep", originalStart: at(0, 8, 45), originalEnd: at(0, 9, 0))
        log.recordCreated(eventID: "walk")
        #expect(log.restorePlan.deletes == ["prep", "walk"])
        #expect(log.restorePlan.moves.isEmpty)
    }
}
