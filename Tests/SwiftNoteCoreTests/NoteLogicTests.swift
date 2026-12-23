import XCTest
@testable import SwiftNoteCore

private func target(_ id: Int, _ title: String, _ text: String = "", modified: Double = 0) -> NoteLinkTarget {
    NoteLinkTarget(id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", id))!, title: title, text: text,
                   modified: Date(timeIntervalSince1970: modified))
}

final class NoteLinksTests: XCTestCase {
    func testExtractFindsTitlesAndLabels() {
        let refs = NoteLinks.extract(from: "see [[Alpha]] and [[Beta|the beta]].")
        XCTAssertEqual(refs.map(\.title), ["Alpha", "Beta"])
        XCTAssertEqual(refs.map(\.label), [nil, "the beta"])
    }

    func testExtractIgnoresEmptyAndBrokenLinks() {
        XCTAssertTrue(NoteLinks.extract(from: "[[ ]] [[a[b]] []").isEmpty)
        XCTAssertEqual(NoteLinks.extract(from: "[[  Spaced  ]]").first?.title, "Spaced")
    }

    func testKeyIgnoresCaseAndAccents() {
        XCTAssertEqual(NoteLinks.key("  Café "), NoteLinks.key("cafe"))
    }

    func testResolvePrefersTheNewestNoteWithTheSameTitle() {
        let notes = [target(1, "Alpha", modified: 1), target(2, "alpha", modified: 5), target(3, "Gamma", modified: 2)]
        XCTAssertEqual(NoteLinks.resolve("ALPHA", in: notes), notes[1].id)
        XCTAssertNil(NoteLinks.resolve("Nope", in: notes))
    }

    func testRenamingKeepsLabelsAndLeavesOtherLinks() {
        XCTAssertEqual(NoteLinks.renaming("[[Old]] and [[old|shown]] and [[Other]]", from: "Old", to: "New"),
                       "[[New]] and [[New|shown]] and [[Other]]")
        XCTAssertEqual(NoteLinks.renaming("[[Old]]", from: "Old", to: "  "), "[[Old]]")
        XCTAssertEqual(NoteLinks.renaming("[[Old]]", from: "Old", to: "A|B [x]"), "[[A B x]]")
    }

    func testBacklinksAreSortedAndExcludeTheNoteItself() {
        let notes = [target(1, "Target"), target(2, "Zed", "see [[target]]"), target(3, "Ann", "[[Target|here]] too"), target(4, "No", "[[Other]]")]
        XCTAssertEqual(NoteLinks.backlinks(to: notes[0], in: notes).map(\.title), ["Ann", "Zed"])
    }

    func testSnippetShowsTextAroundTheLink() {
        let text = String(repeating: "a", count: 100) + "[[Link]]" + String(repeating: "b", count: 100)
        let ref = NoteLinks.extract(from: text)[0]
        let snippet = NoteLinks.snippet(around: ref.range, in: text)
        XCTAssertTrue(snippet.hasPrefix("…") && snippet.hasSuffix("…") && snippet.contains("[[Link]]"))
    }

    func testSuggestionsMatchAndSkipTheCurrentNote() {
        let notes = [target(1, "Garden", modified: 1), target(2, "Gardening tips", modified: 2), target(3, "Taxes", modified: 3)]
        XCTAssertEqual(NoteLinks.suggestions(prefix: "gard", in: notes, excluding: notes[0].id).map(\.title), ["Gardening tips"])
        XCTAssertEqual(NoteLinks.suggestions(prefix: "", in: notes).first?.title, "Taxes")
    }
}

final class AttachmentRefsTests: XCTestCase {
    func testMarkdownAndNamesRoundTrip() {
        let md = AttachmentRefs.markdown(stored: "a1b2c3-My photo.png", original: "My photo.png")
            + " and " + AttachmentRefs.markdown(stored: "ffffff-notes.pdf", original: "notes.pdf")
        XCTAssertEqual(md, "![My photo](swiftnote-attachment://a1b2c3-My%20photo.png) and [notes](swiftnote-attachment://ffffff-notes.pdf)")
        XCTAssertEqual(AttachmentRefs.names(in: md + md), ["a1b2c3-My photo.png", "ffffff-notes.pdf"])
        XCTAssertEqual(AttachmentRefs.rewrite(md, toFolder: "attachments"),
                       "![My photo](attachments/a1b2c3-My%20photo.png) and [notes](attachments/ffffff-notes.pdf)")
    }

