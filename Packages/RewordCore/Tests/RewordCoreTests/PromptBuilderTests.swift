import XCTest
@testable import RewordCore

final class PromptBuilderTests: XCTestCase {
    func testIncludesEveryVoiceRule() {
        let prompt = PromptBuilder.systemPrompt(voice: VoiceProfile())
        for rule in PromptBuilder.voiceRules {
            XCTAssertTrue(prompt.contains(rule), "missing rule: \(rule)")
        }
        XCTAssertTrue(prompt.contains("UK English"))
        XCTAssertTrue(prompt.contains("em dash"))
    }

    /// What each provider actually receives: Claude gets the prompt as `--system-prompt`, ChatGPT (codex) on stdin.
    func testEveryVoiceRuleStyleNoteAndSampleReachesBothProviders() {
        let voice = VoiceProfile(styleNote: "I say cheers", samples: ["Morning all, quick one."])
        for provider in Provider.allCases {
            let rewriter = Rewriter(provider: provider, voice: voice)
            let args = rewriter.arguments()
            let sent = (args + [rewriter.input(for: "hiya")]).joined(separator: "\n")
            for rule in PromptBuilder.voiceRules {
                XCTAssertTrue(sent.contains(rule), "\(provider): missing rule: \(rule)")
            }
            XCTAssertTrue(sent.contains("<style_note>\nI say cheers\n</style_note>"), "\(provider)")
            XCTAssertTrue(sent.contains("Morning all, quick one."), "\(provider)")
            XCTAssertTrue(sent.contains(#"{"polished": "...", "concise": "...", "detailed": "..."}"#), "\(provider)")
            XCTAssertTrue(rewriter.input(for: "hiya").hasSuffix("<message>\nhiya\n</message>"), "\(provider)")
        }
        // Claude keeps the instructions out of stdin, as before.
        XCTAssertEqual(Rewriter(provider: .claude, voice: voice).input(for: "hiya"), "<message>\nhiya\n</message>")
    }

    func testAsksForAllThreeVersionsAsJSON() {
        let prompt = PromptBuilder.systemPrompt(voice: VoiceProfile())
        XCTAssertTrue(prompt.contains(#"{"polished": "...", "concise": "...", "detailed": "..."}"#))
    }

    func testVersionInstructionsLimitConciseAndDetailed() {
        let prompt = PromptBuilder.systemPrompt(voice: VoiceProfile())
        XCTAssertTrue(prompt.contains("two thirds of its word count"))
        XCTAssertTrue(prompt.contains("Do not add new sentences, requests, questions, offers or pleasantries"))
        XCTAssertTrue(prompt.contains("Please let me know if that works"))
    }

    func testShortMessagesStillGetThreeDifferentVersions() {
        let prompt = PromptBuilder.systemPrompt(voice: VoiceProfile())
        XCTAssertTrue(prompt.contains("The three versions must never be identical"))
        XCTAssertFalse(prompt.contains("stay close to \"polished\""))
    }

    func testOmitsStyleAndSamplesSectionsWhenEmpty() {
        let prompt = PromptBuilder.systemPrompt(voice: VoiceProfile(styleNote: "  \n", samples: ["", "   "]))
        XCTAssertFalse(prompt.contains("<style_note>"))
        XCTAssertFalse(prompt.contains("<sample"))
    }

    func testIncludesStyleNote() {
        let prompt = PromptBuilder.systemPrompt(voice: VoiceProfile(styleNote: "  I say 'cheers' not 'thanks'  "))
        XCTAssertTrue(prompt.contains("<style_note>\nI say 'cheers' not 'thanks'\n</style_note>"))
    }

    func testIncludesNonBlankSamplesNumberedInOrder() {
        let voice = VoiceProfile(samples: ["first one", "", "  second one "])
        let prompt = PromptBuilder.systemPrompt(voice: voice)
        XCTAssertTrue(prompt.contains("<sample index=\"1\">\nfirst one\n</sample>"))
        XCTAssertTrue(prompt.contains("<sample index=\"2\">\nsecond one\n</sample>"))
        XCTAssertFalse(prompt.contains("<sample index=\"3\">"))
    }

    func testCapsSamplesAtThree() {
        let voice = VoiceProfile(samples: ["a", "b", "c", "d"])
        XCTAssertEqual(voice.usableSamples, ["a", "b", "c"])
        XCTAssertFalse(PromptBuilder.systemPrompt(voice: voice).contains("<sample index=\"4\">"))
    }

    func testUserMessageWrapsTextVerbatim() {
        let text = "hey can u send me the thing\n\ncheers"
        XCTAssertEqual(PromptBuilder.userMessage(text: text), "<message>\n\(text)\n</message>")
    }

    func testRewriterArguments() {
        let rewriter = Rewriter(model: "  ", voice: VoiceProfile(styleNote: "casual"))
        let args = rewriter.arguments()
        XCTAssertEqual(args.first, "-p")
        XCTAssertEqual(value(after: "--output-format", in: args), "json")
        XCTAssertEqual(value(after: "--model", in: args), "sonnet", "blank model falls back to Sonnet")
        XCTAssertEqual(value(after: "--tools", in: args), "")
        XCTAssertTrue(value(after: "--system-prompt", in: args)?.contains("casual") ?? false)
        XCTAssertTrue(args.contains("--no-session-persistence"))
        XCTAssertTrue(args.contains("--setting-sources="), "hooks and CLAUDE.md must not load")

        XCTAssertEqual(value(after: "--model", in: Rewriter(model: "opus").arguments()), "opus")
    }

    private func value(after flag: String, in args: [String]) -> String? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}
