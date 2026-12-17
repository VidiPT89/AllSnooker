import Foundation

/// Every text of the app, by key. `Catalogue` holds both languages.
enum L: String, CaseIterable {
    // General
    case play, resume, done, close, cancel, back, next, skip, again, share, continueMatch, newMatch, start, retry, on, off, you, player1, player2, rivalWord, or
    // Home
    case tagline, academy, challenges, daily, tournament, collection, records, settings, practice, twoPlayers, savedMatch, modesHint
    // Modes
    case eightBall, nineBall, tenBall, blackball, snooker, carom
    case eightBallSub, nineBallSub, tenBallSub, blackballSub, snookerSub, caromSub
    // Setup
    case prepare, rulesWord, cafeRules, portugueseRules, internationalRules, cafeRulesNote, portugueseRulesNote, internationalRulesNote, callShots, callShotsNote, pushOutRule, pushOutNote
    case format, bestOf, singleFrame, reds, redsCount, variant, caromFree, caromThree, caromFreeNote, caromThreeNote, target, pointsCount
    case opponent, versusRival, versusFriend, level, beginner, cafeLevel, champion, beginnerNote, cafeLevelNote, championNote, clothWord, tableWord, breakOff
    case tableCafe, tablePortuguese, tableInternational, tableBlackball, tableSnooker, tableCarom
    // Rivals
    case faisca, muralha, tabelas, mestre, faiscaNote, muralhaNote, tabelasNote, mestreNote
    // Rules cards
    case ruleEight1, ruleEight2, ruleEight3, ruleEight4, ruleEightIntl2, ruleEightIntl4, ruleEightPt2
    case ruleNine1, ruleNine2, ruleNine3, ruleNine4, ruleTen2, ruleTen3
    case ruleBlack1, ruleBlack2, ruleBlack3, ruleBlack4
    case ruleSnooker1, ruleSnooker2, ruleSnooker3, ruleSnooker4
    case ruleCarom1, ruleCarom2, ruleCarom3, gotIt
    // Match
    case yourTurn, turnOf, thinking, placeCue, placeHint, aimHint, pullHint, dragToAim, spin, power, fineAim, pause, breakRun, left, frame, frames, pointsWord
    case ballOnRed, ballOnColour, ballOnValue, freeBallOn, solids, stripes, redsGroup, yellows, openTable, blackNext, lowestBall, shotsLeft, pushOutButton, pushOutOn
    case foulsCount, callBall, callPocket, called, spinCentre, miscueRisk, undo, reset, addBall, practiceHint, confirm, tableState, replay, cueBallWord, ballWord, blackWord
    case yellow, green, brown, blue, pink, black, red, white
    // Notices
    case foulCuePotted, foulOffTable, foulNoContact, foulWrongBall, foulNoCushion, foulWeakBreak, foulWrongPot, foulPoints, foulWord
    case groupsTo, twoShots, freeShot, freeBall, missCalled, ballInHand, respottedBlack, threeFouls, warnTwoFouls, blackTooSoon, blackWrongPocket
    case decisionWeakBreak, decisionBlackOnBreak, decisionNotCalled, chooseBreakAgain, chooseRack, rivalRacks, weakBreakNotice, respottedTen
    case pushOutNotice, notAsCalled, onBlackNotice, greatShot
    // Decisions
    case decisionTitle, decisionPush, decisionFoul, decisionMiss, choosePlay, choosePassBack, chooseReplace, rivalPlays, rivalPassesBack, rivalReplaces
    // Pause
    case paused, saveAndLeave, restart, concede, concedeAsk, restartAsk, leave
    // Result
    case victory, defeat, frameWon, winsMatch, winsFrame, accuracy, bestRun, fouls, pots, shotsWord, nextFrame, home, newItem, bracket, rematch
    // Academy
    case academySub, lessonAim, lessonThin, lessonFollow, lessonDraw, lessonSide, lessonBank, lessonPosition, lessonSafety
    case lessonAimText, lessonThinText, lessonFollowText, lessonDrawText, lessonSideText, lessonBankText, lessonPositionText, lessonSafetyText
    case attempt, lessonDone, verdictSuccess, verdictNoContact, verdictMissed, verdictCuePotted, verdictShort, verdictLong, verdictAside
    case verdictNoCushion, verdictStillVisible, verdictWrongBall, showMe
    // Challenges and daily
    case challengesSub, challenge, oneBall, oneShot, shotsCount, oneDay, cleared, notCleared, locked, dailySub, streakDays, ballsLeft, ballsCount, dailyDone, shareText, dailyNotYet, best
    // Tournament
    case tournamentSub, chooseGame, round1, round2, round3, round4, cup, cupWon, cupLost, startTournament, playRound, abandon, newTournament
    // Collection
    case cues, cloths, ballSets, collectionNote, inUse, use
    case cueHouse, cueAsh, cueEmber, cueMidnight, cueOlive, cueIvory, cueCarbon, cueChampion
    case clothGreen, clothTournament, clothBordeaux, clothAnthracite, clothAmber, clothNight
    case setClassic, setVintage, setMarble, setPastel, setOnyx
    case reqFree, reqWins, reqWinsIn, reqPots, reqBreak, reqClearances, reqStars, reqChallenges, reqStreak, reqCups
    // Records
    case recordsSub, played, won, lost, bestBreak, bestSeries, clearances, totalPots, bestStreak, cupsWon, noRecords
    // Settings
    case language, appearance, dark, light, system, sound, effects, effectsVolume, ambience, ambienceVolume, haptics
    case aiming, aimLine, long, short, sensitivity, barSide, leftSide, rightSide, tableAndGame, clothSpeed, slow, normal, fast, replays, colourBlind, colourBlindNote
    case houseRules, houseNote, penalty, penaltyTwo, penaltyHand, blackPocket, blackCalled, blackOpposite, blackAny
    case data, erase, eraseNote, eraseAsk
    case about, version, website, privacy, intro
}