    func testStoredNameIsSafe() {
        XCTAssertEqual(AttachmentRefs.storedName(original: "Q4 (final)/v2.PDF", unique: "abc123"), "abc123-Q4 -final--v2.pdf")
        XCTAssertTrue(AttachmentRefs.isImage("x.HEIC"))
        XCTAssertFalse(AttachmentRefs.isImage("x.pdf"))
    }
}

final class TemplateTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    private let locale = Locale(identifier: "en_US_POSIX")
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 8, minute: 52))! }

    func testTokensAreFilled() {
        let r = TemplateEngine.expand("# {{title}} {{date:yyyy-MM-dd}} {{weekday}}", title: "Plan", now: now, calendar: calendar, locale: locale)
        XCTAssertEqual(r.text, "# Plan 2026-12-10 Thursday")
        XCTAssertEqual(r.cursor, 26)
    }

    func testCursorTokenSetsTheCaret() {
        let r = TemplateEngine.expand("ab{{cursor}}cd{{cursor}}", title: "t", now: now, calendar: calendar, locale: locale)
        XCTAssertEqual(r.text, "abcd")
        XCTAssertEqual(r.cursor, 2)
    }

    func testUnknownTokensStay() {
        XCTAssertEqual(TemplateEngine.expand("{{nope}} x", title: "t", now: now, calendar: calendar, locale: locale).text, "{{nope}} x")
    }

    func testDailyTitleUsesTheFormat() {
        XCTAssertEqual(TemplateEngine.dailyTitle(now: now, calendar: calendar, locale: locale), "2026-12-10")
        XCTAssertEqual(TemplateEngine.dailyTitle(now: now, format: "  ", calendar: calendar, locale: locale), "2026-12-10")
    }

    func testUserTemplatesRoundTripAndOverrideBuiltIns() {
        let mine = NoteTemplate(id: TemplateEngine.dailyID, name: "Mine", symbol: "star", body: "x")
        let json = TemplateEngine.encodeUser([mine])
        XCTAssertEqual(TemplateEngine.decodeUser(json), [mine])
        let all = TemplateEngine.all(user: [mine])
        XCTAssertEqual(all.filter { $0.id == TemplateEngine.dailyID }.map(\.name), ["Mine"])
        XCTAssertEqual(TemplateEngine.decodeUser("not json"), [])
    }

    func testBuiltInTemplatesExpandWithoutLeftoverTokens() {
        for template in TemplateEngine.builtIns {
            let r = TemplateEngine.expand(template.body, title: "T", now: now, calendar: calendar, locale: locale)
            XCTAssertFalse(r.text.contains("{{"), template.name)
        }
    }
}

final class VersionPolicyTests: XCTestCase {
    func testSnapshotRules() {
        let now = Date(timeIntervalSince1970: 1000)
        XCTAssertTrue(VersionPolicy.shouldSnapshot(lastSnapshot: nil, previousText: "old", newText: "new", now: now))
        XCTAssertFalse(VersionPolicy.shouldSnapshot(lastSnapshot: Date(timeIntervalSince1970: 900), previousText: "old", newText: "new", now: now))
        XCTAssertTrue(VersionPolicy.shouldSnapshot(lastSnapshot: Date(timeIntervalSince1970: 600), previousText: "old", newText: "new", now: now))
        XCTAssertFalse(VersionPolicy.shouldSnapshot(lastSnapshot: nil, previousText: "same", newText: "same", now: now))
        XCTAssertFalse(VersionPolicy.shouldSnapshot(lastSnapshot: nil, previousText: " \n", newText: "new", now: now))
    }

