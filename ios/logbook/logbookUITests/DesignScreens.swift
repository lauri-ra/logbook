//
//  DesignScreens.swift
//  logbookUITests
//
//  Drives the main screens with seeded sample data and attaches screenshots, so
//  the styled, data-rich screens (grade pills, result colors, charts) can be
//  reviewed and regressions spotted. Run with the `-uiTestSeed` launch argument.
//

import XCTest

final class DesignScreens: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCaptureMainScreens() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestSeed"]
        app.launch()

        capture(app, "01-log")

        app.tabBars.buttons["Routes"].tap()
        XCTAssertTrue(app.navigationBars["Routes"].waitForExistence(timeout: 5))
        capture(app, "02-routes")

        app.cells.firstMatch.tap()
        capture(app, "03-route-detail")

        app.tabBars.buttons["Stats"].tap()
        XCTAssertTrue(app.navigationBars["Stats"].waitForExistence(timeout: 5))
        capture(app, "04-stats")
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
