import XCTest

/// Drives the app like a user: reads a photo of a pharmacy sign and checks the network
/// drawn over it, opens a connection and a word, then the typed-words graph. Needs the
/// backend running at localhost:8000. Screenshots are attached to the test result, and
/// also written to $ETYMON_SHOTS if set (pass it as TEST_RUNNER_ETYMON_SHOTS to xcodebuild).
final class EtymonUITests: XCTestCase {
    let sign = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("sign.png").path

    override func setUp() {
        continueAfterFailure = false
    }

    func testNetworkOverPhoto() {
        let app = XCUIApplication()
        app.launchArguments = ["-source", "photo", "-photo", sign]
        launch(app)

        // shared roots float over the words: FARMACIA + Pharmacy -> pharmacia,
        // notte + night -> *nókʷts; same meaning: Aperta = Open
        let pharmacia = app.staticTexts["pharmacia"]
        XCTAssertTrue(pharmacia.waitForExistence(timeout: 30), "overlay did not appear")
        XCTAssertTrue(app.staticTexts["*nókʷts"].exists, "notte ↔ night should meet at PIE *nókʷts")
        XCTAssertTrue(app.staticTexts["= open"].exists, "Aperta and Open should be linked by meaning")
        shot("1-overlay-on-photo")

        // the overlay sits on the words in the picture: outlines inside the photo, in
        // reading order (FARMACIA headline above notte, notte above night)
        let photo = app.images["pickedPhoto"].frame
        let farmacia = app.descendants(matching: .any)["word-farmacia"].frame
        let notte = app.descendants(matching: .any)["word-notte"].frame
        let night = app.descendants(matching: .any)["word-night"].frame
        for word in [farmacia, notte, night] {
            XCTAssertTrue(photo.contains(CGPoint(x: word.midX, y: word.midY)),
                          "word outline \(word) is outside the photo \(photo)")
        }
        XCTAssertLessThan(farmacia.midY, notte.midY)
        XCTAssertLessThan(notte.midY, night.midY)

        // tap the ancestor bubble: both chains and the deeper line
        pharmacia.tap()
        XCTAssertTrue(app.navigationBars["Connection"].waitForExistence(timeout: 5))
        shot("2-connection-detail")
        dismissSheet(app)

        // tap a word on the picture: its own lineage
        app.descendants(matching: .any)["word-notte"].tap()
        XCTAssertTrue(app.staticTexts["nox"].waitForExistence(timeout: 10))
        shot("3-word-detail")
        dismissSheet(app)

        // the same network as a graph
        app.descendants(matching: .any)["showGraph"].tap()
        XCTAssertTrue(app.navigationBars["Network"].waitForExistence(timeout: 5))
        shot("4-graph-sheet")
    }

