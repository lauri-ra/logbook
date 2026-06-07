//
//  EnumTests.swift
//  logbookTests
//
//  Phase 1: raw-value round trips and basic semantics for domain enums.
//

import Testing
@testable import logbook

struct EnumTests {

    @Test func disciplineRawValuesRoundTrip() {
        for value in Discipline.allCases {
            #expect(Discipline(rawValue: value.rawValue) == value)
        }
    }

    @Test func locationTypeRawValuesRoundTrip() {
        for value in LocationType.allCases {
            #expect(LocationType(rawValue: value.rawValue) == value)
        }
    }

    @Test func wallAngleIsOrderedShallowToSteep() {
        #expect(WallAngle.allCases == [.slab, .vertical, .overhang, .roof])
    }

    @Test func attemptResultRawValuesRoundTrip() {
        for value in AttemptResult.allCases {
            #expect(AttemptResult(rawValue: value.rawValue) == value)
        }
    }

    @Test func onlySentCountsAsSend() {
        #expect(AttemptResult.sent.isSend)
        #expect(!AttemptResult.hung.isSend)
        #expect(!AttemptResult.fell.isSend)
    }

    @Test func attemptStyleRawValuesRoundTrip() {
        for value in AttemptStyle.allCases {
            #expect(AttemptStyle(rawValue: value.rawValue) == value)
        }
    }

    @Test func ascentStyleCollapsesOnsightAndFlash() {
        // Onsight/flash are intentionally one bucket; only two derived styles exist.
        #expect(AscentStyle.allCases == [.flashOnsight, .redpoint])
        #expect(AscentStyle(rawValue: "flashOnsight") == .flashOnsight)
        #expect(AscentStyle(rawValue: "redpoint") == .redpoint)
    }
}
