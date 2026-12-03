<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Reword icon">
</p>

<h1 align="center">Reword</h1>

<p align="center">
  Highlight text anywhere on your Mac, press <b>⌥⌘R</b>, and get three better versions that still sound like you.
  <br><br>
  <a href="https://github.com/addtobag/reword/releases/latest/download/Reword.zip"><b>Download for Mac</b></a>
  ·
  macOS 14 or later · Apple silicon and Intel · Free
</p>

<p align="center">
  <img src="docs/screens/popup-three-versions.png" width="508" alt="The Reword popup showing Polished, Concise and Detailed versions">
</p>

Reword is a small menu bar app. It fixes grammar, spelling and clumsy wording, but keeps your words and
your tone. No "I hope this finds you well", no buzzwords, no em dashes. It works in any app you can
highlight text in: Mail, Outlook, Teams, Slack, your browser.

- **Polished**: grammar and spelling fixed, as close to what you wrote as possible.
- **Concise**: the same, tighter.
- **Detailed**: a little fuller where the original was too brief.

Rewriting runs through [Claude Code](https://claude.com/claude-code) on your Mac, so it uses the Claude
subscription you already have. No API key, no account, no tracking.

## Install

1. **Install Claude Code** if you haven't ([setup guide](https://docs.claude.com/en/docs/claude-code/setup)),
   then run `claude` once in Terminal and sign in.
2. **[Download Reword.zip](https://github.com/addtobag/reword/releases/latest/download/Reword.zip)**, open it,
   and drag **Reword** into your **Applications** folder.
3. **Open Reword.** The first time, macOS says it can't check the app. Click **Done**, then go to
   **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
4. **Allow Accessibility.** Reword asks for this so it can copy your highlighted text and paste the new
   version. Click **Open System Settings** and turn on **Reword**. The menu shows "Ready" straight away.
5. Highlight some text anywhere and press **⌥⌘R**.

> **Why the warning?** Reword isn't signed with a paid Apple developer account, so macOS can't vouch for
> it. The full source is here if you'd like to check it or build it yourself. If you prefer Terminal,
> this does the same as **Open Anyway**: `xattr -dr com.apple.quarantine /Applications/Reword.app`

## Using it

- Highlight text, press **⌥⌘R**. A popup appears near the mouse.
- **Return** replaces with Polished. **1**, **2**, **3** replace with that version. **Esc** closes.
- **Copy** puts that version on the clipboard. **Replace** pastes it over your highlighted text and then
  puts your clipboard back as it was (unless you've copied something else in the meantime).
- If the app you were in has closed or won't come to the front, Replace doesn't paste. It tells you, and
  leaves the new version on your clipboard.
- Clipboard-history apps (Maccy, Paste, Raycast and others) are told to skip Reword's temporary clipboard
  items.

Reword lives in the menu bar and has no Dock icon. Quit it from its menu.

<p align="center">
  <img src="docs/screens/menu-bar-menu-ready.png" width="338" alt="Reword's menu bar menu">
</p>

## Teach it your voice

Settings (from the menu, or **⌘,** while the menu is open):

- **General**: the shortcut, start at login, Accessibility status.
- **My Voice**: a few lines on how you write, and up to three real messages you've sent. These are sent
  with every rewrite so it matches how you sound.
- **Claude**: model (Sonnet by default), where the `claude` command is, and a login check.

<p align="center">
  <img src="docs/screens/settings-my-voice.png" width="600" alt="My Voice settings">
</p>

Only your settings are saved, on your Mac. Your text goes to Claude to be rewritten and isn't stored.
Reword runs `claude` with no tools, no MCP servers and no user or project settings, so your Claude Code
hooks never see your text and your CLAUDE.md files don't change how it writes.

## Troubleshooting

- **"Claude Code not found"**: open Settings → Claude and set where the `claude` command is. Run
  `which claude` in Terminal to find it.
- **"Not logged in"**: run `claude` in Terminal and sign in.
- **The shortcut stopped working after an update**: macOS may treat a new version as a new app. In
  Privacy & Security → Accessibility, remove Reword with the − button and turn it on again.

More screens are in [docs/screens](docs/screens).

## Build from source

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
scripts/build.sh Release
cp -R build/Build/Products/Release/Reword.app /Applications/
open /Applications/Reword.app
```

`scripts/build.sh` with no argument builds Debug. To work in Xcode, run `xcodegen generate` and open
`Reword.xcodeproj`. The `.xcodeproj` is generated from `project.yml` and isn't kept in git.

**⌥⌘D** opens the Debug Rewrite window: paste text and see what comes back.

### Tests

```sh
scripts/test.sh     # unit tests: prompt building, JSON parsing, error handling, settings
echo "hey can u send me the deck by fri, cheers" | scripts/smoke.sh   # one real rewrite via claude
scripts/snapshot.sh docs/screens                                       # renders every screen to PNGs
```

### Making a release

Bump `MARKETING_VERSION` in `project.yml`, run `scripts/package.sh` (builds a universal
`dist/Reword.zip`), then `gh release create v<version> dist/Reword.zip`. The download link always points
at the latest release's `Reword.zip`.

### How it fits together

- `Packages/RewordCore`: everything that can be tested without the UI. `PromptBuilder` (voice rules,
  style note, samples), `Rewriter` (runs `claude -p --output-format json` once for all three versions,
  25 second limit), `ResponseParser`, `ClaudeLocator`, `ClaudeHealth`, `SettingsStore`.
- `Reword/App`: the app. `AppController` runs the flow; `PopupPanel` is the floating window.
- `Reword/Services`: clipboard save/restore, ⌘C/⌘V, Accessibility, start at login.
- `Reword/Views`: all the screens. Colours and sizes are in `Theme.swift`.

The original brief is in [docs/PLAN.md](docs/PLAN.md).