    /// invitato is a form of invitare: one "same word" card, and a grey arc in the Tree.
    func testFormsOfOneWord() {
        let app = XCUIApplication()
        app.launchArguments = ["-source", "type", "-text", "invitare invitato padre paternal"]
        launch(app)
        let display = app.descendants(matching: .any)["typeDisplay"]
        XCTAssertTrue(display.waitForExistence(timeout: 15))
        display.buttons["Story"].tap()
        let card = app.buttons.matching(identifier: "formCard")
            .containing(NSPredicate(format: "label CONTAINS 'invitato is a form of invitare'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        shot("6-forms-story")
        display.buttons["Tree"].tap()
        XCTAssertTrue(app.staticTexts["same word"].waitForExistence(timeout: 5))
        shot("6-forms-tree")
        display.buttons["Story"].tap()
    }

    func testTypedWords() {
        let app = XCUIApplication()
        app.launchArguments = ["-source", "type", "-demo"]
        launch(app)

        // the results lead with plain sentences: padre and paternalistic meet at Latin pater
        let display = app.descendants(matching: .any)["typeDisplay"]
        XCTAssertTrue(display.waitForExistence(timeout: 15))
        display.buttons["Story"].tap()  // the choice is remembered from earlier runs
        let card = app.buttons.matching(identifier: "storyCard")
            .containing(NSPredicate(format: "label CONTAINS 'from Latin pater'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        XCTAssertTrue(app.descendants(matching: .any)["meaningCard"].firstMatch.exists,
                      "aperta = open: same meaning, different origins")
        XCTAssertTrue(app.descendants(matching: .any)["typedWords"].exists,
                      "once connected, the editor shrinks to the words")
        shot("5-typed-story")
        card.tap()
        XCTAssertTrue(app.navigationBars["Connection"].waitForExistence(timeout: 5))
        dismissSheet(app)
        XCTAssertTrue(app.navigationBars["Connection"].waitForNonExistence(timeout: 5))

        // the diagram is one tap away
        display.buttons["Tree"].tap()
        XCTAssertTrue(app.staticTexts["pater"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["nox"].exists)
        XCTAssertTrue(app.staticTexts["= open"].exists)
        shot("5-typed-graph")

        // the help screen explains the controls
        app.descendants(matching: .any)["help"].tap()
        XCTAssertTrue(app.navigationBars["How it works"].waitForExistence(timeout: 5))
        // more modes than fit: the list renders rows as they scroll into view
        let typeHelp = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'tap an example'")).firstMatch
        for _ in 0..<3 where !typeHelp.exists { app.swipeUp() }
        XCTAssertTrue(typeHelp.exists)
        shot("7-help")
        app.navigationBars["How it works"].buttons["Done"].tap()

        // roots and meanings, every step and the search depth: all under one button
        app.buttons["viewOptions"].tap()
        let picker = app.descendants(matching: .any)["layersPicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.buttons["Roots"].tap()
        XCTAssertTrue(app.staticTexts["pater"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["= open"].exists, "Roots view shows no meaning links")
        shot("8-roots-only")
        picker.buttons["Meanings"].tap()
        XCTAssertTrue(app.staticTexts["= open"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["pater"].exists, "Meanings view shows no ancestors")
        shot("9-meanings-only")
        picker.buttons["Both"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["searchDepthBar"].exists)
        app.switches["fullPaths"].tap()
        shot("10-view-options")
        app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.97)).tap()  // close the popover
        XCTAssertTrue(picker.waitForNonExistence(timeout: 5))
        sleep(1)
        shot("6-typed-full-paths")

        // Edit brings the editor back
        app.buttons["editWords"].tap()
        XCTAssertTrue(app.textViews.firstMatch.waitForExistence(timeout: 5))
        display.buttons["Story"].tap()  // back to the default
    }

    func testMapJourney() {
        let app = XCUIApplication()
        // the argument shows the map without changing the remembered Tree/Map choice
        app.launchArguments = ["-source", "type", "-demo", "-networkStyle", "map", "-typeShowsStory", "NO"]
        launch(app)
        let follow = app.descendants(matching: .any)["journeyMenu"].firstMatch
        XCTAssertTrue(follow.waitForExistence(timeout: 15))
        sleep(2)
        shot("13-map")

        // follow padre from Italy back to its Proto-Indo-European root
        follow.tap()
        app.buttons["padre"].firstMatch.tap()
        let card = app.buttons["journeyClose"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["The word you saw"].exists)
        sleep(2)
        shot("14-journey-leaf")
        let forward = app.buttons["journeyForward"]
        forward.tap()
        XCTAssertTrue(app.staticTexts["patre"].waitForExistence(timeout: 5))
        forward.tap()
        XCTAssertTrue(app.staticTexts["pater"].waitForExistence(timeout: 5))
        sleep(2)
        shot("15-journey-latin")
        while forward.isEnabled { forward.tap() }
        XCTAssertTrue(app.staticTexts["Oldest known root"].waitForExistence(timeout: 5))
        sleep(2)
        shot("16-journey-root")
        app.buttons["journeyBack"].tap()
        XCTAssertFalse(app.staticTexts["Oldest known root"].exists)

        app.buttons["journeyClose"].tap()
        XCTAssertFalse(card.waitForExistence(timeout: 2))
        XCTAssertTrue(follow.exists)
    }

    func testExploreIn3D() {
        let app = XCUIApplication()
        app.launchArguments = ["-source", "type", "-demo", "-typeShowsStory", "NO"]  // the tree
        launch(app)
        XCTAssertTrue(app.staticTexts["pater"].waitForExistence(timeout: 15))

        app.descendants(matching: .any)["explore"].firstMatch.tap()
        let opened = app.buttons["closeExplore"].waitForExistence(timeout: 5)
        sleep(3)  // let the layout settle
        shot("10-explore-3d")
        XCTAssertTrue(opened, "Explore did not open")

        // jump to a word seen in the scene, then expand it
        app.buttons["jump-padre"].tap()
        XCTAssertTrue(app.staticTexts["exploreSelected"].waitForExistence(timeout: 5))
        sleep(1)
        shot("11-explore-selected")
        // padre comes from Old Italian patre, which comes from Latin pater
        app.buttons["jump-patre"].firstMatch.tap()
        XCTAssertTrue(app.buttons["jump-pater"].waitForExistence(timeout: 5))
        app.buttons["jump-pater"].firstMatch.tap()
        let expand = app.buttons["expandNode"]
        XCTAssertTrue(expand.waitForExistence(timeout: 5))
        expand.tap()
        XCTAssertTrue(app.buttons["jump-Pater"].waitForExistence(timeout: 10),
                      "expanding pater brings in its descendants (German Pater)")
        sleep(3)
        shot("12-explore-expanded")

        // the panel is a sheet: its lists scroll inside it, and its handle resizes it
        let handle = app.buttons["explorePanelHandle"]
        let list = app.scrollViews["explorePanelList"]
        XCTAssertTrue(handle.exists && list.exists)
        let peek = list.frame.height
        XCTAssertLessThan(peek, app.frame.height * 0.3, "the panel leaves most of the screen to the tree")
        let grip = handle.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        grip.press(forDuration: 0.05, thenDragTo: grip.withOffset(.init(dx: 0, dy: -300)))
        XCTAssertTrue(waitFor { list.frame.height > peek + 50 }, "dragging the handle up enlarges it")
        shot("13-explore-panel-expanded")
        let grip2 = handle.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        grip2.press(forDuration: 0.05, thenDragTo: grip2.withOffset(.init(dx: 0, dy: 600)))
        XCTAssertTrue(waitFor { !list.exists && !expand.exists }, "dragging it down collapses it")
        XCTAssertTrue(app.staticTexts["exploreSelected"].exists, "collapsed, the word stays visible")
        shot("14-explore-panel-collapsed")
        handle.tap()
        XCTAssertTrue(list.waitForExistence(timeout: 3), "tapping the handle opens it again")
        // and back: Collapse takes away what Expand brought in
        let collapse = app.buttons["collapseNode"]
        XCTAssertTrue(collapse.waitForExistence(timeout: 5))
        collapse.tap()
        XCTAssertTrue(app.buttons["jump-Pater"].waitForNonExistence(timeout: 5),
                      "collapsing pater takes its descendants away again")
        XCTAssertTrue(app.buttons["expandNode"].waitForExistence(timeout: 5))

        app.buttons["closeExplore"].tap()
        XCTAssertTrue(app.staticTexts["pater"].waitForExistence(timeout: 5))

        // Start over from inside Explore: the scene is cleared and Explore closes
        let reopen = app.descendants(matching: .any)["explore"].firstMatch
        XCTAssertTrue(reopen.waitForExistence(timeout: 5))
        reopen.tap()
        let clear = app.buttons["exploreStartOver"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5))
        clear.tap()
        let discard = app.buttons["Discard and start over"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.tap()
        XCTAssertTrue(app.buttons["closeExplore"].waitForNonExistence(timeout: 5), "Explore closes")
        XCTAssertTrue(app.staticTexts["pater"].waitForNonExistence(timeout: 5), "the scene is empty")
        XCTAssertFalse(app.buttons["startOver"].isEnabled)
    }

    private func waitFor(_ timeout: TimeInterval = 3, _ condition: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return condition()
    }

    /// Save the photo's scene, then lose the server: the saved scene, its overlay, a word's
    /// lineage and Explore all still work from what is on the device.
    /// Talk's bars: View options picks a speaker, the filter line says so, ✕ clears it;
    /// the conversation menu holds Save and Start over; a tap on empty space hides the bars.
    func testTalkControls() {
        let app = XCUIApplication()
        app.launchArguments = ["-source", "talk", "-talkdemo", "-talkView", "Explore",
                               "-exploreScope", "whole", "-treeMiddleSteps", "-1"]
        launch(app)
        XCTAssertTrue(app.buttons["listen"].waitForExistence(timeout: 10), "the mic sits in the dock")
        XCTAssertTrue(app.descendants(matching: .any)["talkStatus"].exists, "the status line under it")
        XCTAssertTrue(app.descendants(matching: .any)["caption"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["talkFilters"].exists, "nothing filtered: no filter line")

        app.buttons["talkOptions"].tap()
        let speaker = app.buttons["speaker-1"]
        XCTAssertTrue(app.navigationBars["View options"].waitForExistence(timeout: 5))
        for _ in 0..<4 where !speaker.isHittable { app.collectionViews.firstMatch.swipeUp() }
        XCTAssertTrue(speaker.waitForExistence(timeout: 5), "speakers are listed in View options")
        speaker.tap()
        shot("talk-options")
        app.buttons["Done"].tap()
        let filters = app.buttons["talkFilters"]
        XCTAssertTrue(filters.waitForExistence(timeout: 5))
        XCTAssertTrue(filters.label.contains("Speaker 1"), filters.label)
        shot("talk-filtered")
        app.buttons["clearTalkFilters"].tap()
        XCTAssertTrue(filters.waitForNonExistence(timeout: 5), "✕ shows everything again")

        app.buttons["talkMenu"].tap()
        XCTAssertTrue(app.buttons["Save to library…"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Start over…"].exists)
        app.buttons["Save to library…"].tap()  // the save sheet
        XCTAssertTrue(app.navigationBars.element.waitForExistence(timeout: 10))
    }

    func testSavedSceneWorksOffline() {
        let app = XCUIApplication()
        // a fresh in-memory store; no location prompt
        app.launchArguments = ["-source", "photo", "-photo", sign, "-memoryStore",
                               "-saveLocation", "NO"]
        launch(app)
        XCTAssertTrue(app.staticTexts["pharmacia"].waitForExistence(timeout: 30))

        app.buttons["saveScene"].tap()
        let object = app.textFields["saveObject"]
        XCTAssertTrue(object.waitForExistence(timeout: 5))
        object.tap()
        object.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 30) + "pharmacy sign")
        shot("5-save-scene")
        app.buttons["confirmSave"].tap()
        sleep(3)  // the words' lineages are fetched for offline use

        // the server goes away
        app.buttons["Settings"].tap()
        let server = app.textFields["Server"]
        XCTAssertTrue(server.waitForExistence(timeout: 5))
        server.tap()
        server.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 40) + "http://127.0.0.1:9")
        app.buttons["Done"].tap()

        app.buttons["library"].tap()
        let row = app.buttons["savedScene"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["pharmacy sign"].exists)
        shot("6-library")
        row.tap()

        // the picture with its network, as it was
        let picture = app.images["savedPicture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["pharmacia"].waitForExistence(timeout: 5))
        shot("7-saved-scene")
        // the main screen's photo, under the sheet, has its own word-notte: take the saved one
        let nottes = app.descendants(matching: .any).matching(identifier: "word-notte").allElementsBoundByIndex
        let notte = nottes.first { $0.isHittable }
        XCTAssertNotNil(notte)
        notte?.tap()
        let nox = app.staticTexts["nox"].waitForExistence(timeout: 10)
        shot("7b-saved-word")
        XCTAssertTrue(nox, "lineage should come from the device")
        dismissSheet(app)

        app.navigationBars.buttons.element(boundBy: 0).tap()  // back to the list
        app.buttons["exploreAll"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["explore3D"].waitForExistence(timeout: 10))
        sleep(2)
        shot("8-explore-all")
        app.buttons["closeExplore"].tap()
    }

    /// Word Web's scorecard: the saved words in numbers.
    func testScorecard() {
        let app = XCUIApplication()
        app.launchArguments = ["-source", "type", "-demo", "-memoryStore", "-saveLocation", "NO"]
        launch(app)
        let save = app.buttons["saveScene"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 30))
        sleep(3)  // the network arrives
        save.tap()
        let confirm = app.buttons["confirmSave"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        sleep(2)

        app.buttons["library"].tap()
        XCTAssertTrue(app.buttons["savedScene"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Scorecard"].tap()
        let hero = app.descendants(matching: .any)["scorecardHero"].firstMatch
        XCTAssertTrue(hero.waitForExistence(timeout: 5))
        XCTAssertFalse(hero.label.hasPrefix("YOUR WORD WEB HOLDS, 0"), hero.label)
        shot("9-scorecard")
        app.swipeUp()
        shot("9-scorecard-records")
        app.swipeUp()
        shot("9-scorecard-habits")
        XCTAssertTrue(app.buttons["shareScorecard"].waitForExistence(timeout: 5))
    }

    /// Every test starts on the local backend, whatever an earlier test set in Settings.
    private func launch(_ app: XCUIApplication) {
        app.launchArguments += ["-api", "http://localhost:8000"]
        app.launch()
    }

    private func dismissSheet(_ app: XCUIApplication) {
        // tap the dimmed area above the half-height sheet
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        sleep(1)
    }

    private func shot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["ETYMON_SHOTS"] {
            try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: dir)
                .appendingPathComponent("\(name).png"))
        }
    }
}