    func testPruningKeepsRecentThenOnePerDayThenOnePerMonth() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
        let hour: TimeInterval = 3600
        let dates = [1, 2, 3].map { now.addingTimeInterval(-Double($0) * hour) }
            + [30, 31].map { now.addingTimeInterval(-Double($0) * hour) }
            + [40, 41, 80].map { now.addingTimeInterval(-Double($0) * 86_400) }
        let kept = VersionPolicy.keep(dates, now: now, calendar: calendar)
        XCTAssertTrue([0, 1, 2].allSatisfy(kept.contains))
        XCTAssertTrue(kept.contains(3))
        XCTAssertFalse(kept.contains(4))
    }

    func testNeverKeepsMoreThanTheMaximum() {
        let now = Date()
        let dates = (0..<200).map { now.addingTimeInterval(-Double($0) * 60) }
        XCTAssertEqual(VersionPolicy.keep(dates, now: now).count, VersionPolicy.maxVersions)
    }

    func testChangeSummary() {
        XCTAssertEqual(VersionPolicy.change(from: "a b", to: "a b c d"), "+2 words")
        XCTAssertEqual(VersionPolicy.change(from: "a b c", to: "a"), "-2 words")
        XCTAssertEqual(VersionPolicy.change(from: "x", to: "x"), "same")
    }
}

final class InsightTests: XCTestCase {
    func testTasksComeFromCheckboxesLabelsAndPhrases() {
        let text = "- [ ] Call Sam\n- [x] Done thing\nTODO: buy milk.\nremember to water plants\nnothing here\n- [ ] call sam"
        XCTAssertEqual(TaskExtractor.extract(from: text), ["Call Sam", "buy milk", "Water plants"])
    }

    func testTagsPreferExistingThenRepeatedWords() {
        XCTAssertEqual(TagSuggester.suggest(from: "Garden plans: tomato garden beds, tomato seeds. https://garden.example/garden also the", existing: []),
                       ["garden", "tomato"])
        XCTAssertEqual(TagSuggester.suggest(from: "budget review and one garden note. garden garden", existing: ["budget", "missing"]),
                       ["budget", "garden"])
    }
}

final class FolderSyncPlannerTests: XCTestCase {
    private func d(_ t: Double) -> Date { Date(timeIntervalSince1970: t) }

    func testBasicDecisions() {
        XCTAssertEqual(FolderSyncPlanner.plan(local: ["a": d(100)], files: ["a": d(100.4)], known: ["a": d(100)])["a"], .nothing)
        XCTAssertEqual(FolderSyncPlanner.plan(local: ["a": d(100)], files: ["a": d(160)], known: ["a": d(100)])["a"], .pullFile)
        XCTAssertEqual(FolderSyncPlanner.plan(local: ["a": d(160)], files: ["a": d(100)], known: ["a": d(100)])["a"], .writeFile)
        XCTAssertEqual(FolderSyncPlanner.plan(local: ["a": d(100)], files: [:], known: ["a": d(100)])["a"], .deleteLocal)
        XCTAssertEqual(FolderSyncPlanner.plan(local: [:], files: ["a": d(100)], known: ["a": d(100)])["a"], .deleteFile)
        XCTAssertEqual(FolderSyncPlanner.plan(local: [:], files: ["a": d(100)], known: [:])["a"], .addLocal)
    }

    func testUnreadFilesAreNeverTreatedAsDeleted() {
        XCTAssertEqual(FolderSyncPlanner.plan(local: ["a": d(100)], files: [:], known: ["a": d(100)], someFilesUnread: true)["a"], FolderSyncAction.nothing)
        XCTAssertEqual(FolderSyncPlanner.plan(local: ["a": d(150)], files: [:], known: ["a": d(100)], someFilesUnread: true)["a"], FolderSyncAction.nothing)
        XCTAssertEqual(FolderSyncPlanner.plan(local: ["b": d(100)], files: [:], known: [:], someFilesUnread: true)["b"], FolderSyncAction.writeFile)
    }

    func testSettledFiles() {
        XCTAssertFalse(FolderSyncPlanner.isSettled(modified: d(100), size: 0, now: d(200)))
        XCTAssertFalse(FolderSyncPlanner.isSettled(modified: d(100), size: 10, now: d(101)))
        XCTAssertTrue(FolderSyncPlanner.isSettled(modified: d(100), size: 10, now: d(103)))
    }

