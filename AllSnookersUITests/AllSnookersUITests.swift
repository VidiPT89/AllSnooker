import XCTest

final class AllSnookersUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
    }

    override func tearDown() { XCUIDevice.shared.orientation = .portrait }

    private func launch(_ arguments: String...) {
        app.launchArguments = ["-uiTesting"] + arguments
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    @discardableResult
    private func wait(_ id: String, _ seconds: TimeInterval = 8, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let e = element(id)
        XCTAssertTrue(e.waitForExistence(timeout: seconds), "\(id) did not show", file: file, line: line)
        return e
    }

    private func reach(_ id: String) -> XCUIElement {
        let e = wait(id)
        for _ in 0..<8 where !e.isHittable { app.swipeUp(velocity: .slow) }
        return e
    }

    private func startMatchForTwo() {
        wait("home.friend").tap()
        reach("setup.start").tap()
        wait("rules.done").tap()
        wait("match.pause")
    }

    private func pull(_ share: CGFloat) {
        let bar = wait("power")
        let from = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        let to = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1 + 0.8 * share))
        from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    private func waitForChange(of e: XCUIElement, from old: String, _ seconds: TimeInterval = 25) {
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in (e.value as? String) != old }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: seconds), .completed, "the table did not change")
    }

    func testPresentationShowsTheCreditsAndLeaves() {
        launch("-showIntro")
        XCTAssertEqual(wait("credit.author").label, "Developed by David Arsénio Martins")
        XCTAssertEqual(element("credit.site").label, "https://ividi.dev/")
        XCTAssertEqual(element("credit.github").label, "https://github.com/VidiPT89/")
        let home = element("home.play")
        let shown = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in home.exists && home.isHittable }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [shown], timeout: 16), .completed)
        XCTAssertFalse(element("credit.author").exists)
    }

    func testSwipingToAnotherGame() {
        launch()
        wait("mode.eightBall").swipeLeft()
        Thread.sleep(forTimeInterval: 1)
        element("home.play").tap()
        wait("setup.start")
        XCTAssertEqual(app.navigationBars.firstMatch.identifier, "9-Ball")
    }

    func testStartPauseLeaveAndResume() {
        launch()
        startMatchForTwo()
        element("match.pause").tap()
        wait("pause.resume").tap()
        element("match.pause").tap()
        wait("pause.leave").tap()
        reach("home.resume").tap()
        wait("match.pause")
        XCTAssertFalse(element("rules.done").exists)
    }

    func testANewMatchAsksBeforeLosingTheSavedOne() {
        launch()
        startMatchForTwo()
        element("match.pause").tap()
        wait("pause.leave").tap()
        wait("home.resume")
        wait("home.friend").tap()
        reach("setup.start").tap()
        app.alerts.buttons["Cancel"].tap()
        XCTAssertFalse(element("match.pause").exists)
        reach("setup.start").tap()
        app.alerts.buttons["Start another"].tap()
        // The rules card only shows once per game.
        wait("match.pause")
    }

    func testARealShot() {
        launch()
        startMatchForTwo()
        let table = wait("table")
        let before = table.value as? String ?? ""
        XCTAssertFalse(before.isEmpty)
        table.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).press(forDuration: 0.05, thenDragTo: table.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.5)))
        pull(1)
        waitForChange(of: table, from: before)
    }

    func testLanguageAndAppearance() {
        launch()
        wait("home.settings").tap()
        wait("language.pt").tap()
        XCTAssertTrue(app.staticTexts["Definições"].waitForExistence(timeout: 4))
        wait("appearance.light").tap()
        XCTAssertTrue(element("appearance.light").isSelected)
        Thread.sleep(forTimeInterval: 1)
        let light = brightness()
        element("appearance.dark").tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertLessThan(brightness(), light - 0.3)
        element("language.en").tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 4))
        XCTAssertEqual(reach("credit.author").label, "Developed by David Arsénio Martins")
        XCTAssertTrue(app.links["credit.site"].exists || app.buttons["credit.site"].exists)
        element("settings.done").tap()
        wait("home.play")
    }

    func testNamesForTwoPlayers() {
        launch()
        wait("home.friend").tap()
        let field = wait("name.one")
        field.tap()
        field.typeText("Maria\n")
        reach("setup.start").tap()
        wait("rules.done").tap()
        wait("match.pause")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Maria'")).firstMatch.waitForExistence(timeout: 4))
    }

    func testEraseProgressAsksFirst() {
        launch()
        startMatchForTwo()
        element("match.pause").tap()
        wait("pause.leave").tap()
        wait("home.resume")
        element("home.settings").tap()
        reach("settings.erase").tap()
        app.alerts.buttons["Cancel"].tap()
        element("settings.done").tap()
        wait("home.resume")
        element("home.settings").tap()
        reach("settings.erase").tap()
        app.alerts.buttons["Erase progress"].tap()
        element("settings.done").tap()
        wait("home.play")
        XCTAssertTrue(element("home.resume").waitForNonExistence(timeout: 4))
    }

    func testCollectionAndRecordsOnAFreshInstall() {
        launch()
        reach("home.collection").tap()
        XCTAssertTrue(wait("cue.house").isSelected)
        app.navigationBars.buttons.firstMatch.tap()
        reach("home.records").tap()
        XCTAssertTrue(wait("record.totalPots").label.contains("0"))
    }

    func testAnAcademyLesson() {
        launch()
        reach("home.academy").tap()
        wait("lesson.aim").tap()
        wait("solo.title")
        pull(0.5)
        wait("verdict", 25)
        element("verdict.next").tap()
        XCTAssertTrue(wait("solo.title").label.contains("2"))
    }

    func testLandscape() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch()
        wait("home.play")
        startMatchForTwo()
        XCTAssertGreaterThan(app.frame.width, app.frame.height)
        for id in ["match.pause", "spin", "power", "fineWheel"] {
            let e = wait(id)
            XCTAssertTrue(e.isHittable, id)
            XCTAssertTrue(app.frame.contains(e.frame), id)
        }
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.lifetime = .keepAlways
        add(picture)
        let table = wait("table")
        let before = table.value as? String ?? ""
        pull(1)
        waitForChange(of: table, from: before)
    }

    /// Mean brightness of the screen, from 0 to 1.
    private func brightness() -> Double {
        guard let image = XCUIScreen.main.screenshot().image.cgImage,
              let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        guard let p = context.data?.assumingMemoryBound(to: UInt8.self) else { return 0 }
        return (Double(p[0]) + Double(p[1]) + Double(p[2])) / 765
    }
}
