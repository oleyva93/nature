import Foundation
import SwiftData
import Testing
@testable import nature

struct DetectiveCaseTests {
    @Test func everythingLoads() {
        #expect(CaseLibrary.all.count == 1)
        #expect(CaseLibrary.cities.count == 8)
        #expect(CaseLibrary.suspects.count == 5)
        #expect(!CaseLibrary.photos.isEmpty)
    }

    @Test func idsAreUnique() {
        var groups = [CaseLibrary.all.map(\.id), CaseLibrary.cities.map(\.id), CaseLibrary.suspects.map(\.id), CaseLibrary.photos.map(\.id)]
        groups += CaseLibrary.cities.map { $0.places.map(\.id) } + CaseLibrary.all.map { $0.clues.map(\.id) }
        for ids in groups { #expect(Set(ids).count == ids.count) }
        // A clue repeated in several versions of a testimony must be the same clue.
        for detectiveCase in CaseLibrary.all {
            let all = detectiveCase.stops.flatMap(\.testimonies).flatMap(\.options).flatMap(\.clues)
            for clue in all {
                #expect(all.filter { $0.id == clue.id }.allSatisfy { $0.title == clue.title && $0.text == clue.text }, "\(clue.id)")
            }
        }
    }

    @Test func everyPhotoHasCredit() {
        for photo in CaseLibrary.cities.flatMap(\.places).compactMap(\.photo) { #expect(CaseLibrary.photo(photo) != nil, "\(photo)") }
    }

    /// Every place of a stop has a testimony, and the player can deduce both the next city and the thief.
    @Test func casesAreConsistent() throws {
        for detectiveCase in CaseLibrary.all {
            let culprit = try #require(CaseLibrary.suspect(detectiveCase.culprit))
            for (i, stop) in detectiveCase.stops.enumerated() {
                let city = try #require(CaseLibrary.city(stop.city))
                let places = stop.testimonies.map(\.place) + [stop.hideout].compactMap(\.self)
                // Every version of a testimony leads as far as the first one.
                for testimony in stop.testimonies {
                    for option in testimony.options {
                        #expect(!option.lines.isEmpty && (option.fact != nil) == (testimony.fact != nil), "\(testimony.place)")
                        #expect(option.clues.filter { $0.kind == .suspect }.map(\.id) == testimony.clues.filter { $0.kind == .suspect }.map(\.id))
                    }
                }
                #expect(places.sorted() == city.places.map(\.id).sorted(), "\(stop.city)")
                #expect(!stop.destinations.contains(stop.city))
                if let next = detectiveCase.nextCity(after: i) {
                    #expect(stop.hideout == nil)
                    #expect(stop.destinations.allSatisfy { CaseLibrary.city($0) != nil })
                    #expect(stop.destinations.contains(next))
                    #expect(stop.testimonies.flatMap(\.clues).contains { $0.kind == .destination && !$0.isLie })
                    #expect(stop.hint != nil)
                    #expect(stop.question.flatMap { QuestionBank.question($0) } != nil, "\(stop.city)")
                } else {
                    // The last stop hides the thief: there is nowhere else to go.
                    #expect(stop.hideout != nil)
                    #expect(stop.destinations.isEmpty)
                }
                // A lie can't be the only lead.
                for lie in stop.testimonies.flatMap(\.clues) where lie.isLie {
                    let others = stop.testimonies.filter { !$0.clues.contains { $0.id == lie.id } }.flatMap(\.clues)
                    #expect(others.filter { $0.kind == lie.kind && !$0.isLie }.count >= (lie.kind == .destination ? 2 : 0), "\(lie.id)")
                }
            }
            for lie in detectiveCase.clues where lie.isLie {
                if lie.kind == .suspect {
                    let trait = try #require(lie.trait)
                    #expect(culprit[trait] != lie.value, "\(lie.id)")
                    // Two true clues outvote it.
                    #expect(detectiveCase.clues.filter { !$0.isLie && $0.trait == trait }.count >= 2, "\(lie.id)")
                }
            }
            var traits: [nature.Trait: String] = [:]
            for clue in detectiveCase.clues where clue.kind == .suspect && !clue.isLie {
                let trait = try #require(clue.trait)
                #expect(culprit[trait] == clue.value, "\(clue.id)")
                traits[trait] = clue.value
            }
            #expect(CaseLibrary.suspects(matching: traits).map(\.id) == [culprit.id])
            // One clue alone must not solve the case.
            for (trait, value) in traits { #expect(CaseLibrary.suspects(matching: [trait: value]).count > 1) }
        }
    }

    /// Visits every place, flies to the right city, gets the warrant and finds the hideout last.
    /// Picks the same version in every varying testimony.
    static func allVersions(_ version: Int, of detectiveCase: DetectiveCase) -> [String: Int] {
        var versions: [String: Int] = [:]
        for (i, stop) in detectiveCase.stops.enumerated() {
            for testimony in stop.testimonies where testimony.versions != nil {
                versions[DetectiveCase.versionKey(stop: i, place: testimony.place)] = min(version, testimony.options.count - 1)
            }
        }
        return versions
    }

    @Test(arguments: 0..<3) func caseCanBeWonInTime(version: Int) throws {
        for detectiveCase in CaseLibrary.all {
            var progress = CaseProgress(detectiveCase, versions: Self.allVersions(version, of: detectiveCase))
            while !progress.isFinished {
                let city = try #require(CaseLibrary.city(progress.city))
                let hideout = detectiveCase.stops[progress.stop].hideout
                for place in city.places where place.id != hideout { _ = progress.visit(place.id, in: detectiveCase) }
                #expect(!progress.isOutOfTime(in: detectiveCase), "\(city.id)")
                if let hideout {
                    let culprit = try #require(CaseLibrary.suspect(detectiveCase.culprit))
                    _ = progress.search([culprit])
                    _ = progress.visit(hideout, in: detectiveCase)
                    break
                }
                let next = try #require(detectiveCase.nextCity(after: progress.stop).flatMap(CaseLibrary.city))
                #expect(progress.destinations(in: detectiveCase).contains(next.id))
                _ = progress.travel(to: next.id, hours: city.travelHours(to: next), in: detectiveCase)
            }
            #expect(progress.ending(in: detectiveCase) == .arrest)
            #expect(progress.timesSolved(in: detectiveCase) == 1)
            #expect(progress.clues.allSatisfy { detectiveCase.clue($0) != nil })
            #expect(progress.clues.contains { detectiveCase.clue($0)?.kind == .destination })
            // Room for at least one wrong trip and back.
            #expect(detectiveCase.deadline - progress.hour >= 16, "\(CaseClock.text(progress.hour))")
        }
    }
}

struct CaseProgressTests {
    private let detectiveCase = CaseLibrary.all[0]

    /// Plays the right route up to a stop, without visiting anything.
    private func played(upTo target: Int) -> CaseProgress {
        var progress = CaseProgress(detectiveCase)
        while progress.stop < target, let next = detectiveCase.nextCity(after: progress.stop) {
            _ = progress.travel(to: next, hours: 3, in: detectiveCase)
        }
        return progress
    }

    @Test func believingALieSendsTheDetectiveAstray() throws {
        var progress = played(upTo: 2)
        let lie = try #require(detectiveCase.clue("kukulkan-lie"))
        _ = progress.visit("market", in: detectiveCase)
        #expect(!progress.isExposed(lie, in: detectiveCase))
        _ = progress.travel(to: "chichen-itza", hours: 8, in: detectiveCase)
        #expect(!progress.isOnTrail(in: detectiveCase))
        #expect(progress.isExposed(lie, in: detectiveCase))
    }

    @Test func aLieAboutTheThiefShowsUpOnlyAtTheEnd() throws {
        var progress = played(upTo: 3)
        let lie = try #require(detectiveCase.clue("black-hair-lie"))
        _ = progress.visit("sun-pyramid", in: detectiveCase)
        _ = progress.travel(to: "tula", hours: 2, in: detectiveCase)
        #expect(!progress.isExposed(lie, in: detectiveCase))
        progress = played(upTo: 6)
        _ = progress.visit("chinampa", in: detectiveCase)
        #expect(progress.isExposed(lie, in: detectiveCase))
    }

    @Test func believingTheLieArrestsTheWrongSuspect() {
        var progress = played(upTo: 6)
        _ = progress.search(CaseLibrary.suspects(matching: [.hair: "Negro", .hobby: "Baile"]))
        #expect(progress.warrant == "rosa")
        _ = progress.visit("chinampa", in: detectiveCase)
        #expect(progress.ending(in: detectiveCase) == .wrongWarrant)
    }

    @Test func withoutWarrantTheThiefEscapes() {
        var progress = played(upTo: 6)
        #expect(progress.isAtHideoutCity(in: detectiveCase))
        #expect(progress.destinations(in: detectiveCase).isEmpty)
        _ = progress.visit("landing", in: detectiveCase)
        #expect(!progress.isFinished)
        let hour = progress.hour
        _ = progress.visit("chinampa", in: detectiveCase)
        #expect(progress.isFinished)
        #expect(progress.hour == hour)
        #expect(progress.ending(in: detectiveCase) == .noWarrant)
        // Time no longer runs out once the case is over.
        #expect(!progress.isOutOfTime(in: detectiveCase))
    }

    /// The first version ended in Oaxaca: those games go on from there.
    @Test func gamesSavedAtTheOldEndGoOn() throws {
        let json = #"{"hour":61,"city":"oaxaca","stop":2,"visited":[],"trail":["villahermosa","palenque","oaxaca"],"clues":["raft"],"warrant":"lupe","missedStops":[]}"#
        let progress = try JSONDecoder().decode(CaseProgress.self, from: Data(json.utf8))
        #expect(!progress.isFinished)
        #expect(progress.isOnTrail(in: detectiveCase))
        #expect(progress.testimony(at: "monte-alban", in: detectiveCase) != nil)
    }

    @Test func visitingTwiceCostsOnce() {
        var progress = CaseProgress(detectiveCase)
        _ = progress.visit("dock", in: detectiveCase)
        #expect(progress.hour == 11)
        #expect(progress.clues == ["raft", "red-hair"])
        _ = progress.visit("dock", in: detectiveCase)
        #expect(progress.hour == 11)
        #expect(progress.clues.count == 2)
    }

    @Test func wrongCityHasNoTrailAndAllowsGoingBack() {
        var progress = CaseProgress(detectiveCase)
        _ = progress.travel(to: "tula", hours: 8, in: detectiveCase)
        #expect(!progress.isOnTrail(in: detectiveCase))
        #expect(progress.testimony(at: "square", in: detectiveCase) == nil)
        #expect(progress.missedStops == [0])
        #expect(progress.destinations(in: detectiveCase).first == "villahermosa")
        #expect(!progress.destinations(in: detectiveCase).contains("tula"))
        _ = progress.travel(to: "villahermosa", hours: 8, in: detectiveCase)
        #expect(progress.isOnTrail(in: detectiveCase))
        _ = progress.travel(to: "palenque", hours: 3, in: detectiveCase)
        #expect(progress.stop == 1)
        #expect(progress.isOnTrail(in: detectiveCase))
    }

    @Test func nightMakesTheDetectiveSleep() {
        var progress = CaseProgress(detectiveCase)
        let firstNight = progress.travel(to: "tula", hours: 8, in: detectiveCase)
        let secondNight = progress.travel(to: "villahermosa", hours: 8, in: detectiveCase)
        #expect(!firstNight)
        #expect(secondNight)
        // 9 + 16 = 1 in the morning of Tuesday, plus 8 hours of sleep.
        #expect(CaseClock.text(progress.hour) == "Martes, 9 horas")
    }

    @Test func onlyOneSuspectGivesAWarrant() {
        var progress = CaseProgress(detectiveCase)
        _ = progress.search(CaseLibrary.suspects(matching: [.hobby: "Baile"]))
        #expect(progress.warrant == nil)
        _ = progress.search(CaseLibrary.suspects(matching: [.hobby: "Baile", .hair: "Rojizo"]))
        #expect(progress.warrant == detectiveCase.culprit)
        #expect(progress.hour == 11)
    }

    @Test func timeRunsOutOnSaturdayAfternoon() {
        var progress = CaseProgress(detectiveCase)
        _ = progress.travel(to: "tula", hours: 127, in: detectiveCase)
        #expect(CaseClock.text(progress.hour) == "Sábado, 16 horas")
        #expect(!progress.isOutOfTime(in: detectiveCase))
        _ = progress.search([])
        #expect(progress.isOutOfTime(in: detectiveCase))
    }

    @Test func travelTakesLongerWhenItIsFarther() throws {
        let villahermosa = try #require(CaseLibrary.city("villahermosa"))
        let palenque = try #require(CaseLibrary.city("palenque")), tula = try #require(CaseLibrary.city("tula"))
        #expect(villahermosa.travelHours(to: palenque) == 3)
        #expect(villahermosa.travelHours(to: tula) == 8)
    }

    @Test func progressSurvivesSaving() throws {
        var progress = CaseProgress(detectiveCase)
        _ = progress.visit("park", in: detectiveCase)
        _ = progress.travel(to: "tula", hours: 8, in: detectiveCase)
        let saved = try JSONEncoder().encode(progress)
        #expect(try JSONDecoder().decode(CaseProgress.self, from: saved) == progress)
    }

    /// Versions before the detective game only stored `LocalProgress`.
    @Test func olderDatabaseKeepsItsProgress() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "progress.store")
        let payload = Data("saved".utf8)
        do {
            let schema = Schema([LocalProgress.self])
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            old.mainContext.insert(LocalProgress(userID: "ana", payload: payload))
            try old.mainContext.save()
        }
        let schema = Schema([LocalProgress.self, CaseSave.self, FactMemory.self])
        let new = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        #expect(try new.mainContext.fetch(FetchDescriptor<LocalProgress>()).map(\.payload) == [payload])
        new.mainContext.insert(CaseSave(userID: "ana", caseID: "colossal-head", payload: Data()))
        try new.mainContext.save()
        #expect(try new.mainContext.fetchCount(FetchDescriptor<CaseSave>()) == 1)
    }
}

struct CaseMemoryTests {
    private let detectiveCase = CaseLibrary.all[0]
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func days(_ n: Double) -> Date { start.addingTimeInterval(n * 86_400) }