    func testMassDeleteGuard() {
        XCTAssertTrue(FolderSyncPlanner.looksLikeMassDelete(deleting: 3, tracked: 5))
        XCTAssertFalse(FolderSyncPlanner.looksLikeMassDelete(deleting: 2, tracked: 3))
    }
}

final class MarkdownTests: XCTestCase {
    func testRenderThenParseKeepsEverything() {
        let when = Date(timeIntervalSince1970: 1_800_000_000)
        let file = MarkdownNotes.render(title: "Plan: \"big\"", text: "line one\nline two", tags: ["a", "b"], isPinned: true,
                                        id: "ID-1", modified: when, colorIndex: 3)
        let parsed = MarkdownNotes.parse(fileName: "x.md", contents: file)
        XCTAssertEqual(parsed.title, "Plan: \"big\"")
        XCTAssertEqual(parsed.text.trimmingCharacters(in: .whitespacesAndNewlines), "line one\nline two")
        XCTAssertEqual(parsed.tags, ["a", "b"])
        XCTAssertTrue(parsed.isPinned)
        XCTAssertEqual(parsed.id, "ID-1")
        XCTAssertEqual(parsed.colorIndex, 3)
        XCTAssertEqual(parsed.modified?.timeIntervalSince1970 ?? 0, when.timeIntervalSince1970, accuracy: 0.01)
    }

    func testFileNamesAreSafeAndUnique() {
        XCTAssertFalse(MarkdownNotes.fileName(for: "a/b:c?").contains("/"))
        XCTAssertEqual(MarkdownNotes.uniqueName("Note", taken: ["note", "Note 2"]), "Note 3")
        XCTAssertEqual(MarkdownNotes.uniqueName("Plan", taken: ["Note"]), "Plan")
    }
}

final class DailyBriefTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    private func date(hour: Int) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 3, day: 4, hour: hour))!
    }

    func testPartsOfTheDay() {
        XCTAssertEqual(BriefWriter.partOfDay(hour: 4), .night)
        XCTAssertEqual(BriefWriter.partOfDay(hour: 5), .morning)
        XCTAssertEqual(BriefWriter.partOfDay(hour: 12), .afternoon)
        XCTAssertEqual(BriefWriter.partOfDay(hour: 17), .evening)
        XCTAssertEqual(BriefWriter.partOfDay(hour: 22), .night)
    }

    func testGreetingUsesFirstName() {
        XCTAssertEqual(BriefWriter.greeting(name: "Anay Patro", part: .morning), "Good morning, Anay")
        XCTAssertEqual(BriefWriter.greeting(name: "  ", part: .evening), "Good evening")
    }

    func testCleanTrimsAndCaps() {
        XCTAssertEqual(BriefWriter.clean("\"Big day ahead!\"\n\nExtra"), "Big day ahead!")
        XCTAssertNil(BriefWriter.clean("  \n "))
        XCTAssertEqual(BriefWriter.clean("Short one. " + String(repeating: "x", count: 300)), "Short one.")
    }

    func testFallbackMentionsRealFacts() {
        let facts = BriefFacts(name: "Sam Lee", now: date(hour: 9), openTasks: ["a", "b"], events: ["Standup at 9:30 AM"], noteCount: 4)
        let brief = BriefWriter.fallback(facts, calendar: cal)
        XCTAssertEqual(brief.greeting, "Good morning, Sam")
        XCTAssertTrue(brief.summary.contains("Standup at 9:30 AM"))
        XCTAssertTrue(brief.summary.contains("2 open tasks"))
        XCTAssertFalse(brief.madeByAI)
    }

    func testFallbackWithNothingIsStillFriendly() {
        let brief = BriefWriter.fallback(BriefFacts(name: "", now: date(hour: 14)), calendar: cal)
        XCTAssertFalse(brief.summary.isEmpty)
        XCTAssertLessThanOrEqual(brief.summary.count, BriefWriter.maxSummary)
    }

    func testPromptOnlyCarriesGivenFacts() {
        let prompt = BriefWriter.prompt(BriefFacts(name: "Sam", now: date(hour: 9), openTasks: ["Buy milk"]), calendar: cal)
        XCTAssertTrue(prompt.contains("Buy milk"))
        XCTAssertFalse(prompt.contains("Calendar today"))
        XCTAssertFalse(prompt.contains("Sam"), "the name is added by the app, not sent to the model")
    }

    func testCacheKeyChangesWithPartOfDay() {
        XCTAssertNotEqual(BriefWriter.cacheKey(now: date(hour: 9), calendar: cal), BriefWriter.cacheKey(now: date(hour: 15), calendar: cal))
        XCTAssertEqual(BriefWriter.cacheKey(now: date(hour: 9), calendar: cal), BriefWriter.cacheKey(now: date(hour: 10), calendar: cal))
    }
}