struct Copy: Equatable {
    var language: AppLanguage

    subscript(_ key: L) -> String {
        let pair = Catalogue.texts[key]
        return (language == .pt ? pair?.0 : pair?.1) ?? key.rawValue
    }

    func callAsFunction(_ key: L, _ values: CVarArg...) -> String {
        String(format: self[key], locale: language.locale, arguments: values)
    }

    func balls(_ n: Int) -> String { n == 1 ? self[.oneBall] : self(.ballsCount, n) }
    func shots(_ n: Int) -> String { n == 1 ? self[.oneShot] : self(.shotsCount, n) }
    func streak(_ n: Int) -> String { n == 1 ? self[.oneDay] : self(.streakDays, n) }
}

// MARK: - Names

extension Copy {
    func name(_ mode: GameMode) -> String {
        switch mode {
        case .eightBall: return self[.eightBall]
        case .nineBall: return self[.nineBall]
        case .tenBall: return self[.tenBall]
        case .blackball: return self[.blackball]
        case .snooker: return self[.snooker]
        case .carom: return self[.carom]
        }
    }

    func name(_ mode: GameMode, _ variant: CaromVariant) -> String {
        self[variant == .free ? .caromFree : .caromThree]
    }

    func subtitle(_ mode: GameMode) -> String {
        switch mode {
        case .eightBall: return self[.eightBallSub]
        case .nineBall: return self[.nineBallSub]
        case .tenBall: return self[.tenBallSub]
        case .blackball: return self[.blackballSub]
        case .snooker: return self[.snookerSub]
        case .carom: return self[.caromSub]
        }
    }

    func rules(_ config: MatchConfig) -> [String] {
        let keys: [L]
        switch config.mode {
        case .eightBall: keys = config.eightRules == .cafe ? [.ruleEight1, .ruleEight2, .ruleEight3, .ruleEight4]
            : [.ruleEight1, config.eightRules == .portuguese ? .ruleEightPt2 : .ruleEightIntl2, .ruleEight3, .ruleEightIntl4]
        case .tenBall: keys = [.ruleNine1, .ruleTen2, .ruleTen3, .ruleNine3, .ruleNine4]
        case .nineBall: keys = [.ruleNine1, .ruleNine2, .ruleNine3, .ruleNine4]
        case .blackball: keys = [.ruleBlack1, .ruleBlack2, .ruleBlack3, .ruleBlack4]
        case .snooker: keys = [.ruleSnooker1, .ruleSnooker2, .ruleSnooker3, .ruleSnooker4]
        case .carom: keys = [config.carom == .free ? .ruleCarom1 : .ruleCarom2, .ruleCarom3]
        }
        return keys.map { self[$0] }
    }

    func name(_ rival: RivalID) -> String {
        switch rival {
        case .faisca: return self[.faisca]
        case .muralha: return self[.muralha]
        case .tabelas: return self[.tabelas]
        case .mestre: return self[.mestre]
        }
    }

    func note(_ rival: RivalID) -> String {
        switch rival {
        case .faisca: return self[.faiscaNote]
        case .muralha: return self[.muralhaNote]
        case .tabelas: return self[.tabelasNote]
        case .mestre: return self[.mestreNote]
        }
    }

    func name(_ level: RivalLevel) -> String {
        switch level {
        case .beginner: return self[.beginner]
        case .cafe: return self[.cafeLevel]
        case .champion: return self[.champion]
        }
    }

    func note(_ level: RivalLevel) -> String {
        switch level {
        case .beginner: return self[.beginnerNote]
        case .cafe: return self[.cafeLevelNote]
        case .champion: return self[.championNote]
        }
    }

    func name(_ table: TableKind) -> String {
        switch table {
        case .cafe: return self[.tableCafe]
        case .portuguese: return self[.tablePortuguese]
        case .international: return self[.tableInternational]
        case .blackball: return self[.tableBlackball]
        case .snooker: return self[.tableSnooker]
        case .carom: return self[.tableCarom]
        }
    }

