<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Reword icon">
</p>

<h1 align="center">Reword</h1>

<p align="center">
  Highlight text anywhere on your Mac, press <b>⌃⌥R</b>, and get three better versions that still sound like you.
  <br><br>
  <a href="https://github.com/addtobag/reword/releases/latest/download/Reword.dmg"><b>Download for Mac</b></a>
  ·
  macOS 14 or later · Apple silicon and Intel · Free
</p>

<p align="center">
  <img src="docs/promo/reword-1.png" width="600" alt="Text highlighted in a chat app, with the Reword popup showing Polished, Concise and Detailed versions">
</p>

Reword is a small menu bar app. It fixes grammar, spelling and clumsy wording, but keeps your words and
your tone. No "I hope this finds you well", no buzzwords, no em dashes. It works in any app you can
highlight text in: Mail, Outlook, Teams, Slack, your browser.

- **Polished**: grammar and spelling fixed, as close to what you wrote as possible.
- **Concise**: the same, tighter.
- **Detailed**: a little fuller where the original was too brief.

<p align="center">
  <img src="docs/promo/reword-2.png" width="600" alt="A messy email draft and the Polished version Reword gives back">
</p>

Rewriting uses the AI plan you already have, through its command line tool on your Mac: **Claude** through
[Claude Code](https://claude.com/claude-code), or **ChatGPT** through OpenAI's
[Codex](https://github.com/openai/codex) signed in with your ChatGPT account. Pick one in Settings → AI.
No API key, no account, no tracking.

## Install

1. **Install the tool for your AI** if you haven't:
   - **Claude**: install Claude Code ([setup guide](https://docs.claude.com/en/docs/claude-code/setup)), then
     run `claude` once in Terminal and sign in.
   - **ChatGPT**: install Codex ([instructions](https://github.com/openai/codex)), then run `codex login` in
     Terminal and choose **Sign in with ChatGPT**. Then choose ChatGPT in Reword's Settings → AI.
2. **[Download Reword](https://github.com/addtobag/reword/releases/latest/download/Reword.dmg)**, open it,
   and drag **Reword** onto the **Applications** folder in the window that appears. (Prefer a zip?
   [Reword.zip](https://github.com/addtobag/reword/releases/latest/download/Reword.zip) has the same app.)
3. **Open Reword.** macOS asks if you're sure you want to open an app downloaded from the internet.
   Click **Open**.
4. **Allow Accessibility.** Reword asks for this so it can copy your highlighted text and paste the new
   version. Click **Open System Settings** and turn on **Reword**. The menu shows "Ready" straight away.
5. Highlight some text anywhere and press **⌃⌥R**.

Reword is signed with a Developer ID and notarised by Apple. The full source is here if you'd like to
check it or build it yourself.

## Using it

- Highlight text, press **⌃⌥R**. A popup appears near the mouse. (It used to be ⌥⌘R; updating moves
  that to ⌃⌥R once. Any other shortcut you set is kept, and you can change it in Settings.)
- **/** (or **Add a note**) lets you say what should change, e.g. "make it warmer". Press Return and Reword
  rewrites with your note.
- **Return** replaces with Polished. **1**, **2**, **3** replace with that version. **Esc** closes.
- **Copy** puts that version on the clipboard. **Replace** pastes it over your highlighted text and then
  puts your clipboard back as it was (unless you've copied something else in the meantime). On Concise
  and Detailed these buttons appear when you hover over the card (always with VoiceOver or Full Keyboard
  Access).
- Each version shows how it compares in length with what you wrote, for example "19 fewer words".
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
- **AI**: Claude or ChatGPT, the model (Sonnet or GPT-6.2 Sol by default), where the `claude` or `codex`
  command is, and a login check. Each keeps its own model and location.

<p align="center">
  <img src="docs/promo/reword-3.png" width="600" alt="My Voice settings and a rewrite with the note make it warmer">
</p>

<p align="center">
  <img src="docs/screens/settings-ai-chatgpt.png" width="820" alt="AI settings with ChatGPT chosen">
</p>

Only your settings are saved, on your Mac. Your text goes to Claude or ChatGPT to be rewritten and isn't
stored by Reword. Reword runs `claude` with no tools, no MCP servers and no user or project settings, so
your Claude Code hooks never see your text and your CLAUDE.md files don't change how it writes. It runs
`codex` the same way: no tools or web search, no config.toml, no AGENTS.md, and no session or history
saved.

## Troubleshooting

- **"Claude Code not found"** or **"Codex not found"**: open Settings → AI and set where the `claude` or
  `codex` command is. Run `which claude` or `which codex` in Terminal to find it.
- **"Not logged in"**: run `claude` (or `codex login`, then Sign in with ChatGPT) in Terminal.
- **"You've hit your ChatGPT usage limit"**: your plan's limit is used up for now. Wait for it to reset,
  or switch to Claude in Settings → AI.
- **The shortcut stopped working after an update**: versions before 0.4 weren't signed with a Developer
  ID, so macOS may treat the update as a new app. In Privacy & Security → Accessibility, remove Reword
  with the − button and turn it on again. This only happens once.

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
scripts/test.sh     # unit tests: prompt building, Claude and Codex output, error handling, settings
echo "hey can u send me the deck by fri, cheers" | scripts/smoke.sh   # one real rewrite via claude
echo "hey can u send me the deck by fri" | scripts/smoke.sh --provider chatgpt   # ...or via codex
scripts/snapshot.sh docs/screens                                       # renders every screen to PNGs
```

### Making a release

Bump `MARKETING_VERSION` in `project.yml`, run `scripts/package.sh` (builds a universal app, signs it
with the Developer ID, has Apple notarise it and makes `dist/Reword.dmg` and `dist/Reword.zip`), then
`gh release create v<version> dist/Reword.dmg dist/Reword.zip`. The download links always point at the
latest release's files. The DMG window's background is drawn by `scripts/make-dmg-background.swift`.

### How it fits together

- `Packages/RewordCore`: everything that can be tested without the UI. `PromptBuilder` (voice rules,
  style note, samples), `Rewriter` (runs `claude -p --output-format json` or `codex exec --json` once for
  all three versions, 25 second limit), `Provider`, `ResponseParser` (Claude), `CodexCLI` (Codex flags and
  output), `BinaryLocator`, `ProviderHealth`, `SettingsStore`.
- `Reword/App`: the app. `AppController` runs the flow; `PopupPanel` is the floating window.
- `Reword/Services`: clipboard save/restore, ⌘C/⌘V, Accessibility, start at login.
- `Reword/Views`: all the screens. Colours and sizes are in `Theme.swift`.

The original brief is in [docs/PLAN.md](docs/PLAN.md).