final class SnapshotTests: XCTestCase {
    func testOlderSnapshotWithoutNewFieldsStillLoads() throws {
        let old = #"{"preview":"hi","words":2,"stickies":3,"secondsInApp":60,"updated":0}"#
        let snapshot = try JSONDecoder().decode(NoteSnapshot.self, from: Data(old.utf8))
        XCTAssertEqual(snapshot.preview, "hi")
        XCTAssertEqual(snapshot.stickies, 3)
        XCTAssertTrue(snapshot.tasks.isEmpty)
        XCTAssertEqual(snapshot.greeting, "")
    }

    func testRoundTripKeepsListsAndBrief() throws {
        var snapshot = NoteSnapshot.empty
        snapshot.tasks = ["Call Sam"]
        snapshot.pinned = ["Plan"]
        snapshot.greeting = "Good morning, Sam"
        snapshot.summary = "A clear day."
        let back = try JSONDecoder().decode(NoteSnapshot.self, from: JSONEncoder().encode(snapshot))
        XCTAssertEqual(back, snapshot)
    }
}

final class OnboardingTests: XCTestCase {
    func testBackupsAreAlwaysSuggested() {
        XCTAssertEqual(OnboardingAnswers().suggestedFeatures, [.backups])
    }

    func testAnswersFeedTheSuggestions() {
        var answers = OnboardingAnswers()
        answers.goal = .dictation
        answers.toggle(OnboardingPain.missedDates)
        answers.decide(.fivePlaces, agree: true)
        XCTAssertEqual(answers.suggestedFeatures, [.backups, .dictation, .smart, .capture])
    }

    func testDisagreeingRemovesAnEarlierAgreement() {
        var answers = OnboardingAnswers()
        answers.decide(.talkNotType, agree: true)
        answers.decide(.talkNotType, agree: false)
        XCTAssertTrue(answers.agreed.isEmpty)
        XCTAssertTrue(answers.reviewed.contains(.talkNotType))
    }

    func testEditedSwitchesAreNotOverridden() {
        var answers = OnboardingAnswers()
        answers.applySuggestions()
        answers.toggle(.backups)
        answers.goal = .clipping
        answers.applySuggestions()
        XCTAssertFalse(answers.features.contains(.backups))
        XCTAssertFalse(answers.features.contains(.capture))
    }

    func testSolutionsDefaultToThreeCommonOnes() {
        XCTAssertEqual(OnboardingAnswers().solutionPains.count, 3)
        var answers = OnboardingAnswers()
        for pain in OnboardingPain.allCases { answers.toggle(pain) }
        XCTAssertEqual(answers.solutionPains.count, 4)
    }

    func testAnswersSurviveStorage() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "onboarding-test"))
        defaults.removePersistentDomain(forName: "onboarding-test")
        var answers = OnboardingAnswers()
        answers.goal = .tasks
        answers.toggle(OnboardingPain.typing)
        answers.save(to: defaults)
        XCTAssertEqual(OnboardingAnswers.load(from: defaults), answers)
    }

    func testDemoNoteTurnsTaskLinesIntoCheckboxes() {
        let note = OnboardingDemo.note(from: ["To do: send the invoice", "Idea: a weekly review", "Remember to call Sam"])
        XCTAssertEqual(note.body, "- [ ] send the invoice\n- Idea: a weekly review\n- [ ] Remember to call Sam")
        XCTAssertEqual(TaskExtractor.extract(from: note.body).count, 2)
    }

    func testEveryGoalHasThreeOrMoreSuggestions() {
        for goal in OnboardingGoal.allCases {
            XCTAssertGreaterThanOrEqual(OnboardingDemo.suggestions(for: goal).count, OnboardingDemo.linesNeeded)
        }
    }
}

