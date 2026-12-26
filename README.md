# MeetingLens

Notes for your meetings, made on your Mac.

MeetingLens writes down what you say and what the other people say, in any app: a video call, a phone call on your Mac,
a web page. No bot joins the call. When the meeting is over, it turns the transcript into notes: what was said, what was
decided, who does what, and what is still open.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/notes-dark.png">
  <img src="docs/notes-light.png" width="840" alt="Notes of a meeting with a summary, action items to check off, and decisions">
</picture>

For **macOS 26** on a Mac with **Apple silicon**. It does not run on Intel Macs or on older versions of macOS, because
those cannot turn speech into text on the Mac itself.

## Install

1. Download `MeetingLens.dmg` from the [latest release](https://github.com/faalbane/meetinglens/releases/latest).
2. Open it and drag MeetingLens into Applications.
3. Open MeetingLens and allow it to use the microphone and to hear the other apps on your Mac.

Or with Homebrew: `brew install --cask faalbane/nextup/meetinglens`

The first recording in a new language downloads Apple's speech model for it. That happens once, and what is said
meanwhile is not lost.

## Using it

<img src="docs/recording-light.png" width="840" alt="A recording in progress, with a place to type on the left and the live transcript on the right">

- **Start** in the window, in the menu bar or with a shortcut that you choose in Settings. Join your call as always.
- **Type what matters to you** while the others talk. Your own notes come first and are never changed.
- **Read along.** Words are grey as long as they may still change.
- **Stop**, and the transcript is there at once. Press **Make notes** when you want notes, or let MeetingLens make them
  after every meeting.
- **Ask** a question about a meeting. The answer comes with the moments it is based on, and a click shows them in the
  transcript.
- **Take it with you**: copy a meeting as Markdown, export it as Markdown or plain text, or let MeetingLens save every
  meeting to a folder, for Obsidian and other notes apps.

Without headphones the microphone hears the other people too. MeetingLens notices that and writes their words down
once, under the right name.

## Telling people is your job

Nobody in the call can see that MeetingLens is running. In some places everyone has to agree before you may record or
write down what they say, so tell people. MeetingLens has a message for the chat that you can copy.

## Who writes the notes

You choose in Settings:

| | What it is | Where it runs |
| --- | --- | --- |
| **Highlights** | Simple rules, **not AI**. They pick promises, decisions, questions without an answer, numbers and dates, and the most telling sentences, and quote them. Promises, decisions and questions are found in English meetings only. | On your Mac |
| **Apple Intelligence** | The language model that comes with macOS. It has to be turned on in System Settings. | On your Mac |
| **Your own AI service** | Any service that speaks the OpenAI chat format, such as OpenRouter, or Ollama and LM Studio on your own Mac. You bring the address and the key. | Where you decide |

AI can make mistakes, and so can the transcript. Check what matters before you rely on it.

## What stays on your Mac, and what can leave it

**Stays on your Mac, always:** the sound. It is turned into text in memory and never written to disk or sent anywhere.

**Stays on your Mac, unless you decide otherwise:** transcripts, notes, titles and everything you type.

**Leaves your Mac only in this one case:** you have set up your own AI service in Settings, and you ask for notes or ask a
question (or you have turned on notes after every meeting). Then the text of that one meeting goes to the service you
chose: its transcript, your own notes and your question. MeetingLens shows the name of that server next to the button
that sends it. Your key is kept in your keychain and goes to that server only.

Two more things use the internet, and neither carries anything about your meetings: macOS downloads the speech model for
a language from Apple, and links such as "Check for Updates…" open a page in your browser. There is no account and no
tracking. A license key is checked on your Mac.

## Free and Pro

| Free | Pro, $49 once |
| --- | --- |
| Transcripts of every meeting, any length, all languages | Notes by Apple Intelligence or your own AI service for every meeting |
| Highlights, your own notes, search, copy and export | Ask questions about any meeting |
| AI notes and questions for your first 3 meetings | Every meeting saved to a folder by itself |

No subscription. [Get Pro](https://nextuptechnologies.co/mac#pricing)

## Your meetings are files

    ~/Library/Application Support/MeetingLens/Meetings

One readable JSON file for each meeting. **They are not encrypted.** Whoever can use your account on this Mac can read
them, and so can other apps. MeetingLens saves within a second while you record, so a crash costs you the last sentence
at most. Deleted meetings go to the Trash. MeetingLens never deletes old meetings, unless you choose that in Settings.

If you remove MeetingLens, your meetings stay. Delete the folder above to remove them too.

## Links

`meetinglens://meeting?title=Weekly%20planning` gets a meeting ready, for a calendar or a script: the title is filled in,
and the menu bar says "Ready". The window opens behind the app you are using, so it does not cover your call. A link
never starts a recording. Only you can do that.

## When something is missing

- **"Can't hear the other people":** open System Settings, Privacy & Security, Screen & System Audio Recording, and allow
  MeetingLens under System Audio Recording Only. MeetingLens never records your screen.
- **The transcript stays empty:** check the language next to the Start button. It has to be the one that is spoken.
- **Names are wrong:** the transcript knows two sides, "You" and "Others". It does not tell the others apart.

## Build it yourself

You need a Mac with Apple silicon, macOS 26 and Xcode 26.

    swift test
    MEETINGLENS_SPEECH_TESTS=1 swift test --filter SpeechTests   # with Apple's speech model
    packaging/build_app.sh                                       # dist/MeetingLens.app
    swift run MeetingLens --demo                                 # invented meetings, no permissions, nothing is saved

[MIT license](LICENSE)

---

## Agent Onboarding & Contributor Reference

> **Agent Quick Start:** Read this `README.md` before editing code. See `AGENTS.md` and `CLAUDE.md` for universal contributor norms.

### Overview & Live Status
- **Repository:** `faalbane/meetinglens` (Public, default branch `main`)
- **Primary Stack:** Swift / Apple macOS or iOS, Shell scripts
- **Live URLs / Domains:** Use only endpoints explicitly documented in this repository or its workflows (none fabricated).

### Repository Map
| Path | Role |
|---|---|
| `LICENSE` | Repository directory or file |
| `Package.swift` | Swift Package Manager manifest |
| `README.md` | Primary repository overview and agent onboarding |
| `Resources` | Repository directory or file |
| `SECURITY.md` | Documentation file |
| `Sources` | Swift package source files |
| `Tests` | Swift package test files |
| `docs` | Project documentation and design notes |
| `packaging` | Release packaging and smoke-check scripts |

### Local Setup & Verification
```bash
swift build
swift test
packaging/release.sh --dry-run
```

### Environment & Secrets (Names Only)
Never commit, print, echo, or paste real secret values.

**GitHub Actions Secret Names:**
- None currently configured in GitHub Actions secrets (`gh secret list` returned none).

**Detected Environment Variable Names:**
- None detected in top-level manifests or `.env.example`.

### CI/CD, Deployment & Rollback
- `ci.yml` (CI): triggers on push, pull_request.
- **Rollback:** Never force-push `main`. Roll back by reverting the offending commit on `main` (`git revert --no-edit <sha> && git push origin main`).

### Persistent State Guardrails & Contributor Rules
- Never commit `.env` files, API keys, credentials, or production user data.
- Keep persistent state outside deploy/build output directories when deploying to hosts or VMs.
- Run local verification checks before pushing, and update this `README.md` whenever architecture, commands, workflows, or env/secret names change.
- Keep documentation and user-facing text free of em dashes and en dashes.
