# Reword

A small macOS menu bar app. Highlight text in any app, press **⌥⌘R**, and pick one of three versions
(Polished, Concise, Detailed) that fix the grammar but still sound like you. Copy it, or Replace the
highlighted text. Rewriting runs through Claude Code (`claude -p`) on this Mac, so it uses your existing
Claude subscription. No API key.

The full brief is in [docs/PLAN.md](docs/PLAN.md).

## Download

**[Download Reword for Mac](https://github.com/addtobag/reword/releases/latest/download/Reword.zip)** (macOS 14+, Apple silicon and Intel),
or see the page at **https://addtobag.github.io/reword/** for install steps. The app isn't signed with an Apple developer
account, so the first time you open it go to System Settings → Privacy & Security and click **Open Anyway**.

To make a new release: bump `MARKETING_VERSION` in `project.yml`, run `scripts/package.sh` (makes a universal
`dist/Reword.zip`), then `gh release create v<version> dist/Reword.zip`. The site is `docs/index.html`, served by
GitHub Pages from `main` /docs.

## What you need

- macOS 14 or later
- Xcode (to build) and [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- Claude Code installed and logged in: run `claude` once in Terminal and sign in

## Build and run

```sh
scripts/build.sh              # makes Reword.xcodeproj and builds build/Build/Products/Debug/Reword.app
open build/Build/Products/Debug/Reword.app
```

For everyday use, build Release and copy it to Applications (start at login works best from there):

```sh
scripts/build.sh Release
cp -R build/Build/Products/Release/Reword.app /Applications/
open /Applications/Reword.app
```

To work in Xcode: run `xcodegen generate`, then open `Reword.xcodeproj`. The `.xcodeproj` is generated
from `project.yml` and isn't kept in git.

Reword lives in the menu bar (the lines-and-arrow icon). It has no Dock icon. Quit it from its menu.

## Grant Accessibility (once)

Reword sends ⌘C and ⌘V to the app you're in, which macOS only allows with Accessibility permission.

1. The first time Reword starts, macOS asks. Click **Open System Settings**.
   (Or use **Open System Settings…** in Reword's menu or Settings → General.)
2. In **Privacy & Security → Accessibility**, turn on **Reword**.
3. Reword notices straight away; the menu shows "Ready".

Because the app is signed locally, not by a developer account, macOS may treat each new build as a
new app. If the shortcut stops working after a rebuild, remove Reword from the Accessibility list with
the − button and turn it on again.

## Using it

- Highlight text, press **⌥⌘R**. A popup appears near the mouse.
- **Return** replaces with Polished. **1**, **2**, **3** replace with that version. **Esc** closes.
- **Copy** puts that version on the clipboard. **Replace** pastes it over your highlighted text and then
  puts your clipboard back as it was (unless you've copied something else in the meantime).
- If the app you were in has closed or won't come to the front, Replace doesn't paste. It tells you, and
  leaves the new version on your clipboard.
- Clipboard-history apps (Maccy, Paste, Raycast and others) are told to skip Reword's temporary clipboard
  items.
- **⌥⌘D** opens the Debug Rewrite window: paste text and see what comes back.

Settings (from the menu, or ⌘, while the menu is open):

- **General**: the shortcut, start at login, Accessibility status.
- **My Voice**: a few lines on how you write, and up to three real messages you've sent.
  These are sent with every rewrite.
- **Claude**: model (Sonnet by default), where the `claude` command is, and a login check.

Settings are kept in the app's preferences on this Mac (UserDefaults). Nothing else is stored.

## Tests

```sh
scripts/test.sh     # unit tests: prompt building, JSON parsing, error handling, settings
```

Other checks:

```sh
echo "hey can u send me the deck by fri, cheers" | scripts/smoke.sh   # one real rewrite via claude
scripts/snapshot.sh docs/screens                                       # renders every screen to PNGs
```

Reword runs `claude` with no tools, no MCP servers and no user or project settings, so your Claude Code
hooks never see your text and your CLAUDE.md files don't change how it writes.

Current screenshots are in `docs/screens/`.

## How it fits together

- `Packages/RewordCore`: everything that can be tested without the UI. `PromptBuilder` (voice rules,
  style note, samples), `Rewriter` (runs `claude -p --output-format json` once for all three versions,
  25 second limit), `ResponseParser`, `ClaudeLocator`, `ClaudeHealth`, `SettingsStore`.
- `Reword/App`: the app. `AppController` runs the flow; `PopupPanel` is the floating window.
- `Reword/Services`: clipboard save/restore, ⌘C/⌘V, Accessibility, start at login.
- `Reword/Views`: all the screens. Colours and sizes are in `Theme.swift`.
