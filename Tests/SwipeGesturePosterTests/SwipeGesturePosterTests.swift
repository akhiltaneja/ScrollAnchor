import AppKit
import CoreGraphics
import SwipeGesturePoster
import Testing

struct SwipeGesturePosterTests {
    @Test func testMakeEventsReturnsBeganAndEndedForBack() throws {
        let events = SwipeGesturePoster.makeEvents(for: .back)
        try #require(events.count == 2)

        let began = events[0]
        let ended = events[1]

        #expect(began.type.rawValue == SwipeGestureFields.eventTypeRaw)
        #expect(ended.type.rawValue == SwipeGestureFields.eventTypeRaw)

        #expect(began.getIntegerValueField(SwipeGestureFields.subtype) == SwipeGestureFields.subtypeSwipe)
        #expect(began.getIntegerValueField(SwipeGestureFields.phase) == SwipeGestureFields.phaseBegan)
        #expect(ended.getIntegerValueField(SwipeGestureFields.phase) == SwipeGestureFields.phaseEnded)
        #expect(ended.getIntegerValueField(SwipeGestureFields.directionPrimary) == SwipeGestureFields.directionLeft)
        #expect(ended.getIntegerValueField(SwipeGestureFields.directionSecondary) == SwipeGestureFields.directionLeft)
        #expect(ended.getIntegerValueField(SwipeGestureFields.directionTertiary) == SwipeGestureFields.directionLeft)
    }

    @Test func testMakeEventsReturnsRightDirectionForForward() throws {
        let events = SwipeGesturePoster.makeEvents(for: .forward)
        try #require(events.count == 2)
        let ended = events[1]
        #expect(ended.getIntegerValueField(SwipeGestureFields.directionPrimary) == SwipeGestureFields.directionRight)
        #expect(ended.getIntegerValueField(SwipeGestureFields.directionSecondary) == SwipeGestureFields.directionRight)
        #expect(ended.getIntegerValueField(SwipeGestureFields.directionTertiary) == SwipeGestureFields.directionRight)
    }

    @Test func testMakeEventsDoesNotSpoofProcessIdentity() {
        // Dump-era values from the capture machine must never ship as a set.
        // UID 501 alone is a normal first-account id, so only reject the
        // dump PID and the exact dump triple.
        let dumpPID: Int64 = 4595
        let dumpUID: Int64 = 501
        let dumpGID: Int64 = 20
        let pidField = CGEventField(rawValue: 41)!
        let uidField = CGEventField(rawValue: 43)!
        let gidField = CGEventField(rawValue: 44)!

        for direction in [SwipeNavigationDirection.back, .forward] {
            let events = SwipeGesturePoster.makeEvents(for: direction)
            #expect(events.count == 2)
            for event in events {
                let pid = event.getIntegerValueField(pidField)
                let uid = event.getIntegerValueField(uidField)
                let gid = event.getIntegerValueField(gidField)
                #expect(pid != dumpPID)
                #expect(!(pid == dumpPID && uid == dumpUID && gid == dumpGID))
            }
        }
    }

    @Test func testMakeEventsConvertToNSEventSwipe() throws {
        let back = SwipeGesturePoster.makeEvents(for: .back)
        try #require(back.count == 2)
        let backBegan = try #require(NSEvent(cgEvent: back[0]))
        let backEnded = try #require(NSEvent(cgEvent: back[1]))
        #expect(backBegan.type == .swipe)
        #expect(backEnded.type == .swipe)
        #expect(backBegan.phase == .began)
        #expect(backEnded.phase == .ended)
        #expect(backEnded.deltaX > 0)

        let forward = SwipeGesturePoster.makeEvents(for: .forward)
        try #require(forward.count == 2)
        let forwardEnded = try #require(NSEvent(cgEvent: forward[1]))
        #expect(forwardEnded.type == .swipe)
        #expect(forwardEnded.phase == .ended)
        #expect(forwardEnded.deltaX < 0)
    }
}