    @Test func rememberingMakesTheNextReviewLater() {
        let first = MemoryCard(.good, at: start)
        #expect(abs(first.retrievability(at: first.due) - FSRS.desiredRetention) < 0.001)
        let second = first.reviewed(.good, at: first.due)
        #expect(second.due.timeIntervalSince(first.due) > first.due.timeIntervalSince(start))
        let forgotten = second.reviewed(.again, at: second.due)
        #expect(forgotten.due.timeIntervalSince(second.due) < second.due.timeIntervalSince(first.due))
        #expect(forgotten.lapses == 1 && forgotten.reviews == 3)
    }

    @Test func reviewingTwiceTheSameDayBarelyChangesIt() {
        let card = MemoryCard(.good, at: start)
        let again = card.reviewed(.good, at: start.addingTimeInterval(600))
        #expect(again.due.timeIntervalSince(card.due) < 86_400)
    }

    @Test func aFactAboutToBeForgottenComesFirst() {
        let memory = ["pakal": MemoryCard(.good, at: days(29)), "ruz-tomb": MemoryCard(.good, at: days(0))]
        let versions = detectiveCase.versions(for: memory, at: days(30))
        #expect(versions["0.market"] == 1)
    }

    @Test func thenNewFactsBeforeKnownOnes() {
        let memory = ["pakal": MemoryCard(.good, at: days(29))]
        for _ in 0..<20 { #expect(detectiveCase.versions(for: memory, at: days(30))["0.market"] != 0) }
    }

    @Test func aGameKeepsItsVersion() throws {
        var progress = CaseProgress(detectiveCase, versions: ["0.market": 2])
        #expect(progress.testimony(at: "market", in: detectiveCase)?.fact == "red-queen")
        _ = progress.visit("market", in: detectiveCase)
        #expect(progress.clues.contains("red-queen"))
        let saved = try JSONDecoder().decode(CaseProgress.self, from: JSONEncoder().encode(progress))
        #expect(saved.testimony(at: "market", in: detectiveCase)?.fact == "red-queen")
    }

    @Test func summaryCountsWhatIsDue() {
        let memory = ["pakal": MemoryCard(.good, at: days(0)), "ruz-tomb": MemoryCard(.good, at: days(29))]
        let summary = MemorySummary(facts: detectiveCase.facts, memory: memory, at: days(30))
        #expect(summary.learned == 2 && summary.due == 1 && summary.nextDue == nil)
        #expect(detectiveCase.facts.contains(DetectiveCase.questionFact(23)))
    }

    @Test func solvedCasesStaySolvedInANewGame() {
        #expect(CaseProgress(detectiveCase, solvedCount: 2).timesSolved(in: detectiveCase) == 2)
        #expect(CaseProgress(detectiveCase).timesSolved(in: detectiveCase) == 0)
    }
}