final class MarkdownBlocksTests: XCTestCase {
    func testHTMLRendering() {
        XCTAssertEqual(MarkdownHTML.inline("**bold** and *it*"), "<strong>bold</strong> and <em>it</em>")
        XCTAssertEqual(MarkdownHTML.inline("H<sub>2</sub>O"), "H<sub>2</sub>O")
        XCTAssertEqual(MarkdownHTML.inline("<script>alert(1)</script>"), "&lt;script&gt;alert(1)&lt;/script&gt;")
        XCTAssertFalse(MarkdownHTML.inline("[x](javascript:alert(1))").contains("href"))
        XCTAssertTrue(MarkdownHTML.inline("see [docs](https://example.com)").contains("href=\"https://example.com\""))
        XCTAssertTrue(MarkdownHTML.inline("$x^2$").contains("data-tex=\"x^2\""))
        XCTAssertTrue(MarkdownHTML.inline("sf==pencil.fill").contains("symbol/pencil.fill.png"))
        XCTAssertTrue(MarkdownHTML.inline("`a <b> c`").contains("<code>a &lt;b&gt; c</code>"))
        let table = MarkdownHTML.body(MarkdownBlocks.parse("| a | b |\n|---|---|\n| x | 1 |"))
        XCTAssertTrue(table.contains("<table>") && table.contains("<th>a</th>") && table.contains("<td class=\"num\">1</td>"))
        let aligned = MarkdownHTML.body(MarkdownBlocks.parse("| a | b |\n|:--|--:|\n| x | y |"))
        XCTAssertTrue(aligned.contains("<th class=\"a-left\">a</th>") && aligned.contains("<td class=\"a-right\">y</td>"))
        let alert = MarkdownHTML.body(MarkdownBlocks.parse("> [!TIP]\n> hello"))
        XCTAssertTrue(alert.contains("alert-tip") && alert.contains("hello"))
        let diagram = MarkdownHTML.body(MarkdownBlocks.parse("```mermaid\ngraph TD\nA-->B\n```"))
        XCTAssertTrue(diagram.contains("class=\"mermaid\"") && diagram.contains("A--&gt;B"))
        let tasks = MarkdownHTML.body(MarkdownBlocks.parse("- [ ] one\n- [x] two"))
        XCTAssertEqual(tasks.components(separatedBy: "type=\"checkbox\"").count - 1, 2)
        XCTAssertTrue(tasks.contains("checked"))
    }

    func testMathAndDetails() {
        XCTAssertEqual(MarkdownMath.unicode("x^2"), "x²")
        XCTAssertEqual(MarkdownMath.unicode("\\frac{a}{b}"), "a⁄b")
        XCTAssertEqual(MarkdownMath.unicode("\\alpha"), "α")
        XCTAssertEqual(MarkdownMath.segments("cost $5 and $x^2$ ok"),
                       [.text("cost $5 and "), .math("x^2"), .text(" ok")])
        let blocks = MarkdownBlocks.parse("$$E = mc^2$$\n<details><summary>More</summary>\nhidden\n</details>")
        XCTAssertEqual(blocks.first, .math("E = mc^2"))
        guard case .details(let summary, let inner)? = blocks.last else { return XCTFail("expected details") }
        XCTAssertEqual(summary, "More")
        XCTAssertEqual(inner, [.paragraph("hidden")])
    }