    func name(_ lesson: Lesson) -> String {
        switch lesson {
        case .aim: return self[.lessonAim]
        case .thin: return self[.lessonThin]
        case .follow: return self[.lessonFollow]
        case .draw: return self[.lessonDraw]
        case .side: return self[.lessonSide]
        case .bank: return self[.lessonBank]
        case .position: return self[.lessonPosition]
        case .safety: return self[.lessonSafety]
        }
    }

    func text(_ lesson: Lesson) -> String {
        switch lesson {
        case .aim: return self[.lessonAimText]
        case .thin: return self[.lessonThinText]
        case .follow: return self[.lessonFollowText]
        case .draw: return self[.lessonDrawText]
        case .side: return self[.lessonSideText]
        case .bank: return self[.lessonBankText]
        case .position: return self[.lessonPositionText]
        case .safety: return self[.lessonSafetyText]
        }
    }

    func verdict(_ v: DrillVerdict) -> String {
        switch v {
        case .success: return self[.verdictSuccess]
        case .noContact: return self[.verdictNoContact]
        case .missed: return self[.verdictMissed]
        case .cuePotted: return self[.verdictCuePotted]
        case .short: return self[.verdictShort]
        case .long: return self[.verdictLong]
        case .aside: return self[.verdictAside]
        case .noCushion: return self[.verdictNoCushion]
        case .stillVisible: return self[.verdictStillVisible]
        case .wrongBall: return self[.verdictWrongBall]
        }
    }

    func foul(_ kind: FoulKind) -> String {
        switch kind {
        case .cuePotted: return self[.foulCuePotted]
        case .offTable: return self[.foulOffTable]
        case .noContact: return self[.foulNoContact]
        case .wrongBall: return self[.foulWrongBall]
        case .noCushion: return self[.foulNoCushion]
        case .weakBreak: return self[.foulWeakBreak]
        case .wrongPot: return self[.foulWrongPot]
        }
    }

    func name(_ group: BallGroup, _ mode: GameMode) -> String {
        if mode == .blackball { return self[group == .low ? .redsGroup : .yellows] }
        return self[group == .low ? .solids : .stripes]
    }

    func colour(value: Int) -> String {
        switch value {
        case 1: return self[.red]
        case 2: return self[.yellow]
        case 3: return self[.green]
        case 4: return self[.brown]
        case 5: return self[.blue]
        case 6: return self[.pink]
        default: return self[.black]
        }
    }

    /// Name of a ball, for VoiceOver.
    func ball(_ id: Int, _ mode: GameMode) -> String {
        if id == 0 { return self[.cueBallWord] }
        switch mode {
        case .snooker: return colour(value: Snooker.value(id))
        case .blackball: return id == 8 ? self[.blackWord] : self[id < 8 ? .red : .yellow]
        case .carom: return self[id == 1 ? .yellow : .red]
        default: return self(.ballWord, id)
        }
    }

    func round(_ index: Int) -> String {
        switch index {
        case 0: return self[.round1]
        case 1: return self[.round2]
        case 2: return self[.round3]
        default: return self[.round4]
        }
    }

    func name(_ item: CueItem) -> String {
        switch item {
        case .house: return self[.cueHouse]
        case .ash: return self[.cueAsh]
        case .ember: return self[.cueEmber]
        case .midnight: return self[.cueMidnight]
        case .olive: return self[.cueOlive]
        case .ivory: return self[.cueIvory]
        case .carbon: return self[.cueCarbon]
        case .champion: return self[.cueChampion]
        }
    }

    func name(_ item: ClothItem) -> String {
        switch item {
        case .green: return self[.clothGreen]
        case .tournament: return self[.clothTournament]
        case .bordeaux: return self[.clothBordeaux]
        case .anthracite: return self[.clothAnthracite]
        case .amber: return self[.clothAmber]
        case .night: return self[.clothNight]
        }
    }

    func name(_ item: BallSetItem) -> String {
        switch item {
        case .classic: return self[.setClassic]
        case .vintage: return self[.setVintage]
        case .marble: return self[.setMarble]
        case .pastel: return self[.setPastel]
        case .onyx: return self[.setOnyx]
        }
    }

    func requirement(_ r: Requirement) -> String {
        switch r {
        case .free: return self[.reqFree]
        case .wins(let n): return self(.reqWins, n)
        case .winsIn(let mode, let n): return self(.reqWinsIn, n, name(mode))
        case .pots(let n): return self(.reqPots, n)
        case .snookerBreak(let n): return self(.reqBreak, n)
        case .clearances(let n): return self(.reqClearances, n)
        case .stars(let n): return self(.reqStars, n)
        case .challenges(let n): return self(.reqChallenges, n)
        case .streak(let n): return self(.reqStreak, n)
        case .cups(let n): return self(.reqCups, n)
        }
    }

    func date(_ key: Int) -> String {
        guard let date = Daily.date(key) else { return "" }
        let f = DateFormatter()
        f.locale = language.locale
        f.calendar = Calendar(identifier: .gregorian)
        f.setLocalizedDateFormatFromTemplate("dMMMMyyyy")
        return f.string(from: date)
    }
}
