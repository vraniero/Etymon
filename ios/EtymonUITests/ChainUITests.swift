import XCTest

/// Root Chain against the app: a move of yours, then the app's. Needs the backend
/// (`ETYMON_API`, default localhost:8000).
final class ChainUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testPlayAgainstTheApp() {
        let app = XCUIApplication()
        let server = ProcessInfo.processInfo.environment["ETYMON_API"] ?? "http://localhost:8000"
        app.launchArguments = ["-api", server, "-memoryStore", "-chainStart", "father"]
        app.launch()

        let card = app.buttons["homeGames"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        let chain = app.buttons["game-chain"]
        XCTAssertTrue(chain.waitForExistence(timeout: 5))
        attach(app, "games")
        chain.tap()
        XCTAssertTrue(app.buttons["chainStart"].waitForExistence(timeout: 5))
        attach(app, "chain-setup")
        app.buttons["chainStart"].tap()

        let field = app.textFields["chainWord"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["father"].exists)
        field.tap()
        field.typeText("padre")
        app.buttons["chainPlay"].tap()
        XCTAssertTrue(app.staticTexts["padre"].waitForExistence(timeout: 15), "the move is linked")

        // the app answers, and it's your turn again
        let yourTurn = NSPredicate(format: "label BEGINSWITH 'You, a word linked to'")
        let prompt = app.staticTexts.containing(yourTurn).firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 20))
        XCTAssertFalse(prompt.label.contains("padre"), "Etymon has played a word after padre")
        attach(app, "chain-after-app-move")

        // a word with no link to the last one is a miss
        field.tap()
        field.typeText("qwzxv")
        app.buttons["chainPlay"].tap()
        XCTAssertTrue(app.staticTexts["chainMessage"].waitForExistence(timeout: 15))
        attach(app, "chain-unknown-word")
    }

    /// A miss, then Etymon's move: the turn comes back to you (it once stayed on
    /// "Etymon is thinking…").
    func testTurnComesBackAfterAMiss() {
        let app = XCUIApplication()
        let server = ProcessInfo.processInfo.environment["ETYMON_API"] ?? "http://localhost:8000"
        app.launchArguments = ["-api", server, "-memoryStore", "-game", "chain", "-chainStart", "music",
                               "-gameLanguage", ""]
        app.launch()
        XCTAssertTrue(app.buttons["chainStart"].waitForExistence(timeout: 10))
        app.buttons["chainStart"].tap()
        let field = app.textFields["chainWord"]
        let yours = app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'You, a word linked to'")).firstMatch
        for word in ["muse", "amused", "table"] {
            XCTAssertTrue(field.waitForExistence(timeout: 20), "your turn before \(word)")
            field.tap()
            field.typeText(word)
            app.buttons["chainPlay"].tap()
            // Etymon plays, then it's yours again
            XCTAssertTrue(yours.waitForExistence(timeout: 25), "turn back after \(word)")
            attach(app, "after-\(word)")
        }
    }

    /// Impostor, Birthplace and Scavenger with two players passing the phone.
    func testGamesForTwo() {
        let app = XCUIApplication()
        let server = ProcessInfo.processInfo.environment["ETYMON_API"] ?? "http://localhost:8000"
        app.launchArguments = ["-api", server, "-memoryStore", "-game", "impostor"]
        app.launch()
        let ready = app.buttons["handOffReady"]
        func twoPlayers() {
            let more = app.steppers["players"].buttons.element(boundBy: 1)
            XCTAssertTrue(more.waitForExistence(timeout: 10))
            more.tap()
        }

        // Impostor: each picks in secret, then both picks show
        twoPlayers()
        app.buttons["impostorStart"].tap()
        for i in 0..<2 {
            XCTAssertTrue(ready.waitForExistence(timeout: 10), "hand off \(i)")
            ready.tap()
            let word = app.buttons["impostorWord\(i)"]
            XCTAssertTrue(word.waitForExistence(timeout: 30))
            word.tap()
        }
        XCTAssertTrue(app.buttons["impostorNext"].waitForExistence(timeout: 10))
        let picked = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Picked by'"))
        XCTAssertEqual(picked.count, 2, "both picks shown")
        attach(app, "impostor-two")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Birthplace: two pins, then both distances
        app.buttons["game-birthplace"].tap()
        twoPlayers()
        app.buttons["birthStart"].tap()
        for i in 0..<2 {
            XCTAssertTrue(ready.waitForExistence(timeout: 10), "hand off \(i)")
            ready.tap()
            XCTAssertTrue(app.staticTexts["birthWord"].waitForExistence(timeout: 30))
            app.maps.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.3 + 0.3 * Double(i), dy: 0.5)).tap()
            let guess = app.buttons["birthGuess"]
            expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: guess)
            waitForExpectations(timeout: 5)
            guess.tap()
        }
        XCTAssertTrue(app.buttons["birthNext"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Player 2: '")).firstMatch.exists)
        attach(app, "birthplace-two")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Scavenger: Player 2 claims a find
        app.buttons["game-scavenger"].tap()
        twoPlayers()
        app.buttons["scavengerStart"].tap()
        let claim = app.buttons["claim1"]
        XCTAssertTrue(claim.waitForExistence(timeout: 30))
        claim.tap()
        attach(app, "scavenger-two")
    }

    /// Six players passing one phone: the board shows them all.
    func testSixPlayers() {
        let app = XCUIApplication()
        let server = ProcessInfo.processInfo.environment["ETYMON_API"] ?? "http://localhost:8000"
        app.launchArguments = ["-api", server, "-memoryStore", "-game", "chain", "-chainStart", "night"]
        app.launch()
        let start = app.buttons["chainStart"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        app.buttons["Pass and play"].tap()
        let more = app.steppers["chainPlayers"].buttons.element(boundBy: 1)
        for _ in 0..<4 { more.tap() }
        attach(app, "chain-six-setup")
        start.tap()
        XCTAssertTrue(app.textFields["chainWord"].waitForExistence(timeout: 10))
        for name in ["Player 1", "Player 6"] {
            XCTAssertTrue(app.staticTexts[name].exists, name)
        }
        app.buttons["chainPass"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Player 2, a word'"))
            .firstMatch.waitForExistence(timeout: 5))
        attach(app, "chain-six-board")
    }

    /// The daily puzzle: five rounds, each answer with its family to share, then the result
    /// to share. (Today's record and streak are read from blank launch arguments, so each
    /// run starts the day afresh.)
    func testDailyPuzzle() {
        let app = XCUIApplication()
        let server = ProcessInfo.processInfo.environment["ETYMON_API"] ?? "http://localhost:8000"
        app.launchArguments = ["-api", server, "-memoryStore", "-gameLanguage", "en",
                               "-dailyRecord", "", "-dailyDaysFinished", ""]
        app.launch()

        XCTAssertTrue(app.buttons["homeGames"].waitForExistence(timeout: 5))
        app.buttons["homeGames"].tap()
        let daily = app.buttons["game-daily"]
        XCTAssertTrue(daily.waitForExistence(timeout: 5))
        attach(app, "games-with-daily")
        daily.tap()
        for round in 1...5 {
            let word = app.buttons["impostorWord\(round % 4)"]
            XCTAssertTrue(word.waitForExistence(timeout: 60), "round \(round)")
            word.tap()
            let next = app.buttons["impostorNext"]
            XCTAssertTrue(next.waitForExistence(timeout: 5))
            if round == 1 {
                XCTAssertTrue(app.buttons["shareCard"].waitForExistence(timeout: 5), "the family, to share")
                attach(app, "daily-answer")
            }
            expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: next)
            waitForExpectations(timeout: 60)
            next.tap()
        }
        XCTAssertTrue(app.staticTexts["dailyScore"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["dailyShare"].exists)
        attach(app, "daily-result")
        app.buttons["dailyShare"].tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 10)
                      || app.collectionViews.firstMatch.waitForExistence(timeout: 5), "the share sheet")
        attach(app, "daily-share-sheet")
    }

    /// Each of the other games makes a puzzle and takes an answer.
    func testOtherGames() {
        let app = XCUIApplication()
        let server = ProcessInfo.processInfo.environment["ETYMON_API"] ?? "http://localhost:8000"
        app.launchArguments = ["-api", server, "-memoryStore", "-game", "impostor"]
        app.launch()

        // Impostor: pick one, the answer shows
        XCTAssertTrue(app.buttons["impostorStart"].waitForExistence(timeout: 10))
        app.buttons["impostorStart"].tap()
        let first = app.buttons["impostorWord0"]
        XCTAssertTrue(first.waitForExistence(timeout: 30))
        attach(app, "impostor")
        first.tap()
        XCTAssertTrue(app.buttons["impostorNext"].waitForExistence(timeout: 5))
        attach(app, "impostor-answer")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Cousin Hunt: a root, a word from it
        app.buttons["game-hunt"].tap()
        app.buttons["huntStart"].tap()
        let go = app.buttons["huntGo"]
        XCTAssertTrue(go.waitForExistence(timeout: 30))
        attach(app, "hunt-root")
        go.tap()
        let field = app.textFields["huntWord"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("qwzxv\n")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'know'"))
            .firstMatch.waitForExistence(timeout: 15))
        attach(app, "hunt-playing")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Birthplace: tap the map, guess, the journey shows
        app.buttons["game-birthplace"].tap()
        app.buttons["birthStart"].tap()
        XCTAssertTrue(app.staticTexts["birthWord"].waitForExistence(timeout: 30))
        app.maps.firstMatch.tap()
        // the map takes a tap only once it can't be a double tap (zoom)
        let guess = app.buttons["birthGuess"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: guess)
        waitForExpectations(timeout: 5)
        guess.tap()
        XCTAssertTrue(app.buttons["birthNext"].waitForExistence(timeout: 5))
        attach(app, "birthplace")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Scavenger: an ancestor; a typed word is checked
        app.buttons["game-scavenger"].tap()
        app.buttons["scavengerStart"].tap()
        let word = app.textFields["scavengerWord"]
        XCTAssertTrue(word.waitForExistence(timeout: 30))
        word.tap()
        word.typeText("table\n")
        XCTAssertTrue(app.staticTexts["scavengerStatus"].waitForExistence(timeout: 15))
        attach(app, "scavenger")
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
