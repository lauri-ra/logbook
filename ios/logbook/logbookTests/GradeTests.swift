//
//  GradeTests.swift
//  logbookTests
//
//  Phase 1: grade ordering, raw-value round trips, and discipline-specific
//  validation and comparison.
//

import Foundation
import Testing
@testable import logbook

struct GradeTests {

    // MARK: French ordering

    @Test func frenchGradesAreOrderedEasyToHard() {
        #expect(FrenchGrade.f3 < FrenchGrade.f5a)
        #expect(FrenchGrade.f5a < FrenchGrade.f5c)
        #expect(FrenchGrade.f6a < FrenchGrade.f6aPlus)
        #expect(FrenchGrade.f6aPlus < FrenchGrade.f6b)
        #expect(FrenchGrade.f7c < FrenchGrade.f8a)
        #expect(FrenchGrade.f9b < FrenchGrade.f9c)
    }

    @Test func frenchAllCasesAreStrictlyAscending() {
        let cases = FrenchGrade.allCases
        for (lower, higher) in zip(cases, cases.dropFirst()) {
            #expect(lower < higher)
        }
    }

    // MARK: Font ordering

    @Test func fontGradesAreOrderedEasyToHard() {
        #expect(FontGrade.f3 < FontGrade.f4)
        #expect(FontGrade.f4 < FontGrade.f4Plus)
        #expect(FontGrade.f4Plus < FontGrade.f5)
        #expect(FontGrade.f5Plus < FontGrade.f6a)
        #expect(FontGrade.f6cPlus < FontGrade.f7a)
        #expect(FontGrade.f8c < FontGrade.f9a)
    }

    @Test func fontAllCasesAreStrictlyAscending() {
        let cases = FontGrade.allCases
        for (lower, higher) in zip(cases, cases.dropFirst()) {
            #expect(lower < higher)
        }
    }

    // MARK: Raw-value round trips

    @Test func frenchRawValuesRoundTrip() {
        for grade in FrenchGrade.allCases {
            #expect(FrenchGrade(rawValue: grade.rawValue) == grade)
        }
        #expect(FrenchGrade(rawValue: "6a+") == .f6aPlus)
        #expect(FrenchGrade(rawValue: "5c") == .f5c)
    }

    @Test func fontRawValuesRoundTrip() {
        for grade in FontGrade.allCases {
            #expect(FontGrade(rawValue: grade.rawValue) == grade)
        }
        #expect(FontGrade(rawValue: "4+") == .f4Plus)
        #expect(FontGrade(rawValue: "6c") == .f6c)
    }

    // MARK: Discipline-specific validation

    @Test func sportValidatesFrenchGradesOnly() {
        #expect(Discipline.sport.isValidGrade("7a+"))
        #expect(Discipline.sport.isValidGrade("5c"))
        // "5+" and "4+" are Font-only — invalid for sport.
        #expect(!Discipline.sport.isValidGrade("5+"))
        #expect(!Discipline.sport.isValidGrade("4+"))
        #expect(!Discipline.sport.isValidGrade("V4"))
        #expect(!Discipline.sport.isValidGrade(""))
    }

    @Test func boulderValidatesFontGradesOnly() {
        #expect(Discipline.boulder.isValidGrade("7a+"))
        #expect(Discipline.boulder.isValidGrade("5+"))
        // "5c", "6a+" — 5c is French-only; 6a+ exists on both.
        #expect(!Discipline.boulder.isValidGrade("5c"))
        #expect(Discipline.boulder.isValidGrade("6a+"))
        #expect(!Discipline.boulder.isValidGrade("9b"))
    }

    // MARK: Discipline-specific comparison

    @Test func sportComparesFrenchGrades() {
        #expect(Discipline.sport.compareGrades("6a", "7a") == .orderedAscending)
        #expect(Discipline.sport.compareGrades("7a", "6a") == .orderedDescending)
        #expect(Discipline.sport.compareGrades("6a+", "6a+") == .orderedSame)
    }

    @Test func boulderComparesFontGrades() {
        #expect(Discipline.boulder.compareGrades("4", "4+") == .orderedAscending)
        #expect(Discipline.boulder.compareGrades("7c", "7b") == .orderedDescending)
        #expect(Discipline.boulder.compareGrades("8a", "8a") == .orderedSame)
    }

    @Test func compareReturnsNilForInvalidGrade() {
        #expect(Discipline.sport.compareGrades("6a", "5+") == nil)
        #expect(Discipline.boulder.compareGrades("5c", "6a") == nil)
        #expect(Discipline.sport.compareGrades("nonsense", "6a") == nil)
    }

    // MARK: Picker lists

    @Test func gradeOptionsMatchScaleAndOrder() {
        #expect(Discipline.sport.gradeOptions == FrenchGrade.allCases.map(\.rawValue))
        #expect(Discipline.boulder.gradeOptions == FontGrade.allCases.map(\.rawValue))
        #expect(Discipline.sport.gradeOptions.first == "3")
        #expect(Discipline.sport.gradeOptions.last == "9c")
        #expect(Discipline.boulder.gradeOptions.last == "9a")
    }
}
