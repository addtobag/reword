# Reword

Native macOS menu bar app (Swift + SwiftUI, macOS 14+). Not Laravel. Brief: `docs/PLAN.md`.

## Build and test

Always set `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (the scripts do this).

- Build: `scripts/build.sh` (runs `xcodegen generate`, then `xcodebuild` into `build/`). The `.xcodeproj` is generated from `project.yml`; never edit or commit it.
- Unit tests: `scripts/test.sh` (= `swift test` in `Packages/RewordCore`). Add tests there for any logic.
- Real rewrite through `claude`: `echo "text" | scripts/smoke.sh` (add `--provider chatgpt` for `codex`).
- Screenshots of every screen: `scripts/snapshot.sh docs/screens` (runs the app with `--snapshot`; works without Screen Recording permission). The capture can't record real Liquid Glass or the desktop, so screenshots show the macOS 14–15 fallback look on a drawn wallpaper.

## Layout

- `Packages/RewordCore`: testable logic (prompt, `claude -p` / `codex exec` runner, parsing, settings). No AppKit. `Provider` (claude / chatgpt) picks the tool; `CodexCLI` holds everything Codex-specific.
- `Reword/App`: `AppController` (flow), `PopupPanel`, `PopupModel`, `Snapshotter`.
- `Reword/Services`: clipboard, keystrokes, Accessibility, launch at login.
- `Reword/Views`: SwiftUI screens. All colours and sizes come from `Theme.swift` (design D-101 B "Float", Liquid Glass); don't type new colours or sizes into views. Glass goes through `Glass.swift`: real `glassEffect` on macOS 26+, materials with the same layout on 14–15.

## Rules

- Unsandboxed, LSUIElement (no Dock icon). Local builds are ad-hoc signed. Releases are shared publicly on GitHub Releases as a drag-to-Applications `Reword.dmg` (on-brand background drawn by `scripts/make-dmg-background.swift`, layout in `scripts/dmg-settings.py`, built with dmgbuild from a venv in `build/`) and a `Reword.zip`, both signed with the Developer ID (team 59RX874XZL), hardened runtime, notarised and stapled: `scripts/package.sh` does all of it and needs the notarytool Keychain profile `reword` (`--unsigned` skips signing). Not the App Store: it needs the sandbox, which would block running `claude`/`codex` and sending ⌘C/⌘V.
- `claude` is run with `--tools "" --strict-mcp-config --disable-slash-commands --no-session-persistence --setting-sources=` from the temp folder. Keep these: without the first three each call loads ~200k tokens of context and takes much longer; without `--setting-sources=` the owner's hooks would see their text and a CLAUDE.md would change the voice (checked: both applied without it, neither with it).
- ChatGPT runs through OpenAI's Codex CLI, signed in with "Sign in with ChatGPT" (no API keys), as `codex exec --ephemeral --skip-git-repo-check --sandbox read-only --ignore-user-config --ignore-rules --color never --json -m <model> -c model_reasoning_effort="low" -c project_root_markers=[] -c project_doc_max_bytes=0 -c web_search="disabled" -c features.shell_tool=false -c features.view_image_tool=false -c history.persistence="none" -` from the temp folder, with the instructions and message together on stdin (there's no system prompt flag). The flags live in one list, `CodexCLI.lockdownFlags`. Why: no session or history saved to disk (the owner's text stays off it), no config.toml (MCP servers, profiles), no exec-policy rules, no AGENTS.md or project lookup (would change the voice), no web search, shell or image tools, low reasoning to stay quick. The answer is the `text` of the last `item.completed` `agent_message` JSONL line; `turn.failed` / `error` events or a non-zero exit mean it failed. Checked against a real install: the owner confirmed a real rewrite works on 3 Dec 2026 (written for codex 0.173.0). Never change CODEX_HOME: that loses the login.
- Model and path are kept per provider. The Claude ones keep their original UserDefaults keys (`model`, `claudePath`); the default provider is Claude, so existing users see no change.
- The clipboard is only restored if nothing else changed it since; Reword's temporary clipboard items are marked transient for clipboard-history apps. The shortcut is ignored while a grab or Replace is running.
- Only settings go in UserDefaults. Don't store rewrites or selected text.
- Voice rules live in `PromptBuilder.voiceRules`; tests check every rule reaches the prompt.
