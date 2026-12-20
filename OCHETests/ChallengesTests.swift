import XCTest
@testable import OCHE

/// Daily and weekly challenges: what is asked, progress and XP.
final class ChallengesTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ day: Int, month: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    private func match(_ darts: [Dart], mode: GameMode = .countUp, versus: Bool = false, won: Bool = false, daily: Bool = false, on day: Date) -> ChallengeMatch {
        let log = darts.enumerated().map { DartLogEntry(playerIndex: 0, turnIndex: $0.offset / 3, dart: $0.element) }
        return ChallengeMatch(date: day, mode: mode, versus: versus, won: won, isDaily: daily, seat: 0, log: log, mine: log)
    }

    func testTheSameDayAsksTheSameChallenges() {
        XCTAssertEqual(Challenges.daily(on: date(20), calendar: calendar), Challenges.daily(on: date(20), calendar: calendar))
        XCTAssertEqual(Challenges.weekly(on: date(20), calendar: calendar), Challenges.weekly(on: date(20), calendar: calendar))
    }

    func testADayHasADailyGameAndAQuestAloneAndAgainstAFriend() {
        let day = Challenges.daily(on: date(20), calendar: calendar)
        XCTAssertEqual(day.count, 3)
        XCTAssertTrue(day[0].featured)
        XCTAssertFalse(day[1].versus)
        XCTAssertTrue(day[2].versus)
    }

    func testChallengesChangeFromDayToDay() {
        let titles = (1...28).map { Challenges.daily(on: date($0), calendar: calendar).map(\.title) }
        XCTAssertGreaterThan(Set(titles.map { $0.joined(separator: "|") }).count, 10)
    }

    func testAWeekIsTheSameOnEveryDayOfIt() {
        // 14 to 20 December 2026 is Monday to Sunday.
        let monday = Challenges.weekly(on: date(14), calendar: calendar)
        XCTAssertEqual(monday, Challenges.weekly(on: date(20), calendar: calendar))
        XCTAssertNotEqual(monday.map(\.id), Challenges.weekly(on: date(21), calendar: calendar).map(\.id))
    }

    func testProgressCountsTreblesAndReachesTheTarget() {
        let challenge = Challenge(title: "T", detail: "", icon: "x", metric: .trebles, targets: [3], rewards: [10])
        let darts = [Dart(value: 20, multiplier: .triple), Dart(value: 19, multiplier: .triple), Dart(value: 5)]
        let half = challenge.progress(in: [match(darts, on: date(20))])
        XCTAssertEqual(half.value, 2)
        XCTAssertFalse(half.isDone)
        XCTAssertEqual(half.earned, 0)

        let more = darts + [Dart(value: 1, multiplier: .triple)]
        let done = challenge.progress(in: [match(more, on: date(20))])
        XCTAssertTrue(done.isDone)
        XCTAssertEqual(done.earned, 10)
    }

    func testVersusChallengesIgnoreGamesAlone() {
        let challenge = Challenge(title: "V", detail: "", icon: "x", metric: .matches, versus: true, targets: [1], rewards: [10])
        XCTAssertEqual(challenge.progress(in: [match([], versus: false, on: date(20))]).value, 0)
        XCTAssertEqual(challenge.progress(in: [match([], versus: true, on: date(20))]).value, 1)
    }

    func testWinsNeedAWin() {
        let challenge = Challenge(title: "W", detail: "", icon: "x", metric: .wins, versus: true, targets: [1], rewards: [10])
        XCTAssertEqual(challenge.progress(in: [match([], versus: true, won: false, on: date(20))]).value, 0)
        XCTAssertEqual(challenge.progress(in: [match([], versus: true, won: true, on: date(20))]).value, 1)
    }

    func testTheDailyGameOnlyCountsWhenPlayedFromTheDailyScreen() {
        let game = Challenges.daily(on: date(20), calendar: calendar)[0]
        let ordinary = match([], mode: game.mode ?? .countUp, on: date(20))
        let fromDaily = match([], mode: game.mode ?? .countUp, daily: true, on: date(20))
        XCTAssertEqual(game.progress(in: [ordinary]).value, 0)
        XCTAssertEqual(game.progress(in: [fromDaily]).value, 0)   // played, but scored nothing
        XCTAssertEqual(game.targets.count, 3)
    }

    func testMedalsAddUp() {
        let challenge = Challenge(title: "G", detail: "", icon: "x", metric: .bestScore, mode: .countUp,
                                  targets: [10, 20, 30], rewards: [15, 15, 20])
        let darts = [Dart(value: 20, multiplier: .triple)]   // 60 points
        let progress = challenge.progress(in: [match(darts, on: date(20))])
        XCTAssertEqual(progress.reached, 3)
        XCTAssertEqual(progress.earned, 50)
    }

    func testBestVisitIgnoresBustedVisits() {
        let challenge = Challenge(title: "B", detail: "", icon: "x", metric: .bestVisit, targets: [100], rewards: [10])
        var log = [Dart(value: 20, multiplier: .triple), Dart(value: 20, multiplier: .triple)].enumerated().map {
            DartLogEntry(playerIndex: 0, turnIndex: 0, dart: $0.element, isBust: $0.offset == 1)
        }
        log.append(DartLogEntry(playerIndex: 0, turnIndex: 1, dart: Dart(value: 20, multiplier: .triple)))
        let busted = ChallengeMatch(date: date(20), mode: .standard, versus: false, won: false, isDaily: false, seat: 0, log: log, mine: log)
        XCTAssertEqual(challenge.progress(in: [busted]).value, 60)
    }

    func testRanksFollowXP() {
        XCTAssertEqual(ChallengeRank.of(0).title, "Pub Player")
        XCTAssertEqual(ChallengeRank.of(100).title, "Regular")
        XCTAssertEqual(ChallengeRank.of(99).next, 100)
        XCTAssertNil(ChallengeRank.of(99_999).next)
        XCTAssertEqual(ChallengeRank.of(99_999).fraction(of: 99_999), 1)
    }
}