    func testParsesEveryBlockKind() {
        let md = "# Title\n- [ ] open\n- [x] done\n  - nested\n1. one\n> quote\n---\n![pic](swiftnote-attachment://a.png)\n```swift\nlet x = 1\n```\n| a | b |\n|---|---|\n| 1 | 2 |\nplain"
        let blocks = MarkdownBlocks.parse(md)
        XCTAssertEqual(blocks[0], .heading(level: 1, text: "Title"))
        XCTAssertEqual(blocks[1], .task(indent: 0, state: .open, text: "open", offset: 10))
        guard case .task(_, let state, _, _) = blocks[2] else { return XCTFail("expected a task") }
        XCTAssertEqual(state, .done)
        XCTAssertEqual(blocks[3], .bullet(indent: 1, text: "nested"))
        XCTAssertEqual(blocks[4], .numbered(indent: 0, number: "1", text: "one"))
        XCTAssertEqual(blocks[5], .quote("quote"))
        XCTAssertEqual(blocks[6], .rule)
        XCTAssertEqual(blocks[7], .image(alt: "pic", source: "swiftnote-attachment://a.png"))
        XCTAssertEqual(blocks[8], .code(language: "swift", text: "let x = 1"))
        XCTAssertEqual(blocks[9], .table(header: ["a", "b"], rows: [["1", "2"]], align: ["", ""]))
        XCTAssertEqual(blocks[10], .paragraph("plain"))
    }

    func testToggleTaskFlipsTheBox() {
        let text = "- [ ] a\n- [x] b"
        let first = MarkdownEdit.toggleTask(in: text, at: 3)
        XCTAssertEqual(first?.range, NSRange(location: 3, length: 1))
        XCTAssertEqual(first?.replacement, "x")
        XCTAssertEqual(MarkdownEdit.toggleTask(in: text, at: 11)?.replacement, " ")
        XCTAssertNil(MarkdownEdit.toggleTask(in: "plain line", at: 2))
    }

    func testEnterContinuesLists() {
        XCTAssertEqual(MarkdownEdit.continuation(forLine: "- item"), .insert("- "))
        XCTAssertEqual(MarkdownEdit.continuation(forLine: "  * item"), .insert("  * "))
        XCTAssertEqual(MarkdownEdit.continuation(forLine: "- [x] done"), .insert("- [ ] "))
        XCTAssertEqual(MarkdownEdit.continuation(forLine: "3. three"), .insert("4. "))
        XCTAssertEqual(MarkdownEdit.continuation(forLine: "> quoted"), .insert("> "))
        XCTAssertEqual(MarkdownEdit.continuation(forLine: "- "), .clear)
        XCTAssertEqual(MarkdownEdit.continuation(forLine: "- [ ] "), .clear)
        XCTAssertEqual(MarkdownEdit.continuation(forLine: "just text"), .none)
        XCTAssertEqual(MarkdownEdit.continuation(forLine: "**bold**"), .none)
    }

    func testFencedRangesIgnoreInlineMarkersInside() {
        let text = "a\n```\n*not italic*\n```\nb"
        XCTAssertEqual(MarkdownBlocks.fencedRanges(in: text), [NSRange(location: 2, length: 20)])
        XCTAssertEqual(MarkdownBlocks.fencedRanges(in: "x\n```\nnever closed").count, 1)
    }

    func testCompleteTaskChecksTheMatchingBox() {
        let text = "- [ ] Call Sam.\n- [ ] Pay rent"
        XCTAssertEqual(MarkdownEdit.completeTask("call sam", in: text), "- [x] Call Sam.\n- [ ] Pay rent")
        XCTAssertNil(MarkdownEdit.completeTask("missing", in: text))
    }
}

final class HandledDatesTests: XCTestCase {
    func testKeysTellNotesAndTimesApart() {
        let d = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(HandledDates.key(date: d, noteText: "Lunch with Sam\nmore"), HandledDates.key(date: d.addingTimeInterval(20), noteText: "lunch with sam"))
        XCTAssertNotEqual(HandledDates.key(date: d, noteText: "Lunch"), HandledDates.key(date: d, noteText: "Dentist"))
        XCTAssertNotEqual(HandledDates.key(date: d, noteText: "Lunch"), HandledDates.key(date: d.addingTimeInterval(3600), noteText: "Lunch"))
    }

