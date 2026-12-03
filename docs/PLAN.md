# Reword

## What it is
A small macOS menu bar app. You highlight text in any app (Teams, Mail, Outlook, Slack, browser), press a keyboard shortcut, and a small popup shows a few improved versions. You can copy one, or click Replace to put it in place of the highlighted text.

The main rule: **it must still sound like the owner.** It fixes grammar, spelling and clumsy wording and tidies things up, but keeps their words, tone and personality. It must never sound like generic AI writing.

It uses the owner's existing Claude subscription by running the Claude Code command line tool (`claude -p`) on the Mac, which is already logged in. No API key and no extra cost.

**Who it is for:** the owner, on their own Mac. Not for distribution.

## The first version
- Runs in the menu bar, starts at login.
- Highlight text anywhere, press **⌃⌥R** (can be changed in settings).
- A small floating panel appears near the mouse with a loading state, then shows three versions, all in the owner's voice:
  1. **Polished** (the default): the same message with grammar, spelling, punctuation and awkward phrasing fixed. As close to the original as possible.
  2. **Concise**: the same, but tighter and shorter.
  3. **Detailed**: a little fuller and clearer, where the original was too brief.
- Each version has **Copy** and **Replace** buttons. Return replaces with Polished, 1–3 pick one, Esc closes.
- Replace puts the text back into the app the owner was in, over the original selection.
- The owner's clipboard is put back as it was afterwards.
- Settings: shortcut; a **"How I write"** note (e.g. "UK English, casual, short sentences, I say 'cheers' not 'thanks', no emojis"); and up to three **samples of my writing** pasted in, which are sent with every request so Claude can match the voice.

## Voice rules (go into every prompt)
- Keep the owner's words and phrases unless they are wrong or unclear. Change as little as needed.
- Keep the tone and formality of the original (a casual Teams message stays casual).
- UK English spelling.
- No added pleasantries, no "I hope this finds you well", no em dashes, no buzzwords, no emojis unless the original had them.
- Do not add facts or commitments that weren't in the original.
- Keep greetings and sign-offs as written.

## Not in the first version
- Custom presets beyond the three, tone sliders, per-app styles.
- Learning the voice automatically from sent emails or messages.
- History of past rewrites.
- Using the Anthropic API with a key, or other AI providers.
- Making the app available to other people (signing, notarising, App Store).
- Windows or iOS.

## How it is built
This is **not Laravel**. It needs to be a native Mac app.
- **Swift + SwiftUI**, macOS 14 or later, built with Xcode. Menu bar app (`MenuBarExtra`), no Dock icon.
- **Global shortcut:** the `KeyboardShortcuts` Swift package (sindresorhus).
- **Getting the selected text:** save the current clipboard, send ⌘C to the front app, read the clipboard, then restore the saved clipboard. (This works in every app, unlike reading the selection through Accessibility, which fails in Teams and many web apps.)
- **Replace:** put the chosen text on the clipboard, bring the original app back to the front, send ⌘V, then restore the saved clipboard.
- **Rewriting:** run `claude -p` as a child process. Use a system prompt that holds the voice rules, the "How I write" note and the writing samples. Ask for all three versions at once as JSON (`--output-format json`). One call, not three, to keep it quick. Use Sonnet by default for voice quality; the model can be changed in settings.
- **Permissions the owner must grant once:** Accessibility (to send ⌘C and ⌘V to other apps). The app should detect if it is missing and show a button that opens the right System Settings page.
- **Needs on the Mac:** Claude Code installed and logged in with the owner's subscription. The app finds the `claude` binary (check common paths, allow setting it in settings) and shows a clear message if it is missing or not logged in.
- **Data kept:** only settings (including the style note and samples) in `UserDefaults`. Nothing else is stored.
- Code on GitHub. No server, no hosting.

## Build steps
1. **Project set up.** Xcode project for a menu bar app with a Quit item, no Dock icon, unsandboxed (needed to send keystrokes and run `claude`). *Done when:* it builds, the menu bar icon shows, Quit works.
2. **Rewrite engine.** A `Rewriter` that takes text plus the style note and samples, builds the prompt with the voice rules, runs `claude -p`, and returns the three versions. Handle: binary not found, not logged in, timeout (25s), bad JSON. Unit tests for prompt building and JSON parsing. A small debug window in the menu to paste text and see results. *Done when:* pasting a sloppy casual message returns three versions that fix the grammar but keep the wording and tone.
3. **Grab the selection.** Global shortcut plus the copy-and-restore approach, with the Accessibility permission check and prompt. *Done when:* highlighting text in Mail, Teams and Safari and pressing the shortcut logs the right text, and the clipboard is unchanged afterwards.
4. **Popup panel.** A floating non-activating panel near the mouse: loading state, three versions with Polished first, Copy buttons, Return / 1–3 / Esc, error messages. *Done when:* the end-to-end flow shows real rewrites and Copy works.
5. **Replace.** Bring the original app back and paste over the selection, then restore the clipboard. *Done when:* Replace works in Mail, Teams, Outlook and a browser text box.
6. **Settings and polish.** Settings window for the shortcut, "How I write" note, writing samples, model and `claude` path; launch at login (`SMAppService`). A short README on building and granting permission. *Done when:* changes persist after restart and the app starts at login.

## Open questions
- **Speed.** `claude -p` takes a few seconds to start, so expect roughly 3–8 seconds per rewrite. Recommended: accept that for version one, and look at an API key later if it's too slow.
- **Writing samples.** Recommended: paste in two or three real messages you've sent, so it really sounds like you. The app will work without them, but it won't match your voice as well.
- **Shortcut.** Recommended: ⌃⌥R, which can be changed in settings.
