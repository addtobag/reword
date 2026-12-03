# Reword

Native macOS menu bar app (Swift + SwiftUI, macOS 14+). Not Laravel. Brief: `docs/PLAN.md`.

## Build and test

Always set `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (the scripts do this).

- Build: `scripts/build.sh` (runs `xcodegen generate`, then `xcodebuild` into `build/`). The `.xcodeproj` is generated from `project.yml`; never edit or commit it.
- Unit tests: `scripts/test.sh` (= `swift test` in `Packages/RewordCore`). Add tests there for any logic.
- Real rewrite through `claude`: `echo "text" | scripts/smoke.sh`.
- Screenshots of every screen: `scripts/snapshot.sh <folder>` (runs the app with `--snapshot`; works without Screen Recording permission).

## Layout

- `Packages/RewordCore`: testable logic (prompt, `claude -p` runner, parsing, settings). No AppKit.
- `Reword/App`: `AppController` (flow), `PopupPanel`, `PopupModel`, `Snapshotter`.
- `Reword/Services`: clipboard, keystrokes, Accessibility, launch at login.
- `Reword/Views`: SwiftUI screens. All colours and sizes come from `Theme.swift` (taken from design D-92); don't type new colours or sizes into views.

## Rules

- Unsandboxed, ad-hoc signed, LSUIElement (no Dock icon). Not for distribution.
- `claude` is run with `--tools "" --strict-mcp-config --disable-slash-commands --no-session-persistence` from the temp folder. Keep these: without them each call loads ~200k tokens of context and takes much longer.
- Only settings go in UserDefaults. Don't store rewrites or selected text.
- Voice rules live in `PromptBuilder.voiceRules`; tests check every rule reaches the prompt.