    func testListIsCappedAndRoundTrips() {
        var keys: [String] = []
        for i in 0..<(HandledDates.limit + 20) { keys = HandledDates.adding("k\(i)", to: keys) }
        XCTAssertEqual(keys.count, HandledDates.limit)
        XCTAssertEqual(HandledDates.decode(HandledDates.encode(keys)), keys)
    }

    func testSnifferSkipsDatesAlreadyAdded() {
        let now = Date()
        let text = "Lunch tomorrow at 1pm, dentist in 3 days at 9am"
        guard let first = DateSniffer.find(in: text, now: now) else { return XCTFail("no date found") }
        let next = DateSniffer.find(in: text, now: now, skipping: { $0.date == first.date })
        XCTAssertNotEqual(next?.date, first.date)
    }
}

final class MarkdownEditingTests: XCTestCase {
    func testTasksWorkWithoutADashAndWithEmoji() {
        let blocks = MarkdownBlocks.parse("[ ] plain\n✅ done\n❌ dropped\n[x](https://example.com)")
        guard case .task(_, let a, let ta, _) = blocks[0], case .task(_, let b, _, _) = blocks[1], case .task(_, let c, _, _) = blocks[2] else {
            return XCTFail("expected three tasks")
        }
        XCTAssertEqual([a, b, c], [.open, .done, .cancelled])
        XCTAssertEqual(ta, "plain")
        XCTAssertEqual(blocks[3], .paragraph("[x](https://example.com)"))
        XCTAssertEqual(MarkdownEdit.toggleTask(in: "✅ done", at: 0)?.replacement, "[ ]")
        XCTAssertEqual(MarkdownEdit.toggleTask(in: "[ ] a", at: 1)?.replacement, "x")
    }

    func testTypedMarksTurnIntoEmoji() {
        XCTAssertEqual(MarkdownEdit.autoMark(linePrefix: "[x] ")?.replacement, "✅")
        XCTAssertEqual(MarkdownEdit.autoMark(linePrefix: "[xx] ")?.replacement, "❌")
        XCTAssertEqual(MarkdownEdit.autoMark(linePrefix: "- [xx] ")?.replacement, "❌")
        XCTAssertNil(MarkdownEdit.autoMark(linePrefix: "- [x] "))
        XCTAssertNil(MarkdownEdit.autoMark(linePrefix: "[ ] "))
        XCTAssertEqual(MarkdownEdit.autoMark(linePrefix: "great :tada:")?.replacement, "🎉")
        XCTAssertNil(MarkdownEdit.autoMark(linePrefix: "at 10:30:"))
    }

    func testTablesAlignTheirColumns() {
        let lines = MarkdownTables.format(["| a | bb |", "|---|---|", "| long cell | x |"])
        XCTAssertEqual(lines, ["| a         | bb  |", "| --------- | --- |", "| long cell | x   |"])
        XCTAssertEqual(MarkdownTables.displayWidth("✅ ok"), 5)
    }

    func testTabAndEnterInTables() {
        let text = "| a | b |\n| --- | --- |\n| 1 | 2 |"
        let tab = MarkdownTables.tab(in: text, caret: 2, backwards: false)
        XCTAssertNotNil(tab)
        let end = (text as NSString).length
        let enter = MarkdownTables.enter(in: text, caret: end)
        XCTAssertTrue(enter?.replacement.hasSuffix("|     |     |") ?? false)
        XCTAssertNil(MarkdownTables.enter(in: "no table here", caret: 3))
        XCTAssertNil(MarkdownTables.enter(in: text + "\n", caret: end + 1))
    }

    func testAlertsAndSymbols() {
        let blocks = MarkdownBlocks.parse("> [!WARNING]\n> careful\n> now\n\nplain")
        XCTAssertEqual(blocks[0], .alert(kind: "WARNING", text: "careful\nnow"))
        XCTAssertEqual(MarkdownSymbols.segments("hi sf==pencil.fill there"),
                       [.text("hi "), .symbol("pencil.fill"), .text(" there")])
        XCTAssertEqual(EmojiData.replaceShortcodes(in: "go :rocket: now :nope:"), "go 🚀 now :nope:")
    }
}

